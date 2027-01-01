import SwiftUI

struct ContentView: View {
    @StateObject private var ble = CoolerBLEManager()
    @AppStorage("kiri.tempOffset") private var tempOffset: Int = 64
    @AppStorage("kiri.appearance") private var appearanceRaw: String = AppAppearance.system.rawValue

    @State private var showScanner = false
    @State private var showSettings = false

    private var selectedAppearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    private var isConnected: Bool {
        ble.connectionState.isConnected
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ThermalAmbientBackdrop(
                    isConnected: isConnected,
                    isPoweredOn: ble.coolerStatus.isPoweredOn,
                    temperatureC: ble.coolerStatus.temperatureCelsius(offset: tempOffset),
                    isOverclock: ble.coolerStatus.isOverclockActive,
                    rgbStatus: ble.rgbStatus
                )

                ScrollView {
                    VStack(spacing: 16) {
                        connectionBanner

                        if let err = ble.lastError {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text(err)
                                    .font(.caption)
                                    .foregroundColor(.primary)
                                Spacer()
                                Button {
                                    ble.lastError = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption2.bold())
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(14)
                            .liquidGlassCard(cornerRadius: 18, tint: .orange.opacity(0.22))
                        }

                        quickToggleRow

                        TelemetryCardView(
                            status: ble.coolerStatus,
                            tempOffset: tempOffset,
                            isConnected: isConnected
                        )

                        ModeControlView(
                            activeMode: ble.coolerStatus.mode,
                            isEnabled: isConnected && ble.coolerStatus.isPoweredOn,
                            onSelect: { mode in
                                ble.setCoolingMode(mode)
                            }
                        )

                        FanSpeedCardView(
                            currentSpeed: ble.coolerStatus.fanSpeed,
                            isManualMode: ble.coolerStatus.mode == .manual,
                            isOverclockOn: ble.coolerStatus.isOverclockActive,
                            isEnabled: isConnected && ble.coolerStatus.isPoweredOn,
                            onSpeedChanged: { speed, dragging in
                                ble.setFanSpeed(speed, isDragging: dragging)
                            },
                            onSpeedFinished: { speed in
                                ble.finishFanSpeedDrag(speed)
                            },
                            onOverclockToggled: { enabled in
                                ble.setOverclock(enabled)
                            }
                        )

                        LightingControlView(
                            rgbStatus: ble.rgbStatus,
                            isEnabled: isConnected,
                            onSelectMode: { mode in
                                ble.setRGBMode(mode)
                            },
                            onSelectColor: { color in
                                ble.setRGBColor(color)
                            },
                            onBrightnessChanged: { brightness, dragging in
                                ble.setRGBBrightness(brightness, isDragging: dragging)
                            },
                            onBrightnessFinished: { brightness in
                                ble.finishBrightnessDrag(brightness)
                            },
                            onSpeedChanged: { speed, dragging in
                                ble.setRGBSpeed(speed, isDragging: dragging)
                            },
                            onSpeedFinished: { speed in
                                ble.finishRGBSpeedDrag(speed)
                            }
                        )
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Kiri TH28")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showScanner = true
                    } label: {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                    }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Menu {
                        ForEach(AppAppearance.allCases) { option in
                            Button {
                                appearanceRaw = option.rawValue
                            } label: {
                                Label(
                                    option.title,
                                    systemImage: selectedAppearance == option ? "checkmark" : option.iconName
                                )
                            }
                        }
                    } label: {
                        Image(systemName: selectedAppearance.iconName)
                    }

                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .sheet(isPresented: $showScanner) {
                DeviceScannerSheet(ble: ble)
                    .preferredColorScheme(selectedAppearance.colorScheme)
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheet(ble: ble, tempOffset: $tempOffset)
                    .preferredColorScheme(selectedAppearance.colorScheme)
            }
        }
    }

    private var connectionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: isConnected ? "cpu.fill" : "antenna.radiowaves.left.and.right")
                .foregroundColor(statusColor)
                .frame(width: 42, height: 42)
                .liquidGlassCircle(tint: statusColor.opacity(0.25), interactive: false)

            VStack(alignment: .leading, spacing: 2) {
                Text(isConnected ? ble.connectedDeviceName : "Kiri TH28 Pro Max")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.primary)
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: statusColor.opacity(0.6), radius: 4)
                    Text(ble.connectionState.statusText)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if isConnected {
                Button("Ngắt") {
                    ble.disconnect()
                }
                .font(.caption.weight(.semibold))
                .tint(.red)
                .adaptiveGlassButton(prominent: false)
                .controlSize(.small)
            } else {
                Button("Kết nối") {
                    showScanner = true
                }
                .font(.caption.weight(.semibold))
                .adaptiveGlassButton(prominent: true)
                .controlSize(.small)
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 24)
    }

    private var quickToggleRow: some View {
        AdaptiveGlassContainer(spacing: 12) {
            HStack(spacing: 12) {
                // Power button
                let powerOn = isConnected && ble.coolerStatus.isPoweredOn
                Button {
                    ble.setPower(!ble.coolerStatus.isPoweredOn)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "power")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(powerOn ? .white : .primary)
                            .frame(width: 44, height: 44)
                            .liquidGlassCircle(
                                tint: powerOn ? .accentColor : nil,
                                interactive: false
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nguồn")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                            Text(isConnected ? (powerOn ? "Đang chạy" : "Đã tắt") : "Chờ kết nối")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .liquidGlassCard(
                        cornerRadius: 22,
                        tint: powerOn ? .accentColor.opacity(0.18) : nil,
                        interactive: true
                    )
                }
                .buttonStyle(.plain)
                .disabled(!isConnected)
                .opacity(isConnected ? 1.0 : 0.65)

                // Lights Off / Do Not Disturb button
                let dndOn = isConnected && ble.rgbStatus.isLightsOff
                Button {
                    ble.toggleLightsOff()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "moon.stars.fill")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(dndOn ? .white : .primary)
                            .frame(width: 44, height: 44)
                            .liquidGlassCircle(
                                tint: dndOn ? .indigo : nil,
                                interactive: false
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tắt đèn")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                            Text(isConnected ? (dndOn ? "Đang bật" : "Không làm phiền") : "Chờ kết nối")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .liquidGlassCard(
                        cornerRadius: 22,
                        tint: dndOn ? .indigo.opacity(0.22) : nil,
                        interactive: true
                    )
                }
                .buttonStyle(.plain)
                .disabled(!isConnected)
                .opacity(isConnected ? 1.0 : 0.65)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: ble.coolerStatus.isPoweredOn)
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: ble.rgbStatus.isLightsOff)
    }

    private var statusColor: Color {
        switch ble.connectionState {
        case .connected: return .green
        case .scanning, .connecting: return .orange
        case .bluetoothOff, .unauthorized: return .red
        case .disconnected: return .gray
        }
    }
}
