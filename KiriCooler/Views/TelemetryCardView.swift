import SwiftUI

struct TelemetryCardView: View {
    let status: CoolerStatus
    let tempOffset: Int
    let isConnected: Bool

    private var currentTemp: Int {
        status.temperatureCelsius(offset: tempOffset)
    }

    private var tempAccentColor: Color {
        guard isConnected && status.hasReceivedTelemetry else { return .secondary }
        if currentTemp <= 0 {
            return Color(red: 0.22, green: 0.82, blue: 1.0)
        } else if currentTemp <= 12 {
            return .cyan
        } else if currentTemp <= 22 {
            return .blue
        } else {
            return .orange
        }
    }

    private var powerFraction: Double {
        min(1.0, max(0.0, Double(status.powerWatts) / 37.0))
    }

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Label("Thông số hoạt động", systemImage: "thermometer.snowflake")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)

                Spacer()

                if isConnected && status.hasReceivedTelemetry && status.voltageRaw > 0 {
                    Text(String(format: "%.1fV PD", status.inputVoltage))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.primary.opacity(0.85))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule()
                }
            }

            HStack(spacing: 0) {
                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(isConnected && status.hasReceivedTelemetry ? "\(currentTemp)" : "--")
                            .font(.system(size: 50, weight: .bold, design: .rounded))
                            .foregroundColor(tempAccentColor)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: currentTemp)
                        Text("°C")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(tempAccentColor.opacity(0.85))
                    }
                    Text("Nhiệt độ hiện tại")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)

                Divider()
                    .frame(height: 56)
                    .opacity(0.5)

                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(isConnected && status.hasReceivedTelemetry ? "\(status.powerWatts)" : "--")
                            .font(.system(size: 50, weight: .bold, design: .rounded))
                            .foregroundColor(status.powerWatts >= 28 ? .orange : .primary)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: status.powerWatts)
                        Text("W")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                    Text("Công suất (Tối đa 37W)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
            }

            if isConnected && status.hasReceivedTelemetry {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.10))
                            .frame(height: 7)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [.cyan, .blue, status.powerWatts >= 28 ? .orange : .indigo],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(8, geo.size.width * powerFraction), height: 7)
                            .shadow(color: (status.powerWatts >= 28 ? Color.orange : Color.cyan).opacity(0.45), radius: 6)
                            .animation(.easeOut(duration: 0.35), value: powerFraction)
                    }
                }
                .frame(height: 7)
            }
        }
        .padding(20)
        .liquidGlassCard(cornerRadius: 28)
    }
}
