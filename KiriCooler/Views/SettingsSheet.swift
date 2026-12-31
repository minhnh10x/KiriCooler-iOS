import SwiftUI

struct SettingsSheet: View {
    @ObservedObject var ble: CoolerBLEManager
    @Binding var tempOffset: Int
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
                    Picker("Mốc chuẩn nhanh", selection: $tempOffset) {
                        Text("-60 (Mặc định)").tag(60)
                        Text("-50").tag(50)
                        Text("-40").tag(40)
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
                    Text("So sánh nhiệt độ trên app với màn hình LED trên thân quạt Kiri TH28. Nếu lệch, chọn mốc -60 / -50 / -40 hoặc chỉnh từng độ bằng nút +/-.")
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
