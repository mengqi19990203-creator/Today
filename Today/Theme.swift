import SwiftUI

enum AppTheme {
    static let background = Color(hex: 0xFFF9F4)
    static let surface = Color.white
    static let ink = Color(hex: 0x2D292A)
    static let secondaryInk = Color(hex: 0x8C817B)
    static let tertiaryInk = Color(hex: 0xB4A9A2)

    static let coral = Color(hex: 0xEE7F66)
    static let coralDeep = Color(hex: 0xD9654C)
    static let peach = Color(hex: 0xFFE6DA)
    static let peachSoft = Color(hex: 0xFFF1EA)

    static let sage = Color(hex: 0x6C9A83)
    static let sageDeep = Color(hex: 0x4F7D68)
    static let sageSoft = Color(hex: 0xE8F1EB)

    static let butter = Color(hex: 0xF2C078)
    static let butterSoft = Color(hex: 0xFDF2DE)

    static let sky = Color(hex: 0x6F97B8)
    static let skySoft = Color(hex: 0xE6F0F6)

    static let stroke = Color(hex: 0x2D292A).opacity(0.055)
    static let shadow = Color(hex: 0x8A5E50).opacity(0.10)

    static let wordGradient = LinearGradient(
        colors: [Color(hex: 0xFFF7F0), Color(hex: 0xFFF0E6)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            AppTheme.background
            Circle()
                .fill(AppTheme.peach.opacity(0.55))
                .frame(width: 340, height: 340)
                .blur(radius: 70)
                .offset(x: -170, y: -300)
            Circle()
                .fill(AppTheme.sageSoft.opacity(0.95))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(x: 180, y: 80)
            Circle()
                .fill(AppTheme.butter.opacity(0.18))
                .frame(width: 220, height: 220)
                .blur(radius: 70)
                .offset(x: 120, y: 380)
        }
        .ignoresSafeArea()
    }
}

struct SoftCardModifier: ViewModifier {
    var padding: CGFloat = 18
    var radius: CGFloat = 24
    var fill: Color = AppTheme.surface

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(AppTheme.stroke, lineWidth: 1)
            )
            .shadow(color: AppTheme.shadow, radius: 18, x: 0, y: 9)
    }
}

extension View {
    func softCard(
        padding: CGFloat = 18,
        radius: CGFloat = 24,
        fill: Color = AppTheme.surface
    ) -> some View {
        modifier(SoftCardModifier(padding: padding, radius: radius, fill: fill))
    }
}
