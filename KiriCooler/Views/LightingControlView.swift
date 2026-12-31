import SwiftUI

struct LightingControlView: View {
    let rgbStatus: RGBStatus
    let isEnabled: Bool
    let onSelectMode: (RGBMode) -> Void
    let onSelectColor: (RGBColor) -> Void
    let onBrightnessChanged: (Int, Bool) -> Void
    let onBrightnessFinished: (Int) -> Void

    @State private var localBrightness: Double = 100
    @State private var isDraggingBrightness: Bool = false
    @State private var pickerColor: Color = .cyan
    @State private var lastColorSendTime: TimeInterval = 0

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Đèn LED RGB", systemImage: "lightbulb.led.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)

                Spacer()

                if rgbStatus.isLightsOff {
                    Text("Đang tắt đèn")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.secondary)
                } else {
                    Text("\(rgbStatus.mode.title) · \(Int(localBrightness.rounded()))%")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.accentColor)
                }
            }

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(RGBMode.allCases) { mode in
                    let isSelected = !rgbStatus.isLightsOff && rgbStatus.mode == mode
                    Button {
                        onSelectMode(mode)
                    } label: {
                        VStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(isSelected ? Color.accentColor : Color(.tertiarySystemFill))
                                    .frame(width: 48, height: 48)
                                    .shadow(
                                        color: isSelected ? Color.accentColor.opacity(0.32) : .clear,
                                        radius: 6,
                                        y: 3
                                    )

                                Image(systemName: mode.iconName)
                                    .font(.title3)
                                    .foregroundColor(isSelected ? .white : .primary)
                            }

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

            Divider()

            // LED Brightness slider
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Độ sáng đèn")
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

            // Custom Color Picker + Quick Swatches when supported by active mode
            if rgbStatus.mode.usesCustomColor {
                Divider()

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
                                                isSame ? Color.primary : Color.secondary.opacity(0.35),
                                                lineWidth: isSame ? 2.5 : 1
                                            )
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
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .opacity(isEnabled ? 1.0 : 0.55)
        .onAppear {
            localBrightness = Double(max(1, rgbStatus.brightness))
            pickerColor = rgbStatus.color.swiftUIColor
        }
        .onChange(of: rgbStatus.brightness) { newVal in
            if !isDraggingBrightness && newVal > 0 {
                localBrightness = Double(newVal)
            }
        }
        .onChange(of: rgbStatus.color) { newColor in
            pickerColor = newColor.swiftUIColor
        }
    }
}
