import SwiftUI
import UIKit

/// Shared spring profiles for Navapp's controls, chips, cards, drawers and sheets.
enum NavMotionEngine {
    enum Element {
        case control, chip, card, drawer, sheet
    }

    struct Physics {
        let response: Double
        let dampingFraction: Double

        var animation: Animation {
            .spring(response: response, dampingFraction: dampingFraction)
        }
    }

    private static var style: MotionStyle { AppSettings.shared.motionStyle }

    static func physics(for element: Element) -> Physics {
        let base: Physics
        switch element {
        case .control:
            base = Physics(response: 0.30, dampingFraction: 0.86)
        case .chip:
            base = Physics(response: 0.34, dampingFraction: 0.82)
        case .card:
            base = Physics(response: 0.40, dampingFraction: 0.80)
        case .drawer:
            base = Physics(response: 0.46, dampingFraction: 0.78)
        case .sheet:
            base = Physics(response: 0.50, dampingFraction: 0.80)
        }

        switch style {
        case .fast:
            return Physics(response: base.response * 0.86, dampingFraction: base.dampingFraction)
        case .standard:
            return Physics(response: base.response, dampingFraction: base.dampingFraction)
        case .gentle:
            return Physics(response: base.response * 1.18, dampingFraction: base.dampingFraction)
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
