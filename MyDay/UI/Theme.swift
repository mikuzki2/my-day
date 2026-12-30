import SwiftUI
import UIKit

extension Color {
    /// Отдельный оттенок для светлой и тёмной темы.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    static let page = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let track = Color(uiColor: .tertiarySystemFill)
    /// Знак поверх яркой заливки: белый в светлой теме, чёрный в тёмной.
    static let onTint = Color(uiColor: .systemBackground)

    static let brand = Color(light: 0x0F7B55, dark: 0x3DCB93)
    static let brandSoft = Color(light: 0xA9DCC6, dark: 0x1F5C45)
    static let flame = Color(light: 0xD9591C, dark: 0xFF8A4C)
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension HabitTint {
    var color: Color {
        switch self {
        case .indigo: Color(light: 0x5552D0, dark: 0x9B99F7)
        case .orange: Color(light: 0xD9591C, dark: 0xFF8A4C)
        case .blue: Color(light: 0x0E769E, dark: 0x4DBBE0)
        }
    }
}

/// Кнопка-карточка слегка сжимается под пальцем.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension View {
    func cardStyle(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: .rect(cornerRadius: 22))
    }
}

/// Полоса заполнения: уровень, лимит.
struct Meter: View {
    var value: Double
    var tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.track)
                Capsule().fill(tint)
                    .frame(width: max(value > 0 ? 8 : 0, proxy.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
