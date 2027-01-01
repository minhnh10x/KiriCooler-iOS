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
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(isManualMode ? .accentColor : .secondary)
                    .monospacedDigit()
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
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .opacity(isEnabled ? 1.0 : 0.55)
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
