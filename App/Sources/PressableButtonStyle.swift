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
        case .fast: return .easeOut(duration: 0.16)
        case .standard: return .easeOut(duration: 0.24)
        case .gentle: return .easeOut(duration: 0.36)
        }
    }
    static var easeIn: Animation {
        switch style {
        case .fast: return .easeIn(duration: 0.14)
        case .standard: return .easeIn(duration: 0.22)
        case .gentle: return .easeIn(duration: 0.34)
        }
    }
    static var easeInOut: Animation {
        switch style {
        case .fast: return .easeInOut(duration: 0.20)
        case .standard: return .easeInOut(duration: 0.30)
        case .gentle: return .easeInOut(duration: 0.44)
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
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.975 : 1))
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(reduceMotion ? nil : KiteMotion.current, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { Haptics.tap() }
            }
    }
}
