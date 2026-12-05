import SwiftUI
import UIKit

/// A small, parameterised motion system for Navapp. The profiles are tuned by mass,
/// stiffness and damping rather than SwiftUI's one-size spring presets.
enum NavMotionEngine {
    enum Element {
        case control, chip, card, drawer, sheet
    }

    struct Physics {
        let mass: CGFloat
        let stiffness: CGFloat
        let damping: CGFloat
        let overshoot: CGFloat
        let glow: Double

        var animation: Animation {
            .interpolatingSpring(mass: mass, stiffness: stiffness, damping: damping, initialVelocity: 0)
        }
    }

    private static var style: MotionStyle { AppSettings.shared.motionStyle }

    static func physics(for element: Element) -> Physics {
        let base: Physics
        switch element {
        case .control:
            base = Physics(mass: 0.48, stiffness: 520, damping: 31, overshoot: 0.035, glow: 0.10)
        case .chip:
            base = Physics(mass: 0.68, stiffness: 410, damping: 30, overshoot: 0.045, glow: 0.13)
        case .card:
            base = Physics(mass: 1.05, stiffness: 285, damping: 28, overshoot: 0.055, glow: 0.16)
        case .drawer:
            base = Physics(mass: 1.28, stiffness: 225, damping: 27, overshoot: 0.065, glow: 0.18)
        case .sheet:
            base = Physics(mass: 1.42, stiffness: 205, damping: 28, overshoot: 0.055, glow: 0.20)
        }

        switch style {
        case .fast:
            return Physics(mass: base.mass * 0.90, stiffness: base.stiffness * 1.18,
                           damping: base.damping * 0.94, overshoot: base.overshoot, glow: base.glow)
        case .standard:
            return base
        case .gentle:
            return Physics(mass: base.mass * 1.12, stiffness: base.stiffness * 0.82,
                           damping: base.damping * 1.08, overshoot: base.overshoot * 0.55, glow: base.glow * 0.8)
        }
    }

    static func animation(for element: Element) -> Animation {
        physics(for: element).animation
    }

    /// Converts the finger's predicted end position into a stable detent choice.
    /// A fast flick gets a little more travel; a slow release settles near the closest stop.
    static func projectedPosition(current: CGFloat, predicted: CGFloat, velocity: CGFloat) -> CGFloat {
        let momentum = min(max(velocity * 0.075, -110), 110)
        return current + (predicted - current) * 0.82 + momentum
    }
}

/// A low-cost red/amber ambient wash for floating navigation surfaces.
struct NavAmbientGlow: View {
    var intensity: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Keep the ambient wash static and reduce its visual intensity when requested.
        let safeIntensity = reduceMotion ? intensity * 0.65 : intensity
        GeometryReader { proxy in
            ZStack {
                RadialGradient(
                    colors: [Vela.accent.opacity(0.17 * safeIntensity), .clear],
                    center: .bottom,
                    startRadius: 2,
                    endRadius: proxy.size.width * 0.82
                )
                RadialGradient(
                    colors: [Vela.amber.opacity(0.055 * safeIntensity), .clear],
                    center: .bottomTrailing,
                    startRadius: 0,
                    endRadius: proxy.size.width * 0.58
                )
            }
            .blendMode(.screen)
            .allowsHitTesting(false)
        }
        .accessibilityHidden(true)
    }
}

/// Reusable active-state glow with Reduce Motion support.
struct NavActiveGlow: ViewModifier {
    var active: Bool
    var color: Color = Vela.accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .shadow(color: Vela.accent.opacity(active ? 0.16 : 0), radius: active ? 12 : 0, y: 0)
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(active ? LinearGradient(colors: [Vela.accent.opacity(0.24), Color.white.opacity(0.07), Vela.accent.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing) : LinearGradient(colors: [Color.clear, Color.clear], startPoint: .top, endPoint: .bottom), lineWidth: 0.8)
                    .allowsHitTesting(false)
            }
            .animation(reduceMotion ? nil : NavMotionEngine.animation(for: .chip), value: active)
    }
}

extension View {
    func navActiveGlow(_ active: Bool, color: Color = Vela.accent) -> some View {
        modifier(NavActiveGlow(active: active, color: color))
    }
}
