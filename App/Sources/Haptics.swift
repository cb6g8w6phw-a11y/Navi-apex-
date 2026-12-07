import UIKit

@MainActor
enum Haptics {
    enum Level: String, CaseIterable, Identifiable {
        case off, light, medium, strong
        var id: String { rawValue }
        var label: String {
            switch self {
            case .off: return "Wyłączone"
            case .light: return "Delikatne"
            case .medium: return "Średnie"
            case .strong: return "Wyraźne"
            }
        }
    }

    /// The app-wide master switch and intensity are checked by every feedback path.
    static var level: Level {
        let settings = AppSettings.shared
        return settings.hapticsEnabled ? settings.hapticLevel : .off
    }

    static func tap() { play(.light) }
    static func light() { play(.light) }
    static func success() { play(.medium) }
    static func warning() { play(.medium) }

    /// Notification feedback follows the same master switch and selected intensity as taps.
    static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let current = level
        guard current != .off else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
        if current == .strong { impact(style: .medium) }
    }

    /// Selection feedback remains a selection tick, with a strength-dependent impact layered
    /// only for the two stronger settings (UIKit's selection generator has no intensity API).
    static func select() {
        let current = level
        guard current != .off else { return }
        let selection = UISelectionFeedbackGenerator()
        selection.prepare()
        selection.selectionChanged()
        switch current {
        case .off, .light: break
        case .medium: impact(style: .light)
        case .strong: impact(style: .medium)
        }
    }

    /// Used by sensor/turn feedback that has a meaningful UIKit impact style of its own.
    static func impact(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let current = level
        guard current != .off else { return }
        let intensity: CGFloat
        switch current {
        case .off: return
        case .light: intensity = 0.35
        case .medium: intensity = 0.65
        case .strong: intensity = 1.0
        }
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred(intensity: intensity)
    }

    static func play(_ minimum: Level) {
        let current = level
        let order: [Level] = [.off, .light, .medium, .strong]
        guard let actual = order.firstIndex(of: current),
              let required = order.firstIndex(of: minimum), actual >= required else { return }
        switch current {
        case .off: return
        case .light: impact(style: .light)
        case .medium: impact(style: .medium)
        case .strong: impact(style: .heavy)
        }
    }
}
