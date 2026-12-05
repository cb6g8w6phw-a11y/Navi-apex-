import SwiftUI

enum KiteMotion {
    static let tap = Animation.spring(response: 0.20, dampingFraction: 0.74, blendDuration: 0.04)
    static let quick = Animation.spring(response: 0.26, dampingFraction: 0.82, blendDuration: 0.05)
    static let standard = Animation.spring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.06)
    static let settle = Animation.spring(response: 0.40, dampingFraction: 0.90, blendDuration: 0.08)
}

/** Gives the end-trip confirmation buttons a brief pressed-state response. */
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(KiteMotion.tap, value: configuration.isPressed)
    }
}
