import SwiftUI

struct FanSpeedCardView: View {
    let currentSpeed: Int
    let isManualMode: Bool
    let isOverclockOn: Bool
    let isEnabled: Bool
    let onSpeedChanged: (Int, Bool) -> Void
    let onSpeedFinished: (Int) -> Void
    let onOverclockToggled: (Bool) -> Void

    @State private var localSpeed: Double = 50
    @State private var isDragging: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Tốc độ quạt", systemImage: "speedometer")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)

                Spacer()

                Text(isManualMode ? "\(Int(localSpeed.rounded()))%" : "Theo chế độ")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(isManualMode ? (isOverclockOn ? .orange : .accentColor) : .secondary)
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .liquidGlassCapsule(tint: isOverclockOn ? .orange.opacity(0.22) : nil)
            }

            HStack(spacing: 12) {
                Image(systemName: "fanblades")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Slider(
                    value: Binding(
                        get: { localSpeed },
                        set: { newVal in
                            localSpeed = newVal
                            if isDragging {
                                onSpeedChanged(Int(newVal.rounded()), true)
                            }
                        }
                    ),
                    in: 1...100,
                    step: 1,
                    onEditingChanged: { editing in
                        isDragging = editing
                        if !editing {
                            onSpeedFinished(Int(localSpeed.rounded()))
                        }
                    }
                )
                .tint(isOverclockOn ? .orange : .accentColor)
                .disabled(!isEnabled)

                Image(systemName: "fanblades.fill")
                    .font(.subheadline)
                    .foregroundColor(isOverclockOn ? .orange : .accentColor)
            }

            Divider()
                .opacity(0.5)

            Toggle(isOn: Binding(
                get: { isOverclockOn },
                set: { newValue in
                    onOverclockToggled(newValue)
                }
            )) {
                HStack(spacing: 10) {
                    Image(systemName: "flame.fill")
                        .foregroundColor(isOverclockOn ? .orange : .secondary)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Chế độ Ép xung (Overclock)")
                            .font(.subheadline.weight(.semibold))
                        Text(isOverclockOn ? "Đang chạy tối đa 100% công suất" : "Đẩy công suất quạt & sò lạnh lên tối đa")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .tint(.orange)
            .disabled(!isEnabled)
        }
        .padding(18)
        .liquidGlassCard(
            cornerRadius: 26,
            tint: isOverclockOn ? .orange.opacity(0.18) : nil
        )
        .opacity(isEnabled ? 1.0 : 0.6)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isOverclockOn)
        .onAppear {
            localSpeed = Double(max(1, currentSpeed))
        }
        .onChange(of: currentSpeed) { newSpeed in
            if !isDragging {
                localSpeed = Double(max(1, newSpeed))
            }
        }
    }
}
