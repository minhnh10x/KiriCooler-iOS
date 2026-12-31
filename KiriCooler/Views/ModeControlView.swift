import SwiftUI

struct ModeControlView: View {
    let activeMode: CoolingMode
    let isEnabled: Bool
    let onSelect: (CoolingMode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Chế độ làm lạnh", systemImage: "snowflake")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)

                Spacer()

                if activeMode == .manual {
                    Text("Đang dùng tốc độ tùy chỉnh")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.orange)
                }
            }

            HStack(spacing: 12) {
                ForEach(CoolingMode.presetModes) { mode in
                    let isSelected = activeMode == mode
                    Button {
                        onSelect(mode)
                    } label: {
                        VStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(isSelected ? Color.accentColor : Color(.tertiarySystemFill))
                                    .frame(width: 54, height: 54)
                                    .shadow(
                                        color: isSelected ? Color.accentColor.opacity(0.35) : .clear,
                                        radius: 8,
                                        y: 4
                                    )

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
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .opacity(isEnabled ? 1.0 : 0.55)
    }
}
