import SwiftUI

enum KiteMotion {
    private static var style: MotionStyle { AppSettings.shared.motionStyle }
    static var current: Animation {
        switch style {
        case .fast: return .spring(response: 0.22, dampingFraction: 0.74, blendDuration: 0.04)
        case .standard: return .spring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.06)
        case .gentle: return .spring(response: 0.48, dampingFraction: 0.94, blendDuration: 0.08)
        }
    }
    static var easeOut: Animation {
        switch style {
        case .fast: return .spring(response: 0.20, dampingFraction: 0.88, blendDuration: 0.04)
        case .standard: return .spring(response: 0.28, dampingFraction: 0.90, blendDuration: 0.06)
        case .gentle: return .spring(response: 0.40, dampingFraction: 0.94, blendDuration: 0.08)
        }
    }
    static var easeIn: Animation {
        switch style {
        case .fast: return .spring(response: 0.18, dampingFraction: 0.92, blendDuration: 0.04)
        case .standard: return .spring(response: 0.26, dampingFraction: 0.93, blendDuration: 0.06)
        case .gentle: return .spring(response: 0.38, dampingFraction: 0.96, blendDuration: 0.08)
        }
    }
    static var easeInOut: Animation {
        switch style {
        case .fast: return .spring(response: 0.24, dampingFraction: 0.84, blendDuration: 0.05)
        case .standard: return .spring(response: 0.36, dampingFraction: 0.88, blendDuration: 0.07)
        case .gentle: return .spring(response: 0.54, dampingFraction: 0.93, blendDuration: 0.10)
        }
    }
    static var bounce: Animation {
        switch style {
        case .fast: return .spring(response: 0.26, dampingFraction: 0.68)
        case .standard: return .spring(response: 0.34, dampingFraction: 0.82)
        case .gentle: return .spring(response: 0.48, dampingFraction: 0.94)
        }
    }
    static var pulse: Animation { easeInOut }
    /// A heavier spring reserved for large cards and shared-geometry morphs.
    static var morph: Animation {
        switch style {
        case .fast: return .spring(response: 0.38, dampingFraction: 0.84, blendDuration: 0.08)
        case .standard: return .spring(response: 0.52, dampingFraction: 0.87, blendDuration: 0.10)
        case .gentle: return .spring(response: 0.68, dampingFraction: 0.92, blendDuration: 0.12)
        }
    }
    static var tap: Animation { current }
    static var quick: Animation { easeOut }
    static var standard: Animation { current }
    static var settle: Animation { current }
    static var waveStep: CGFloat {
        switch style {
        case .fast: return 0.020
        case .standard: return 0.012
        case .gentle: return 0.007
        }
    }
    static var waveFrameRate: Float {
        switch style {
        case .fast: return 30
        case .standard: return 20
        case .gentle: return 12
        }
    }
    static var durationScale: Double {
        switch style {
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
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.965 : 1))
            .offset(y: reduceMotion ? 0 : (configuration.isPressed ? 1.2 : 0))
            .opacity(configuration.isPressed ? 0.94 : 1)
            .brightness(reduceMotion ? 0 : (configuration.isPressed ? 0.025 : 0))
            .shadow(color: Vela.tealLight.opacity(configuration.isPressed && !reduceMotion ? 0.16 : 0),
                    radius: configuration.isPressed && !reduceMotion ? 9 : 0, x: 0, y: 2)
            .animation(reduceMotion ? nil : KiteMotion.current, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { Haptics.tap() }
            }
    }
}
