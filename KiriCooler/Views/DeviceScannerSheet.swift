import SwiftUI

struct DeviceScannerSheet: View {
    @ObservedObject var ble: CoolerBLEManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Hiện tất cả thiết bị BLE", isOn: $ble.showAllBLEDevices)
                        .onChange(of: ble.showAllBLEDevices) { _ in
                            ble.startScanning()
                        }
                } footer: {
                    Text("Mặc định chỉ hiển thị quạt Kiri TH28 Pro Max (tên bắt đầu bằng \"DS\"). Bật tùy chọn trên nếu thiết bị của bạn có tên khác.")
                }

                Section {
                    if ble.discoveredDevices.isEmpty {
                        HStack(spacing: 12) {
                            ProgressView()
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Đang tìm quạt Kiri TH28...")
                                    .font(.subheadline.weight(.medium))
                                Text("Đảm bảo quạt đã cắm nguồn và đã thoát Mini Program trên WeChat.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 8)
                    } else {
                        ForEach(ble.discoveredDevices) { device in
                            Button {
                                ble.connect(to: device)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(device.isKiriDevice ? Color.accentColor.opacity(0.15) : Color(.tertiarySystemFill))
                                            .frame(width: 40, height: 40)
                                        Image(systemName: device.isKiriDevice ? "fanblades.fill" : "antenna.radiowaves.left.and.right")
                                            .foregroundColor(device.isKiriDevice ? .accentColor : .secondary)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(device.name)
                                            .font(.body.weight(.semibold))
                                            .foregroundColor(.primary)
                                        Text(device.isKiriDevice ? "Kiri TH28 Pro Max · \(device.rssi) dBm" : "BLE · \(device.rssi) dBm")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Thiết bị tìm thấy")
                        Spacer()
                        Button("Quét lại") {
                            ble.startScanning()
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
            }
            .navigationTitle("Kết nối thiết bị")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") {
                        ble.stopScanning()
                        dismiss()
                    }
                }
            }
            .onAppear {
                ble.startScanning()
            }
            .onDisappear {
                ble.stopScanning()
            }
        }
    }
}
