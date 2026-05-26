import SwiftUI

struct UsageRingView: View {
    let percent: Double
    let usageGB: Double
    let limitGB: Double

    private let lineWidth: CGFloat = 22
    private let size: CGFloat = 220
    private var radius: CGFloat { size / 2 }

    private var gradientColors: [Color] {
        switch percent {
        case ..<0.75: return [Color(red: 0.0, green: 0.85, blue: 1.0), Color(red: 0.2, green: 0.5, blue: 1.0)]
        case ..<0.90: return [Color.yellow, Color.orange]
        default:      return [Color.orange, Color.red]
        }
    }

    private var baseColor: Color {
        switch percent {
        case ..<0.75: return .cyan
        case ..<0.90: return .orange
        default:      return .red
        }
    }

    var body: some View {
        ZStack {
            // Track
            Circle()
                .stroke(Color.primary.opacity(0.07), lineWidth: lineWidth)

            // Glow bloom behind arc
            Circle()
                .trim(from: 0, to: max(0.001, percent))
                .stroke(baseColor.opacity(0.25),
                        style: StrokeStyle(lineWidth: lineWidth + 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .blur(radius: 8)

            // Main arc
            Circle()
                .trim(from: 0, to: max(0.001, percent))
                .stroke(
                    AngularGradient(
                        colors: gradientColors,
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.9), value: percent)

            // Tip dot
            if percent > 0.01 {
                Circle()
                    .fill(gradientColors.last ?? baseColor)
                    .frame(width: lineWidth, height: lineWidth)
                    .shadow(color: baseColor.opacity(0.9), radius: 8)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(360 * percent))
                    .animation(.easeInOut(duration: 0.9), value: percent)
            }

            // Center text
            VStack(spacing: 3) {
                Text(String(format: "%.2f", usageGB))
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())

                Text("of \(String(format: "%.0f", limitGB)) GB")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                Text(String(format: "%.0f%%", percent * 100))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(baseColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(baseColor)
                    .animation(.easeInOut, value: percent)
            }
        }
        .frame(width: size, height: size)
    }
}

#Preview {
    UsageRingView(percent: 0.62, usageGB: 9.3, limitGB: 15)
        .padding(40)
        .background(Color(.systemBackground))
}
