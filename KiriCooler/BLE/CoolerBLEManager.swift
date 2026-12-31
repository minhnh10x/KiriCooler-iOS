import Foundation
import CoreBluetooth
import Combine
import UIKit

enum ConnectionState: Equatable {
    case bluetoothOff
    case unauthorized
    case disconnected
    case scanning
    case connecting(String)
    case connected(String)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    var statusText: String {
        switch self {
        case .bluetoothOff: return "Bluetooth đang tắt"
        case .unauthorized: return "Chưa cấp quyền Bluetooth"
        case .disconnected: return "Chưa kết nối"
        case .scanning: return "Đang tìm quạt..."
        case .connecting(let name): return "Đang kết nối \(name)..."
        case .connected: return "Đã kết nối"
        }
    }
}

final class CoolerBLEManager: NSObject, ObservableObject {
    @Published var connectionState: ConnectionState = .disconnected
    @Published var connectedDeviceName: String = "Kiri TH28 Pro Max"
    @Published var discoveredDevices: [DiscoveredCooler] = []
    @Published var coolerStatus = CoolerStatus()
    @Published var rgbStatus = RGBStatus()
    @Published var packetLogs: [BLEPacketLog] = []
    @Published var lastError: String?

    @Published var showAllBLEDevices: Bool = false

    private var centralManager: CBCentralManager!
    private var peripheralsById: [UUID: CBPeripheral] = [:]
    private var activePeripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifyCharacteristic: CBCharacteristic?

    private var deviceID: [UInt8] = KiriProtocol.defaultDeviceID
    private var sequenceNumber: UInt8 = 0
    private let startUptime = ProcessInfo.processInfo.systemUptime

    private var pollTimer: Timer?
    private var lastNonZeroBrightness: Int = 100
    private var lastSliderSendTime: TimeInterval = 0
    private var isDraggingFanSlider: Bool = false
    private var isDraggingBrightnessSlider: Bool = false
    private var isDraggingRGBSpeedSlider: Bool = false
    private var pendingUserActionUntil: TimeInterval = 0

    private let lastPeripheralKey = "kiri.lastPeripheralUUID"
    private let autoReconnectKey = "kiri.autoReconnect"

    var autoReconnect: Bool {
        get {
            if UserDefaults.standard.object(forKey: autoReconnectKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: autoReconnectKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: autoReconnectKey)
            objectWillChange.send()
        }
    }

    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: - Scanning & Connection

    func startScanning() {
        guard centralManager.state == .poweredOn else {
            updateStateForBluetoothState(centralManager.state)
            return
        }
        lastError = nil
        discoveredDevices.removeAll()
        peripheralsById.removeAll()
        if !connectionState.isConnected {
            connectionState = .scanning
        }
        centralManager.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
    }

    func stopScanning() {
        if centralManager.isScanning {
            centralManager.stopScan()
        }
        if case .scanning = connectionState {
            connectionState = .disconnected
        }
    }

    func connect(to device: DiscoveredCooler) {
        guard let peripheral = peripheralsById[device.id] else { return }
        connect(peripheral: peripheral)
    }

    func disconnect() {
        stopPolling()
        stopScanning()
        if let peripheral = activePeripheral {
            centralManager.cancelPeripheralConnection(peripheral)
        }
        cleanupConnection()
    }

    func forgetSavedDevice() {
        UserDefaults.standard.removeObject(forKey: lastPeripheralKey)
        disconnect()
    }

    private func connect(peripheral: CBPeripheral) {
        stopScanning()
        activePeripheral = peripheral
        peripheral.delegate = self
        let name = peripheral.name ?? "DS0A..."
        connectedDeviceName = name
        deviceID = KiriProtocol.parseDeviceID(from: name)
        connectionState = .connecting(name)
        centralManager.connect(peripheral, options: nil)
    }

    private func attemptAutoReconnect() {
        guard autoReconnect, !connectionState.isConnected else { return }
        if let savedString = UserDefaults.standard.string(forKey: lastPeripheralKey),
           let uuid = UUID(uuidString: savedString) {
            let known = centralManager.retrievePeripherals(withIdentifiers: [uuid])
            if let peripheral = known.first {
                peripheralsById[peripheral.identifier] = peripheral
                connect(peripheral: peripheral)
                return
            }
        }
        // Fallback: briefly scan for any DS* device
        startScanning()
    }

    private func cleanupConnection() {
        stopPolling()
        activePeripheral = nil
        writeCharacteristic = nil
        notifyCharacteristic = nil
        coolerStatus.hasReceivedTelemetry = false
        rgbStatus.hasReceivedState = false
        if centralManager.state == .poweredOn {
            connectionState = .disconnected
        }
    }

    // MARK: - Polling

    private func startPolling() {
        stopPolling()
        sendPollStatus()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.sendPollStatus()
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func sendPollStatus() {
        send(command: .pollStatus, data: [], logPacket: false)
    }

    private func sendPollRGB() {
        send(command: .pollRGB, data: [], logPacket: false)
    }

    // MARK: - Public Controls

    func setPower(_ on: Bool) {
        triggerHaptic(.medium)
        markUserAction()
        coolerStatus.isPoweredOn = on
        send(command: .setPower, data: [on ? 0x01 : 0x00])
    }

    func setCoolingMode(_ mode: CoolingMode) {
        triggerHaptic(.light)
        markUserAction()
        coolerStatus.mode = mode
        if mode != .manual {
            coolerStatus.fanSpeed = 0
        }
        send(command: .setMode, data: [mode.rawValue])
    }

    func setFanSpeed(_ speed: Int, isDragging: Bool = false) {
        let clamped = max(1, min(100, speed))
        isDraggingFanSlider = isDragging
        markUserAction()

        let now = ProcessInfo.processInfo.systemUptime
        if isDragging && (now - lastSliderSendTime) < 0.12 {
            coolerStatus.mode = .manual
            coolerStatus.fanSpeed = clamped
            return
        }
        lastSliderSendTime = now

        let needsModeSwitch = coolerStatus.mode != .manual
        coolerStatus.mode = .manual
        coolerStatus.fanSpeed = clamped

        if needsModeSwitch {
            send(command: .setMode, data: [CoolingMode.manual.rawValue])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                self?.send(command: .setFanSpeed, data: [UInt8(clamped)])
            }
        } else {
            send(command: .setFanSpeed, data: [UInt8(clamped)])
        }
    }

    func finishFanSpeedDrag(_ speed: Int) {
        isDraggingFanSlider = false
        setFanSpeed(speed, isDragging: false)
    }

    func setOverclock(_ enabled: Bool) {
        triggerHaptic(.medium)
        markUserAction()
        let targetSpeed = enabled ? 100 : 50
        let needsModeSwitch = coolerStatus.mode != .manual
        coolerStatus.mode = .manual
        coolerStatus.fanSpeed = targetSpeed

        if needsModeSwitch {
            send(command: .setMode, data: [CoolingMode.manual.rawValue])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                self?.send(command: .setFanSpeed, data: [UInt8(targetSpeed)])
            }
        } else {
            send(command: .setFanSpeed, data: [UInt8(targetSpeed)])
        }
    }

    func toggleLightsOff() {
        triggerHaptic(.light)
        markUserAction()
        if rgbStatus.isLightsOff {
            let restored = rgbStatus.mode.supportsBrightness ? max(1, lastNonZeroBrightness) : 100
            rgbStatus.brightness = restored
            sendRGBCommand(brightness: restored, mode: rgbStatus.mode, speed: rgbStatus.speed, color: rgbStatus.color)
        } else {
            if rgbStatus.brightness > 0 {
                lastNonZeroBrightness = rgbStatus.brightness
            }
            rgbStatus.brightness = 0
            sendRGBCommand(brightness: 0, mode: rgbStatus.mode, speed: rgbStatus.speed, color: rgbStatus.color)
        }
    }

    func setRGBMode(_ mode: RGBMode) {
        triggerHaptic(.light)
        markUserAction()
        let brightness: Int
        if mode.supportsBrightness {
            brightness = rgbStatus.brightness == 0 ? max(1, lastNonZeroBrightness) : rgbStatus.brightness
        } else {
            brightness = 100
        }
        rgbStatus.mode = mode
        rgbStatus.brightness = brightness
        sendRGBCommand(brightness: brightness, mode: mode, speed: rgbStatus.speed, color: rgbStatus.color)
    }

    func setRGBColor(_ color: RGBColor) {
        markUserAction()
        let targetMode: RGBMode = rgbStatus.mode.usesCustomColor ? rgbStatus.mode : .singleColor
        let brightness: Int
        if targetMode.supportsBrightness {
            brightness = rgbStatus.brightness == 0 ? max(1, lastNonZeroBrightness) : rgbStatus.brightness
        } else {
            brightness = 100
        }
        rgbStatus.color = color
        rgbStatus.mode = targetMode
        rgbStatus.brightness = brightness
        sendRGBCommand(brightness: brightness, mode: targetMode, speed: rgbStatus.speed, color: color)
    }

    func setRGBBrightness(_ brightness: Int, isDragging: Bool = false) {
        let clamped = max(1, min(100, brightness))
        isDraggingBrightnessSlider = isDragging
        markUserAction()
        lastNonZeroBrightness = clamped
        rgbStatus.brightness = clamped

        let now = ProcessInfo.processInfo.systemUptime
        if isDragging && (now - lastSliderSendTime) < 0.12 {
            return
        }
        lastSliderSendTime = now
        sendRGBCommand(brightness: clamped, mode: rgbStatus.mode, speed: rgbStatus.speed, color: rgbStatus.color)
    }

    func finishBrightnessDrag(_ brightness: Int) {
        isDraggingBrightnessSlider = false
        setRGBBrightness(brightness, isDragging: false)
    }

    func setRGBSpeed(_ speed: Int, isDragging: Bool = false) {
        let clamped = max(1, min(100, speed))
        isDraggingRGBSpeedSlider = isDragging
        markUserAction()
        rgbStatus.speed = clamped
        if rgbStatus.brightness == 0 {
            rgbStatus.brightness = 100
        }

        let now = ProcessInfo.processInfo.systemUptime
        if isDragging && (now - lastSliderSendTime) < 0.12 {
            return
        }
        lastSliderSendTime = now
        sendRGBCommand(brightness: rgbStatus.brightness, mode: rgbStatus.mode, speed: clamped, color: rgbStatus.color)
    }

    func finishRGBSpeedDrag(_ speed: Int) {
        isDraggingRGBSpeedSlider = false
        setRGBSpeed(speed, isDragging: false)
    }

    func clearLogs() {
        packetLogs.removeAll()
    }

    // MARK: - Low-level Packet TX

    private func sendRGBCommand(brightness: Int, mode: RGBMode, speed: Int, color: RGBColor) {
        let b = UInt8(max(0, min(100, brightness)))
        let s = UInt8(max(1, min(100, speed)))
        var data: [UInt8] = [b, mode.rawValue, s]
        if mode.usesCustomColor {
            data.append(contentsOf: [color.r, color.g, color.b])
        }
        send(command: .setRGB, data: data)
    }

    private func send(command: KiriProtocol.Command, data: [UInt8], logPacket: Bool = true) {
        guard let peripheral = activePeripheral,
              let writeChar = writeCharacteristic,
              peripheral.state == .connected else {
            return
        }

        sequenceNumber = sequenceNumber &+ 1
        let elapsedMs = UInt64((ProcessInfo.processInfo.systemUptime - startUptime) * 1000.0)
        let ts16 = UInt16(elapsedMs & 0xFFFF)

        let packet = KiriProtocol.buildPacket(
            command: command,
            deviceID: deviceID,
            seq: sequenceNumber,
            timestampMs: ts16,
            data: data
        )

        let writeType: CBCharacteristicWriteType =
            writeChar.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        peripheral.writeValue(packet, for: writeChar, type: writeType)

        if logPacket {
            appendLog(direction: "TX", command: command.label, data: packet)
        }
    }

    private func appendLog(direction: String, command: String, data: Data) {
        let entry = BLEPacketLog(
            timestamp: Date(),
            direction: direction,
            command: command,
            hex: KiriProtocol.hexString(data)
        )
        packetLogs.insert(entry, at: 0)
        if packetLogs.count > 80 {
            packetLogs.removeLast(packetLogs.count - 80)
        }
    }

    private func markUserAction() {
        pendingUserActionUntil = ProcessInfo.processInfo.systemUptime + 0.6
    }

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    private func updateStateForBluetoothState(_ state: CBManagerState) {
        switch state {
        case .poweredOn:
            if !connectionState.isConnected {
                connectionState = .disconnected
            }
            attemptAutoReconnect()
        case .poweredOff:
            cleanupConnection()
            connectionState = .bluetoothOff
        case .unauthorized:
            cleanupConnection()
            connectionState = .unauthorized
        default:
            break
        }
    }
}

// MARK: - CBCentralManagerDelegate

extension CoolerBLEManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        updateStateForBluetoothState(central.state)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let advName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = advName ?? peripheral.name ?? ""
        let isKiri = name.uppercased().hasPrefix("DS")

        if !isKiri && !showAllBLEDevices {
            return
        }

        let displayName = name.isEmpty ? "Thiết bị BLE (\(peripheral.identifier.uuidString.prefix(6)))" : name
        peripheralsById[peripheral.identifier] = peripheral

        let entry = DiscoveredCooler(
            id: peripheral.identifier,
            name: displayName,
            rssi: RSSI.intValue,
            isKiriDevice: isKiri
        )

        if let idx = discoveredDevices.firstIndex(where: { $0.id == entry.id }) {
            discoveredDevices[idx] = entry
        } else {
            discoveredDevices.append(entry)
            discoveredDevices.sort { lhs, rhs in
                if lhs.isKiriDevice != rhs.isKiriDevice {
                    return lhs.isKiriDevice && !rhs.isKiriDevice
                }
                return lhs.rssi > rhs.rssi
            }
        }

        // Auto-connect if this matches the previously saved cooler or first DS0A device during auto-reconnect
        if autoReconnect, !connectionState.isConnected, isKiri {
            if let saved = UserDefaults.standard.string(forKey: lastPeripheralKey),
               saved == peripheral.identifier.uuidString {
                connect(peripheral: peripheral)
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: lastPeripheralKey)
        let name = peripheral.name ?? connectedDeviceName
        connectedDeviceName = name
        deviceID = KiriProtocol.parseDeviceID(from: name)
        peripheral.discoverServices([KiriProtocol.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        lastError = error?.localizedDescription ?? "Không thể kết nối tới quạt."
        cleanupConnection()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        cleanupConnection()
        if let err = error {
            lastError = "Mất kết nối: \(err.localizedDescription)"
        }
    }
}

// MARK: - CBPeripheralDelegate

extension CoolerBLEManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error = error {
            lastError = "Lỗi tìm dịch vụ BLE: \(error.localizedDescription)"
            disconnect()
            return
        }
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == KiriProtocol.serviceUUID {
            peripheral.discoverCharacteristics(
                [KiriProtocol.writeCharUUID, KiriProtocol.notifyCharUUID],
                for: service
            )
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        if let error = error {
            lastError = "Lỗi tìm characteristic: \(error.localizedDescription)"
            disconnect()
            return
        }
        guard let characteristics = service.characteristics else { return }
        for char in characteristics {
            if char.uuid == KiriProtocol.writeCharUUID {
                writeCharacteristic = char
            } else if char.uuid == KiriProtocol.notifyCharUUID {
                notifyCharacteristic = char
                peripheral.setNotifyValue(true, for: char)
            }
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        if let error = error {
            lastError = "Lỗi bật Notify: \(error.localizedDescription)"
            return
        }
        if characteristic.uuid == KiriProtocol.notifyCharUUID && characteristic.isNotifying {
            connectionState = .connected(connectedDeviceName)
            lastError = nil
            startPolling()
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, let data = characteristic.value else { return }
        guard let decoded = KiriProtocol.decodeNotification(data) else {
            appendLog(direction: "RX", command: "RAW", data: data)
            return
        }

        let inGraceWindow = ProcessInfo.processInfo.systemUptime < pendingUserActionUntil

        switch decoded {
        case .status(let newStatus, let devID):
            deviceID = devID
            if inGraceWindow || isDraggingFanSlider {
                // Keep real-time sensors live while preserving optimistic user slider/mode
                coolerStatus.tempRaw = newStatus.tempRaw
                coolerStatus.powerWatts = newStatus.powerWatts
                coolerStatus.voltageRaw = newStatus.voltageRaw
                coolerStatus.hasReceivedTelemetry = true
            } else {
                coolerStatus = newStatus
            }
            // Mirror WeChat Mini Program: poll RGB right after status response
            sendPollRGB()

        case .rgbStatus(let newRGB, let devID):
            deviceID = devID
            if !inGraceWindow && !isDraggingBrightnessSlider && !isDraggingRGBSpeedSlider {
                rgbStatus = newRGB
                if newRGB.brightness > 0 {
                    lastNonZeroBrightness = newRGB.brightness
                }
            }

        case .ack(let cmd, _, let devID):
            deviceID = devID
            let label = KiriProtocol.Command(rawValue: cmd)?.label ?? String(format: "0x%02X", cmd)
            appendLog(direction: "RX", command: "ACK_\(label)", data: data)
        }
    }
}
