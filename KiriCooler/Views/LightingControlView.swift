import SwiftUI

struct LightingControlView: View {
    let rgbStatus: RGBStatus
    let isEnabled: Bool
    let onSelectMode: (RGBMode) -> Void
    let onSelectColor: (RGBColor) -> Void
    let onBrightnessChanged: (Int, Bool) -> Void
    let onBrightnessFinished: (Int) -> Void
    let onSpeedChanged: (Int, Bool) -> Void
    let onSpeedFinished: (Int) -> Void

    @State private var localBrightness: Double = 100
    @State private var isDraggingBrightness: Bool = false
    @State private var localSpeed: Double = 50
    @State private var isDraggingSpeed: Bool = false
    @State private var pickerColor: Color = .cyan
    @State private var lastColorSendTime: TimeInterval = 0

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var headerBadgeText: String {
        if rgbStatus.isLightsOff {
            return "Đang tắt đèn"
        }
        if rgbStatus.mode.supportsSpeed {
            return "\(rgbStatus.mode.title) · Tốc độ \(Int(localSpeed.rounded()))%"
        }
        if rgbStatus.mode.supportsBrightness {
            return "\(rgbStatus.mode.title) · Sáng \(Int(localBrightness.rounded()))%"
        }
        return rgbStatus.mode.title
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Đèn LED RGB", systemImage: "lightbulb.led.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)

                Spacer()

                Text(headerBadgeText)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(rgbStatus.isLightsOff ? .secondary : .accentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .liquidGlassCapsule()
            }

            AdaptiveGlassContainer(spacing: 12) {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(RGBMode.allCases) { mode in
                        let isSelected = !rgbStatus.isLightsOff && rgbStatus.mode == mode
                        Button {
                            onSelectMode(mode)
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: mode.iconName)
                                    .font(.title3)
                                    .foregroundColor(isSelected ? .white : .primary)
                                    .frame(width: 50, height: 50)
                                    .liquidGlassCircle(
                                        tint: isSelected ? .accentColor : nil,
                                        interactive: true
                                    )

                                Text(mode.title)
                                    .font(.caption.weight(isSelected ? .semibold : .regular))
                                    .foregroundColor(isSelected ? .accentColor : .secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .disabled(!isEnabled)
                    }
                }
            }

            // LED Speed slider: shown ONLY for Tài lộc (0x02), Chiến thắng (0x03), Tàu lượn (0x04), Nhịp thở (0x05)
            if rgbStatus.mode.supportsSpeed {
                Divider()
                    .opacity(0.5)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Tốc độ LED RGB")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(Int(localSpeed.rounded()))%")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "tortoise.fill")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Slider(
                            value: Binding(
                                get: { localSpeed },
                                set: { newVal in
                                    localSpeed = newVal
                                    if isDraggingSpeed {
                                        onSpeedChanged(Int(newVal.rounded()), true)
                                    }
                                }
                            ),
                            in: 1...100,
                            step: 1,
                            onEditingChanged: { editing in
                                isDraggingSpeed = editing
                                if !editing {
                                    onSpeedFinished(Int(localSpeed.rounded()))
                                }
                            }
                        )
                        .tint(.accentColor)
                        .disabled(!isEnabled)

                        Image(systemName: "hare.fill")
                            .font(.subheadline)
                            .foregroundColor(.accentColor)
                    }
                }
            }

            // LED Brightness slider: shown ONLY for Đơn sắc (0x06)
            if rgbStatus.mode.supportsBrightness {
                Divider()
                    .opacity(0.5)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Độ sáng đèn LED")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(rgbStatus.isLightsOff ? "0%" : "\(Int(localBrightness.rounded()))%")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "sun.min")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Slider(
                            value: Binding(
                                get: { localBrightness },
                                set: { newVal in
                                    localBrightness = newVal
                                    if isDraggingBrightness {
                                        onBrightnessChanged(Int(newVal.rounded()), true)
                                    }
                                }
                            ),
                            in: 1...100,
                            step: 1,
                            onEditingChanged: { editing in
                                isDraggingBrightness = editing
                                if !editing {
                                    onBrightnessFinished(Int(localBrightness.rounded()))
                                }
                            }
                        )
                        .tint(.yellow)
                        .disabled(!isEnabled)

                        Image(systemName: "sun.max.fill")
                            .font(.subheadline)
                            .foregroundColor(.yellow)
                    }
                }
            }

            // Custom Color Picker + Quick Swatches when supported by active mode
            if rgbStatus.mode.usesCustomColor {
                Divider()
                    .opacity(0.5)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Màu LED (\(rgbStatus.color.hexString))")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)

                        Spacer()

                        ColorPicker("Chọn màu", selection: $pickerColor, supportsOpacity: false)
                            .labelsHidden()
                            .disabled(!isEnabled)
                            .onChange(of: pickerColor) { newColor in
                                let now = ProcessInfo.processInfo.systemUptime
                                guard now - lastColorSendTime >= 0.12 else { return }
                                lastColorSendTime = now
                                onSelectColor(RGBColor.fromSwiftUIColor(newColor))
                            }
                    }

                    HStack(spacing: 10) {
                        ForEach(RGBColor.presets, id: \.name) { preset in
                            let isSame = preset.color == rgbStatus.color
                            Button {
                                pickerColor = preset.color.swiftUIColor
                                onSelectColor(preset.color)
                            } label: {
                                Circle()
                                    .fill(preset.color.swiftUIColor)
                                    .frame(width: 28, height: 28)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(
                                                isSame ? Color.primary : Color.white.opacity(0.45),
                                                lineWidth: isSame ? 2.5 : 1
                                            )
                                    )
                                    .shadow(
                                        color: isSame ? preset.color.swiftUIColor.opacity(0.6) : .clear,
                                        radius: 6
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(!isEnabled)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 26)
        .opacity(isEnabled ? 1.0 : 0.6)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: rgbStatus.mode)
        .onAppear {
            localBrightness = Double(max(1, rgbStatus.brightness))
            localSpeed = Double(max(1, rgbStatus.speed))
            pickerColor = rgbStatus.color.swiftUIColor
        }
        .onChange(of: rgbStatus.brightness) { newVal in
            if !isDraggingBrightness && newVal > 0 {
                localBrightness = Double(newVal)
            }
        }
        .onChange(of: rgbStatus.speed) { newVal in
            if !isDraggingSpeed {
                localSpeed = Double(max(1, newVal))
            }
        }
        .onChange(of: rgbStatus.color) { newColor in
            pickerColor = newColor.swiftUIColor
        }
    }
}
