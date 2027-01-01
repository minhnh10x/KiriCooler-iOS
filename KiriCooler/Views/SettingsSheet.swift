import SwiftUI

struct SettingsSheet: View {
    @ObservedObject var ble: CoolerBLEManager
    @Binding var tempOffset: Int
    @AppStorage("kiri.appearance") private var appearanceRaw: String = AppAppearance.system.rawValue
    @Environment(\.dismiss) private var dismiss

    private let baseOffset = 64

    private var selectedAppearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    /// Relative calibration delta against calibrated -64 (0x40) baseline.
    /// +1 means display 1°C warmer; -1 means display 1°C colder.
    private var tempDelta: Int {
        baseOffset - tempOffset
    }

    private var formattedDelta: String {
        if tempDelta == 0 {
            return "Chuẩn (0°C)"
        } else if tempDelta > 0 {
            return "+\(tempDelta)°C"
        } else {
            return "\(tempDelta)°C"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    appearanceCard
                    connectionCard
                    temperatureCard

                    Text("Kiri TH28 Pro Max · v2.1.0")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    // MARK: - Giao diện (Sáng / Tối / Theo thiết bị)

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Giao diện", icon: "paintbrush.fill", color: .purple)

            HStack(spacing: 10) {
                ForEach(AppAppearance.allCases) { option in
                    let isSelected = selectedAppearance == option
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            appearanceRaw = option.rawValue
                        }
                    } label: {
                        VStack(spacing: 8) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(themePreviewBackground(for: option))
                                    .frame(height: 44)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(
                                                isSelected ? Color.accentColor : Color.secondary.opacity(0.22),
                                                lineWidth: isSelected ? 2 : 1
                                            )
                                    )

                                Image(systemName: option.iconName)
                                    .font(.title3)
                                    .foregroundColor(themePreviewIconColor(for: option))
                            }

                            HStack(spacing: 4) {
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundColor(.accentColor)
                                }
                                Text(option.title)
                                    .font(.caption.weight(isSelected ? .semibold : .regular))
                                    .foregroundColor(isSelected ? .accentColor : .primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Kết nối Bluetooth

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Kết nối Bluetooth", icon: "antenna.radiowaves.left.and.right", color: .blue)

            Toggle(isOn: Binding(
                get: { ble.autoReconnect },
                set: { ble.autoReconnect = $0 }
            )) {
                HStack(spacing: 12) {
                    iconBadge("arrow.triangle.2.circlepath", color: .blue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tự động kết nối lại")
                            .font(.subheadline.weight(.medium))
                        Text("Tự kết nối với quạt đã lưu khi mở app")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .tint(.accentColor)

            Divider()

            Button(role: .destructive) {
                ble.forgetSavedDevice()
            } label: {
                HStack(spacing: 12) {
                    iconBadge("trash.fill", color: .red)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quên thiết bị & Ngắt kết nối")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.red)
                        Text(ble.connectionState.isConnected ? "Đang kết nối: \(ble.connectedDeviceName)" : "Xóa thiết bị Kiri TH28 đã ghi nhớ")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Hiệu chỉnh nhiệt độ

    private var temperatureCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionHeader("Hiệu chỉnh nhiệt độ", icon: "thermometer.medium", color: .cyan)
                Spacer()
                if tempDelta != 0 {
                    Button("Đặt lại") {
                        tempOffset = baseOffset
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.accentColor)
                }
            }

            HStack(spacing: 12) {
                iconBadge("plusminus", color: .cyan)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Bù trừ hiển thị")
                        .font(.subheadline.weight(.medium))
                    Text(formattedDelta)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(tempDelta == 0 ? .secondary : .accentColor)
                        .monospacedDigit()
                }

                Spacer()

                Stepper(
                    "",
                    value: Binding(
                        get: { tempDelta },
                        set: { newDelta in
                            let clamped = max(-20, min(20, newDelta))
                            tempOffset = baseOffset - clamped
                        }
                    ),
                    in: -20...20
                )
                .labelsHidden()
            }

            if ble.coolerStatus.hasReceivedTelemetry {
                Divider()
                HStack {
                    Text("Nhiệt độ đang hiển thị")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(ble.coolerStatus.temperatureCelsius(offset: tempOffset))°C")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.accentColor)
                        .monospacedDigit()
                }
            }

            Text("Đã cân chỉnh sẵn theo màn hình LED trên thân quạt Kiri TH28 Pro Max. Chỉ cần tăng/giảm nếu thấy sai lệch nhỏ.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String, icon: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundColor(color)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.secondary)
        }
    }

    private func iconBadge(_ systemName: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(color.opacity(0.14))
                .frame(width: 32, height: 32)
            Image(systemName: systemName)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(color)
        }
    }

    private func themePreviewBackground(for option: AppAppearance) -> Color {
        switch option {
        case .light:
            return Color(red: 0.96, green: 0.97, blue: 0.99)
        case .dark:
            return Color(red: 0.13, green: 0.14, blue: 0.18)
        case .system:
            return Color(.tertiarySystemFill)
        }
    }

    private func themePreviewIconColor(for option: AppAppearance) -> Color {
        switch option {
        case .light:
            return .orange
        case .dark:
            return .indigo
        case .system:
            return .primary
        }
    }
}
