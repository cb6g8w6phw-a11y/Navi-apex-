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
    static var level: Level {
        get {
            let settings = AppSettings.shared
            return settings.hapticsEnabled ? settings.hapticLevel : .off
        }
        set { AppSettings.shared.hapticLevel = newValue }
    }
    static func tap() { play(.light) }
    static func light() { play(.light) }
    static func select() {
        guard level != .off else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
    static func success() { play(.medium) }
    static func warning() { play(.medium) }
    static func play(_ min: Level) {
        let l = level
        guard l != .off else { return }
        let order: [Level] = [.off, .light, .medium, .strong]
        guard let a = order.firstIndex(of: l), let b = order.firstIndex(of: min), a >= b else { return }
        switch l {
        case .off: return
        case .light: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .medium: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .strong: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        }
    }
}
