import SwiftUI

enum KiteMotion {
    static var current: Animation { NavMotionEngine.animation(for: .card) }
    static var easeOut: Animation { NavMotionEngine.animation(for: .control) }
    static var easeIn: Animation { NavMotionEngine.animation(for: .chip) }
    static var easeInOut: Animation { NavMotionEngine.animation(for: .card) }
    static var bounce: Animation { NavMotionEngine.animation(for: .control) }
    static var pulse: Animation { NavMotionEngine.animation(for: .chip) }
    static var morph: Animation { NavMotionEngine.animation(for: .drawer) }
    static var tap: Animation { NavMotionEngine.animation(for: .control) }
    static var quick: Animation { NavMotionEngine.animation(for: .control) }
    static var standard: Animation { NavMotionEngine.animation(for: .card) }
    static var settle: Animation { NavMotionEngine.animation(for: .sheet) }

    static var waveStep: CGFloat {
        switch AppSettings.shared.motionStyle {
        case .fast: return 0.020
        case .standard: return 0.012
        case .gentle: return 0.007
        }
    }
    static var waveFrameRate: Float {
        switch AppSettings.shared.motionStyle {
        case .fast: return 30
        case .standard: return 20
        case .gentle: return 12
        }
    }
    static var durationScale: Double {
        switch AppSettings.shared.motionStyle {
        case .fast: return 0.72
        case .standard: return 1.0
        case .gentle: return 1.35
        }
    }
}

struct HapticToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
            Spacer(minLength: 8)
            Toggle("", isOn: Binding(
                get: { configuration.isOn },
                set: { value in
                    guard value != configuration.isOn else { return }
                    Haptics.select()
                    configuration.isOn = value
                }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
        }
        .contentShape(Rectangle())
    }
}

struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.955 : 1))
            .offset(y: reduceMotion ? 0 : (configuration.isPressed ? 1.4 : 0))
            .opacity(configuration.isPressed ? 0.94 : 1)
            .brightness(reduceMotion ? 0 : (configuration.isPressed ? 0.025 : 0))
            .shadow(color: Vela.tealLight.opacity(configuration.isPressed && !reduceMotion ? 0.18 : 0),
                    radius: configuration.isPressed && !reduceMotion ? 10 : 0, x: 0, y: 2)
            .animation(reduceMotion ? nil : NavMotionEngine.animation(for: .control), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { Haptics.tap() }
            }
    }
}
