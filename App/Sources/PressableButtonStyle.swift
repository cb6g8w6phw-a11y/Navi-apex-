import SwiftUI

enum KiteMotion {
    static var current: Animation {
        switch AppSettings.shared.motionStyle {
        case .fast: return Animation.spring(response: 0.22, dampingFraction: 0.78, blendDuration: 0.04)
        case .standard: return Animation.spring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.06)
        case .gentle: return Animation.spring(response: 0.48, dampingFraction: 0.93, blendDuration: 0.08)
        }
    }
    static var tap: Animation { current }
    static var quick: Animation { current }
    static var standard: Animation { current }
    static var settle: Animation { current }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(KiteMotion.current, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { Haptics.tap() }
            }
    }
}
