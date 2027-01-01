import SwiftUI

struct ModeControlView: View {
    let activeMode: CoolingMode
    let isEnabled: Bool
    let onSelect: (CoolingMode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Chế độ làm lạnh", systemImage: "snowflake")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)

                Spacer()

                if activeMode == .manual {
                    Text("Tốc độ tùy chỉnh")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.orange)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .liquidGlassCapsule(tint: .orange.opacity(0.25))
                }
            }

            AdaptiveGlassContainer(spacing: 12) {
                HStack(spacing: 12) {
                    ForEach(CoolingMode.presetModes) { mode in
                        let isSelected = activeMode == mode
                        Button {
                            onSelect(mode)
                        } label: {
                            VStack(spacing: 8) {
                                ZStack {
                                    if mode == .aiSmart {
                                        Image(systemName: mode.iconName)
                                            .font(.title3.weight(.semibold))
                                            .foregroundColor(isSelected ? .white : .primary)
                                    } else {
                                        Text(mode.shortCode)
                                            .font(.headline.weight(.bold))
                                            .foregroundColor(isSelected ? .white : .primary)
                                    }
                                }
                                .frame(width: 56, height: 56)
                                .liquidGlassCircle(
                                    tint: isSelected ? .accentColor : nil,
                                    interactive: true
                                )

                                Text(mode == .aiSmart ? "AI Smart" : mode.title)
                                    .font(.caption.weight(isSelected ? .semibold : .regular))
                                    .foregroundColor(isSelected ? .accentColor : .secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .disabled(!isEnabled)
                    }
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 26)
        .opacity(isEnabled ? 1.0 : 0.6)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: activeMode)
    }
}
