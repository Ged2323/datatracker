import SwiftUI

struct AppIconView: View {
    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.06, blue: 0.18),
                    Color(red: 0.04, green: 0.10, blue: 0.28),
                    Color(red: 0.02, green: 0.16, blue: 0.38)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle outer glow ring
            Circle()
                .stroke(Color.white.opacity(0.05), lineWidth: 55)
                .frame(width: 620, height: 620)

            // Track ring
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 72)
                .frame(width: 560, height: 560)

            // Main arc — ~72% fill, cyan→blue gradient
            Circle()
                .trim(from: 0, to: 0.72)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color(red: 0.0, green: 0.85, blue: 0.95),
                            Color(red: 0.15, green: 0.55, blue: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 72, lineCap: .round)
                )
                .frame(width: 560, height: 560)
                .rotationEffect(.degrees(-90))
                .shadow(color: Color(red: 0.0, green: 0.8, blue: 1.0).opacity(0.6), radius: 24)

            // Arc end dot glow
            Circle()
                .fill(Color(red: 0.0, green: 0.85, blue: 0.95))
                .frame(width: 40, height: 40)
                .offset(y: -280)
                .rotationEffect(.degrees(0.72 * 360 - 90))
                .shadow(color: Color.cyan.opacity(0.9), radius: 16)

            // Inner background disc
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.08, green: 0.12, blue: 0.30),
                            Color(red: 0.04, green: 0.08, blue: 0.22)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 200
                    )
                )
                .frame(width: 390, height: 390)

            // Signal icon
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 148, weight: .medium))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Color(red: 0.7, green: 0.9, blue: 1.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: Color.cyan.opacity(0.5), radius: 12)
        }
        .frame(width: 1024, height: 1024)
        .clipped()
    }
}

#Preview("App Icon") {
    AppIconView()
        .frame(width: 400, height: 400)
}

#Preview("App Icon Small (60pt)") {
    AppIconView()
        .frame(width: 60, height: 60)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
}
