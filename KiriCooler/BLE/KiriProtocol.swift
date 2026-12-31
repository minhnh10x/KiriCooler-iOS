import Foundation
import CoreBluetooth

/// BLE GATT and binary framing specification decoded from Kiri TH28 Pro Max (DS0A...).
enum KiriProtocol {
    // Nordic UART Service (NUS)
    static let serviceUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    static let writeCharUUID = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    static let notifyCharUUID = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")

    static let magicByte: UInt8 = 0x6A
    static let subHeader: UInt8 = 0x01
    static let defaultDeviceID: [UInt8] = [0x0A, 0x03, 0x00, 0x00, 0x32, 0x38]

    enum Command: UInt8 {
        case pollStatus = 0xB1
        case setPower = 0xB4
        case setMode = 0xB5
        case setFanSpeed = 0xB6
        case setRGB = 0xB7
        case pollRGB = 0xB9

        var label: String {
            switch self {
            case .pollStatus: return "STATUS"
            case .setPower: return "POWER"
            case .setMode: return "MODE"
            case .setFanSpeed: return "SPEED"
            case .setRGB: return "RGB"
            case .pollRGB: return "RGB_STAT"
            }
        }
    }

    /// Parses 6-byte device ID from BLE advertised name like "DS0A0300003238".
    static func parseDeviceID(from name: String?) -> [UInt8] {
        guard let name = name else { return defaultDeviceID }
        let hexPart: String
        if name.uppercased().hasPrefix("DS"), name.count >= 14 {
            let start = name.index(name.startIndex, offsetBy: 2)
            let end = name.index(start, offsetBy: 12)
            hexPart = String(name[start..<end])
        } else if name.count == 12 {
            hexPart = name
        } else {
            return defaultDeviceID
        }

        var bytes: [UInt8] = []
        var idx = hexPart.startIndex
        for _ in 0..<6 {
            let nextIdx = hexPart.index(idx, offsetBy: 2)
            guard let byte = UInt8(hexPart[idx..<nextIdx], radix: 16) else {
                return defaultDeviceID
            }
            bytes.append(byte)
            idx = nextIdx
        }
        return bytes
    }

    /// Builds a framed 0x6A packet with inverted-sum checksum over payload bytes [9 ..< end-1].
    static func buildPacket(
        command: Command,
        deviceID: [UInt8],
        seq: UInt8,
        timestampMs: UInt16,
        data: [UInt8] = []
    ) -> Data {
        let idBytes = deviceID.count == 6 ? deviceID : defaultDeviceID
        let tsHi = UInt8((timestampMs >> 8) & 0xFF)
        let tsLo = UInt8(timestampMs & 0xFF)

        var payload: [UInt8] = [subHeader, seq, tsHi, tsLo]
        payload.append(contentsOf: data)

        let payloadSum = payload.reduce(0) { ($0 + Int($1)) & 0xFF }
        let checksum = UInt8((0xFF - payloadSum) & 0xFF)

        var frame: [UInt8] = [magicByte, command.rawValue]
        frame.append(contentsOf: idBytes)
        frame.append(UInt8(payload.count))
        frame.append(contentsOf: payload)
        frame.append(checksum)

        return Data(frame)
    }

    static func verifyChecksum(_ bytes: [UInt8]) -> Bool {
        guard bytes.count >= 14, bytes[0] == magicByte else { return false }
        let payloadLen = Int(bytes[8])
        guard bytes.count == 9 + payloadLen + 1 else { return false }
        let payload = bytes[9..<(9 + payloadLen)]
        let payloadSum = payload.reduce(0) { ($0 + Int($1)) & 0xFF }
        let expected = UInt8((0xFF - payloadSum) & 0xFF)
        return bytes[bytes.count - 1] == expected
    }

    enum DecodedResponse {
        case status(CoolerStatus, deviceID: [UInt8])
        case rgbStatus(RGBStatus, deviceID: [UInt8])
        case ack(command: UInt8, code: UInt8, deviceID: [UInt8])
    }

    static func decodeNotification(_ rawData: Data) -> DecodedResponse? {
        let bytes = [UInt8](rawData)
        guard verifyChecksum(bytes) else { return nil }

        let cmd = bytes[1]
        let deviceID = Array(bytes[2..<8])
        let payloadLen = Int(bytes[8])
        guard payloadLen >= 4 else { return nil }

        let dataStart = 13
        let dataEnd = 9 + payloadLen
        guard dataEnd >= dataStart else { return nil }
        let body = Array(bytes[dataStart..<dataEnd])

        switch cmd {
        case Command.pollStatus.rawValue:
            // Expected 8 bytes: [0x03, power, mode, tempRaw, fanSpeed, voltageRaw, 0x00, watts]
            guard body.count >= 8 else { return nil }
            var status = CoolerStatus()
            status.isPoweredOn = (body[1] != 0)
            status.mode = CoolingMode(rawValue: body[2]) ?? .aiSmart
            status.tempRaw = body[3]
            status.fanSpeed = Int(body[4])
            status.voltageRaw = body[5]
            status.powerWatts = Int(body[7])
            status.hasReceivedTelemetry = true
            return .status(status, deviceID: deviceID)

        case Command.pollRGB.rawValue:
            // Expected 6 bytes: [brightness (0..100), rgbMode (1..6), speed (1..100), R, G, B]
            guard body.count >= 6 else { return nil }
            var rgb = RGBStatus()
            rgb.brightness = min(100, Int(body[0]))
            rgb.mode = RGBMode(rawValue: body[1]) ?? .normalRainbow
            rgb.speed = max(1, min(100, Int(body[2])))
            rgb.color = RGBColor(r: body[3], g: body[4], b: body[5])
            rgb.hasReceivedState = true
            return .rgbStatus(rgb, deviceID: deviceID)

        default:
            let ackCode = body.first ?? 0x00
            return .ack(command: cmd, code: ackCode, deviceID: deviceID)
        }
    }

    static func hexString(_ data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
