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
            ScrollView {
                VStack(spacing: 16) {
                    connectionBanner

                    if let err = ble.lastError {
                        HStack(spacing: 8) {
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
                        .padding(12)
                        .background(Color.orange.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
            .background(Color(.systemGroupedBackground))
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
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.16))
                    .frame(width: 40, height: 40)
                Image(systemName: isConnected ? "cpu.fill" : "antenna.radiowaves.left.and.right")
                    .foregroundColor(statusColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(isConnected ? ble.connectedDeviceName : "Kiri TH28 Pro Max")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.primary)
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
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
                .foregroundColor(.red)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.red.opacity(0.12))
                .clipShape(Capsule())
            } else {
                Button {
                    showScanner = true
                } label: {
                    Text("Kết nối")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.accentColor)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var quickToggleRow: some View {
        HStack(spacing: 12) {
            // Power button
            Button {
                ble.setPower(!ble.coolerStatus.isPoweredOn)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(
                                isConnected && ble.coolerStatus.isPoweredOn
                                    ? Color.accentColor
                                    : Color(.tertiarySystemFill)
                            )
                            .frame(width: 44, height: 44)
                        Image(systemName: "power")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(
                                isConnected && ble.coolerStatus.isPoweredOn ? .white : .primary
                            )
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Nguồn")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text(isConnected ? (ble.coolerStatus.isPoweredOn ? "Đang chạy" : "Đã tắt") : "Chờ kết nối")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!isConnected)
            .opacity(isConnected ? 1.0 : 0.6)

            // Lights Off / Do Not Disturb button
            Button {
                ble.toggleLightsOff()
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(
                                isConnected && ble.rgbStatus.isLightsOff
                                    ? Color.indigo
                                    : Color(.tertiarySystemFill)
                            )
                            .frame(width: 44, height: 44)
                        Image(systemName: "moon.stars.fill")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(
                                isConnected && ble.rgbStatus.isLightsOff ? .white : .primary
                            )
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tắt đèn")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text(isConnected ? (ble.rgbStatus.isLightsOff ? "Đang bật" : "Không làm phiền") : "Chờ kết nối")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!isConnected)
            .opacity(isConnected ? 1.0 : 0.6)
        }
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
