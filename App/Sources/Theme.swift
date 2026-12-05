import SwiftUI
import UIKit

/**
 * OnePlus Red palette: bright red for active controls, deeper reds for filled surfaces,
 * with separate semantic colors for cameras, police and road status.
 */
enum Vela {
    static var black: Bool { AppSettings.shared.theme == .black }
    static let accent = Color(hex: 0xFF3B3F)
    static let accentSoft = Color(hex: 0xB3161B)
    static let accentDark = Color(hex: 0x7A1418)
    static let amber = Color(hex: 0xFFBD59)
    static let routeBlue = Color(hex: 0x2F7BFF)
    static let navGreen = Color(hex: 0x7A1418)
    static let navBand = Color(hex: 0x1A0708)
    static let open = Color(hex: 0x16A34A)
    static let openDark = Color(hex: 0x4ADE80)
    /// Dark red reserved for filled closed-state alerts and pills.
    static let closedFill = Color(hex: 0x7F1D1D)
    /// High-contrast closed-state text on both dark and light surfaces.
    static func closedText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xFF8A8D) : Color(hex: 0xB91C1C)
    }
    static let star = Color(hex: 0xF9AB00)
    static let camera = Color(hex: 0xFF8A00)
    static let police = Color(hex: 0x2F7BFF)

    /// Filled controls use a deeper red in dark mode so white labels meet WCAG AA.
    static func accentColor(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? accentSoft : Color(hex: 0xE5262B)
    }
    static func onAccent(_ scheme: ColorScheme) -> Color { .white }
    static func accentText(_ scheme: ColorScheme) -> Color { scheme == .dark ? accent : accentSoft }
    static func sheet(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x080405) : Color(hex: 0x140B0C)) : .white
    }
    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x140B0C) : Color(hex: 0x1A0F10)) : .white
    }
    static func ground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? .black : Color(hex: 0x0D0708)) : Color(hex: 0xF2F5F9)
    }
    static func chip(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x1A0F10) : Color(hex: 0x261416)) : Color(hex: 0xEDF1F6)
    }
    static func tonal(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x261416) : Color(hex: 0x3A1517)) : Color(hex: 0xFFE1E2)
    }
    static func onTonal(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xFFB8BA) : Color(hex: 0x8C1D22)
    }
    static func muted(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x9A9AA0) : Color(hex: 0xA7A0A1)) : Color(hex: 0x64748B)
    }
}

/** Kite's type: rounded, and never smaller than a size that reads from a phone holder. */
struct KiteType: ViewModifier {
    func body(content: Content) -> some View {
        content.fontDesign(.rounded).dynamicTypeSize(.xLarge...)
    }
}

/** Consistent solid dark list surfaces used throughout settings and subpages. */
struct KiteList: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden).background(PageBackdrop())
            .environment(\.defaultMinListRowHeight, 56).listRowSeparator(.hidden)
            .listRowBackground(GlassListRow()).tint(Vela.accentText(scheme))
    }
}
struct GlassListRow: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Vela.surface(.dark))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 1))
            .padding(.vertical, 2.5)
    }
}
struct PageBackdrop: View {
    var body: some View { Vela.ground(.dark).ignoresSafeArea() }
}

extension View {
    func kiteType() -> some View { modifier(KiteType()) }
    func kiteList() -> some View { modifier(KiteList()) }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

enum Fmt {
    /** 12345 -> "12 345", the odometer way. */
    static func thousand(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    static var metric: Bool {
        switch AppSettings.shared.units {
        case .metric: return true
        case .imperial, .yards: return false
        case .auto: return Locale.current.measurementSystem == .metric
        }
    }

    /** Short distances in yards, the British way. */
    static var yards: Bool {
        switch AppSettings.shared.units {
        case .yards: return true
        case .auto: return Locale.current.measurementSystem == .uk
        default: return false
        }
    }

    static func distance(_ m: Double) -> String {
        if metric {
            if m < 950 { return "\(Int((m / 10).rounded()) * 10) m" }
            return m < 9_950 ? String(format: "%.1f km", m / 1000) : "\(Int((m / 1000).rounded())) km"
        }
        if yards {
            let yd = m * 1.09361
            if yd < 500 { return "\(max(Int((yd / 10).rounded()) * 10, 10)) yd" }
        } else {
            let ft = m * 3.28084
            if ft < 1000 { return "\(max(Int((ft / 50).rounded()) * 50, 50)) ft" }
        }
        let mi = m / 1609.344
        return mi < 9.95 ? String(format: "%.1f mi", mi) : "\(Int(mi.rounded())) mi"
    }

    /** Słowa dla lektora: „400 metrów”, „1,2 kilometra”. */
    static func spokenDistance(_ m: Double) -> String {
        if metric {
            if m < 950 {
                let meters = max(50, Int((m / 50).rounded()) * 50)
                return "\(meters) metrów"
            }
            let km = m / 1000
            if km < 1.05 { return "1 kilometr" }
            let shown = (km * 10).rounded() / 10
            if abs(shown - shown.rounded()) > 0.05 {
                return String(format: "%.1f", shown).replacingOccurrences(of: ".", with: ",") + " kilometra"
            }
            return "\(Int(shown.rounded())) \(Self.kilo(Int(shown.rounded())))"
        }
        if yards {
            let yd = m * 1.09361
            if yd < 500 { return "\(max(Int((yd / 50).rounded()) * 50, 50)) jardów" }
        } else {
            let ft = m * 3.28084
            if ft < 1000 { return "\(max(Int((ft / 100).rounded()) * 100, 100)) stóp" }
        }
        let mi = m / 1609.344
        if mi < 0.3 { return "ćwierć mili" }
        if mi < 0.6 { return "pół mili" }
        if mi < 0.9 { return "trzy czwarte mili" }
        return mi < 1.05 ? "1 mila" : String(format: "%.1f mili", mi).replacingOccurrences(of: ".", with: ",")
    }

    private static func kilo(_ n: Int) -> String {
        let mod10 = n % 10, mod100 = n % 100
        if mod10 >= 2 && mod10 <= 4 && !(mod100 >= 12 && mod100 <= 14) { return "kilometry" }
        if mod10 == 1 && mod100 != 11 { return "kilometr" }
        return "kilometrów"
    }

    /** Limit dla lektora: „50 kilometrów na godzinę”. */
    static func spokenSpeed(_ kmh: Double) -> String {
        if metric { return "\(Int((kmh / 5).rounded()) * 5) kilometrów na godzinę" }
        return "\(Int((kmh / 1.609344 / 5).rounded()) * 5) mil na godzinę"
    }

    /** A speed in the user's units, without the unit. */
    static func speed(_ kmh: Double) -> Int {
        Int((metric ? kmh : kmh / 1.609344).rounded())
    }

    static var speedUnit: String { metric ? "km/h" : "mph" }

    static func duration(_ s: Double) -> String {
        let mins = max(1, Int((s / 60).rounded()))
        if mins < 60 { return "\(mins) min" }
        let h = mins / 60, m = mins % 60
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    /** "2h 18m": the same, shorter, for the travel mode tabs where four have to fit side by side. */
    static func shortDuration(_ s: Double) -> String {
        let mins = max(1, Int((s / 60).rounded()))
        if mins < 60 { return "\(mins) min" }
        let h = mins / 60, m = mins % 60
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    static func arrival(_ s: Double) -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: Date().addingTimeInterval(s))
    }
}

func statusColor(_ p: Place, _ scheme: ColorScheme) -> Color {
    if p.permanentlyClosed { return Vela.closedText(scheme) }
    switch p.openNow {
    case true?: return scheme == .dark ? Vela.openDark : Vela.open
    case false?: return Vela.closedText(scheme)
    default: return .secondary
    }
}

/** "Open" in green, then "· Closes 9:30 PM" in gray, the way Vela splits Google's status. */
struct StatusText: View {
    let place: Place
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if place.permanentlyClosed {
            Label("Zamknięte na stałe", systemImage: "xmark.octagon.fill")
                .foregroundColor(Vela.closedText(scheme))
        } else if let s = place.statusText {
            let parts = s.components(separatedBy: " · ")
            HStack(spacing: 4) {
                if place.openNow == false {
                    Image(systemName: "xmark.octagon.fill")
                        .foregroundColor(Vela.closedText(scheme))
                }
                (Text(parts[0]).foregroundColor(statusColor(place, scheme))
                    + Text(parts.count > 1 ? " · " + parts.dropFirst().joined(separator: " · ") : "").foregroundColor(.secondary))
            }
        } else if place.openNow == false {
            Label("Zamknięte", systemImage: "xmark.octagon.fill")
                .foregroundColor(Vela.closedText(scheme))
        }
    }
}

struct Stars: View {
    let rating: Double

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<5, id: \.self) { i in
                let fill = rating - Double(i)
                Image(systemName: fill >= 0.75 ? "star.fill" : (fill >= 0.25 ? "star.leadinghalf.filled" : "star"))
                    .font(.system(size: 11))
                    .foregroundColor(Vela.star)
            }
        }
    }
}

/** "4.7 ★★★★★ (1,341) · 0.2 mi · Sushi restaurant · $10–20" */
struct PlaceMetaLine: View {
    let place: Place
    var showStars = true

    var body: some View {
        HStack(spacing: 4) {
            if let r = place.rating {
                Text(String(format: "%.1f", r)).foregroundColor(.primary)
                if showStars { Stars(rating: r) } else {
                    Image(systemName: "star.fill").font(.system(size: 10)).foregroundColor(Vela.star)
                }
                if let n = place.reviewCount { Text("(\(n.formatted()))") }
            }
            let rest = [place.distanceMeters.map(Fmt.distance), place.category, place.priceText].compactMap { $0 }
            if !rest.isEmpty {
                Text((place.rating != nil ? "· " : "") + rest.joined(separator: " · ")).lineLimit(1)
            }
        }
        .font(.subheadline)
        .foregroundColor(.secondary)
    }
}

/** Arrow for a maneuver, from SF Symbols. */
func maneuverSymbol(_ t: ManeuverType) -> String {
    switch t {
    case .depart, .straight, .unknown: return "arrow.up"
    case .arrive: return "mappin.circle.fill"
    case .turnLeft: return "arrow.turn.up.left"
    case .turnRight: return "arrow.turn.up.right"
    case .slightLeft, .keepLeft, .rampLeft, .forkLeft: return "arrow.up.left"
    case .slightRight, .keepRight, .rampRight, .forkRight: return "arrow.up.right"
    case .sharpLeft: return "arrow.down.left"
    case .sharpRight: return "arrow.down.right"
    case .uturn: return "arrow.uturn.down"
    case .merge: return "arrow.triangle.merge"
    case .roundabout: return "arrow.triangle.2.circlepath"
    }
}

/**
 * Glass for everything that floats over the map (buttons, the search bar, cards).
 * On iOS 26 and later this is Apple's real Liquid Glass; on older iPhones it falls back to
 * the frosted look Kite had before: the map shows through, blurred, with a thin bright edge.
 * Either way a sheen runs along the top, the way a real pane catches the light.
 */
/** (Named KiteGlass so it doesn't clash with SwiftUI's own Glass type on iOS 26.) */
/** Solid, low-glare surfaces for map controls and cards. */
struct KiteGlass<S: Shape>: ViewModifier {
    let shape: S
    var tint: Color? = nil
    var interactive = false
    func body(content: Content) -> some View {
        content.background(shape.fill(Vela.surface(.dark))
            .overlay(shape.stroke(Color.white.opacity(0.09), lineWidth: 1))
            .shadow(color: .black.opacity(0.30), radius: 12, y: 5))
    }
}
extension View {
    func glass<S: Shape>(_ shape: S) -> some View { modifier(KiteGlass(shape: shape)) }
    func glassButton<S: Shape>(_ shape: S, tint: Color? = nil) -> some View {
        modifier(KiteGlass(shape: shape, tint: tint, interactive: true))
    }
    func glassCard(_ radius: CGFloat = 24) -> some View { modifier(GlassCard(radius: radius)) }
}
struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }
    func body(content: Content) -> some View {
        content.background(shape.fill(Vela.surface(.dark))
            .overlay(shape.stroke(Color.white.opacity(0.07), lineWidth: 1))
            .shadow(color: .black.opacity(0.24), radius: 14, y: 6))
    }
}
struct GlassCircle: View {
    var body: some View {
        Circle().fill(Vela.chip(.dark))
            .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 1))
    }
}

struct IconBadge: View {
    let icon: String
    var color: Color
    var size: CGFloat = 44
    /** A corner radius for a squircle badge; leave it out for a circle. */
    var radius: CGFloat? = nil

    private var r: CGFloat { radius ?? size / 2 }

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(color)
                    .overlay(
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .fill(LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0)],
                                                 startPoint: .top, endPoint: .bottom))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .stroke(Color.white.opacity(0.26), lineWidth: 1)
                    )
                    .shadow(color: color.opacity(0.38), radius: 6, y: 3)
            )
    }
}

/** Round buttons floating on the map (layers, location, compass). */
struct MapFab: View {
    let icon: String
    var tint: Color = .primary
    var size: CGFloat = 56
    var prominent = false
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button {
            if prominent { Haptics.select() }
            action()
        } label: {
            if prominent {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color(hex: 0x4A1316), Color(hex: 0x1F0708)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                    Circle().strokeBorder(Vela.accent.opacity(0.62), lineWidth: 1.15)
                    Circle().stroke(Vela.accent.opacity(0.16), lineWidth: 5).padding(4)
                    Circle().fill(LinearGradient(
                        colors: [Color.white.opacity(0.13), .clear],
                        startPoint: .top, endPoint: .center
                    ))
                    Image(systemName: icon)
                        .font(.system(size: size * 0.36, weight: .semibold))
                        .foregroundColor(tint)
                }
                .frame(width: size, height: size)
                .shadow(color: Vela.accentSoft.opacity(0.34), radius: 16, y: 6)
                .shadow(color: .black.opacity(0.28), radius: 8, y: 4)
            } else {
                Image(systemName: icon)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundColor(tint)
                    .frame(width: size, height: size)
                    .glassButton(Circle())
            }
        }
        .buttonStyle(MapFABPressStyle())
    }
}

private struct MapFABPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.91 : 1)
            .rotationEffect(.degrees(configuration.isPressed ? -1.5 : 0))
            .animation(reduceMotion ? nil : NavMotionEngine.animation(for: .control),
                       value: configuration.isPressed)
    }
}

/** Pill buttons in sheets: filled teal for the main one, tonal for the rest. */
struct PillButton: View {
    let title: String
    let icon: String
    var filled = false
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 17, weight: .bold))
                Text(title).font(.body.weight(.bold))
            }
            .padding(.horizontal, 20)
            .frame(height: 52)
            .foregroundColor(filled ? Vela.onAccent(scheme) : Vela.onTonal(scheme))
            .background(Capsule().fill(filled ? Vela.accentColor(scheme) : Vela.tonal(scheme)))
        }
        .buttonStyle(.plain)
    }
}

struct CircleIconButton: View {
    let icon: String
    var tint: Color? = nil
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(tint ?? .primary)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(Vela.chip(scheme).opacity(scheme == .dark ? 0.75 : 0.9))
                        .overlay(Circle().stroke(Color.white.opacity(scheme == .dark ? 0.12 : 0.55), lineWidth: 1))
                )
        }
        .buttonStyle(.plain)
    }
}
