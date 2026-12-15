import SwiftUI

enum Theme {
    static let background = Color(hex: 0x070A0F)
    static let surface = Color(hex: 0x111823)
    static let surfaceRaised = Color(hex: 0x1A2331)
    static let accent = Color(hex: 0x5B8DEF)
    static let up = Color(hex: 0x2ED573)
    static let down = Color(hex: 0xFF5C6C)
    static let textPrimary = Color(hex: 0xF3F6FB)
    static let textSecondary = Color(hex: 0x8D97A8)
    static let textTertiary = Color(hex: 0x5B6575)
    static let stroke = Color.white.opacity(0.07)

    static func changeColor(_ value: Double) -> Color {
        value >= 0 ? up : down
    }

    static func softColor(_ value: Double) -> Color {
        (value >= 0 ? up : down).opacity(0.15)
    }
}

extension Color {
    init(hex: UInt32) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue)
    }
}

private struct CardBackground: ViewModifier {
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardBackground(padding: padding))
    }

    func sectionLabel() -> some View {
        self.font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Theme.textSecondary)
            .textCase(.uppercase)
            .tracking(0.6)
    }
}
