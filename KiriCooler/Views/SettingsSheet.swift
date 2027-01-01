import SwiftUI

struct SettingsSheet: View {
    @ObservedObject var ble: CoolerBLEManager
    @Binding var tempOffset: Int
    @AppStorage("kiri.appearance") private var appearanceRaw: String = AppAppearance.system.rawValue
    @Environment(\.dismiss) private var dismiss

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.S"
        return f
    }()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Chế độ giao diện", selection: $appearanceRaw) {
                        ForEach(AppAppearance.allCases) { option in
                            Text(option.title).tag(option.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Giao diện")
                } footer: {
                    Text("Chọn chế độ Sáng, Tối hoặc tự động theo cài đặt của iPhone. Liquid Glass tự động điều chỉnh ánh sáng và độ tương phản theo giao diện.")
                }

                Section {
                    Picker("Mốc chuẩn nhanh", selection: $tempOffset) {
                        Text("-64 (Chuẩn)").tag(64)
                        Text("-60").tag(60)
                        Text("-50").tag(50)
                    }
                    .pickerStyle(.segmented)

                    Stepper(value: $tempOffset, in: 0...100) {
                        HStack {
                            Text("Offset nhiệt độ")
                            Spacer()
                            Text("-\(tempOffset)°C")
                                .foregroundColor(.secondary)
                                .monospacedDigit()
                        }
                    }

                    if ble.coolerStatus.hasReceivedTelemetry {
                        HStack {
                            Text("Xem trước hiển thị")
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(
                                String(
                                    format: "Raw 0x%02X (%d) → %d°C",
                                    ble.coolerStatus.tempRaw,
                                    ble.coolerStatus.tempRaw,
                                    ble.coolerStatus.temperatureCelsius(offset: tempOffset)
                                )
                            )
                            .font(.caption.monospaced())
                            .foregroundColor(.accentColor)
                        }
                    }
                } header: {
                    Text("Hiệu chỉnh nhiệt độ")
                } footer: {
                    Text("Mặc định -64 (0x40) đã khớp màn hình LED trên thân quạt Kiri TH28 Pro Max. Bạn có thể tinh chỉnh từng độ bằng nút +/- nếu cần.")
                }

                Section {
                    Toggle("Tự động kết nối lại khi mở app", isOn: Binding(
                        get: { ble.autoReconnect },
                        set: { ble.autoReconnect = $0 }
                    ))

                    Button(role: .destructive) {
                        ble.forgetSavedDevice()
                    } label: {
                        Label("Quên thiết bị đã lưu & Ngắt kết nối", systemImage: "trash")
                    }
                } header: {
                    Text("Kết nối Bluetooth")
                }

                Section {
                    if ble.packetLogs.isEmpty {
                        Text("Chưa có gói tin lệnh nào được gửi.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(ble.packetLogs.prefix(25)) { log in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(log.direction)
                                        .font(.caption2.bold())
                                        .foregroundColor(log.direction == "TX" ? .blue : .green)
                                    Text(log.command)
                                        .font(.caption2.weight(.semibold))
                                    Spacer()
                                    Text(Self.timeFormatter.string(from: log.timestamp))
                                        .font(.caption2.monospaced())
                                        .foregroundColor(.secondary)
                                }
                                Text(log.hex)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: {
                    HStack {
                        Text("Nhật ký gói tin BLE")
                        Spacer()
                        if !ble.packetLogs.isEmpty {
                            Button("Xóa") {
                                ble.clearLogs()
                            }
                            .font(.caption)
                        }
                    }
                }
            }
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        dismiss()
                    }
                }
            }
        }
    }
}
