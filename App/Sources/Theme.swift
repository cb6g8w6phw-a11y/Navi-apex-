import SwiftUI
import UIKit

/**
 * Frost Ice palette: cool translucent surfaces with a single icy-blue accent.
 * Police, camera and road-status colors remain semantic and independent.
 */
enum Vela {
    static var black: Bool { AppSettings.shared.theme == .black }
    static let accent = Color(hex: 0x8FD3FF)
    static let accentSoft = Color(hex: 0x4FB3FF)
    static let accentDark = Color(hex: 0x0F3A5C)
    static let amber = Color(hex: 0xFFBD59)
    static let routeBlue = Color(hex: 0x2F7BFF)
    static let routeLine = Color(hex: 0x45DDF2)
    static let navGreen = Color(hex: 0x0F3A5C)
    static let navBand = Color(hex: 0x07121C)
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

    /// Filled controls use a deeper blue in dark mode so the dark label meets WCAG AA.
    static func accentColor(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x4FB3FF) : Color(hex: 0x0B6BB5)
    }
    static func onAccent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x04131F) : .white
    }
    static func accentText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x8FD3FF) : Color(hex: 0x0B6BB5)
    }
    static func sheet(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x05080C) : Color(hex: 0x0E151D)) : .white
    }
    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x0E151D) : Color(hex: 0x121A24)) : .white
    }
    static func ground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? .black : Color(hex: 0x080C12)) : Color(hex: 0xF2F5F9)
    }
    static func chip(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x121A24) : Color(hex: 0x1B2736)) : Color(hex: 0xEDF1F6)
    }
    static func tonal(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x1B2736) : Color(hex: 0x14304A)) : Color(hex: 0xD9EEFF)
    }
    static func onTonal(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xBFE6FF) : Color(hex: 0x0B4F85)
    }
    static func muted(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? (black ? Color(hex: 0x9A9AA0) : Color(hex: 0x7D8896)) : Color(hex: 0x64748B)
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

/** Polish labels for common Google place categories and opening-hour status strings. */
enum PlaceLocalization {
    private static let categories: [String: String] = [
        "discount shop": "Sklep dyskontowy",
        "discount store": "Sklep dyskontowy",
        "supermarket": "Supermarket",
        "grocery store": "Sklep spożywczy",
        "convenience store": "Sklep osiedlowy",
        "gas station": "Stacja paliw",
        "petrol station": "Stacja paliw",
        "restaurant": "Restauracja",
        "fast food restaurant": "Restauracja typu fast food",
        "cafe": "Kawiarnia",
        "coffee shop": "Kawiarnia",
        "bakery": "Piekarnia",
        "pharmacy": "Apteka",
        "drugstore": "Drogeria",
        "clothing store": "Sklep odzieżowy",
        "shoe store": "Sklep obuwniczy",
        "shopping mall": "Centrum handlowe",
        "department store": "Dom towarowy",
        "hardware store": "Sklep budowlany",
        "electronics store": "Sklep z elektroniką",
        "furniture store": "Sklep meblowy",
        "home goods store": "Sklep z wyposażeniem domu",
        "car repair": "Warsztat samochodowy",
        "auto repair shop": "Warsztat samochodowy",
        "car wash": "Myjnia samochodowa",
        "parking lot": "Parking",
        "hotel": "Hotel",
        "bar": "Bar",
        "park": "Park",
        "museum": "Muzeum",
        "tourist attraction": "Atrakcja turystyczna",
        "bus stop": "Przystanek autobusowy",
        "train station": "Dworzec kolejowy",
        "police": "Policja",
        "post office": "Poczta",
        "bank": "Bank",
        "atm": "Bankomat"
    ]

    static func category(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        return categories[value.lowercased()] ?? value
    }

    static func statusParts(_ raw: String) -> [String] {
        raw.components(separatedBy: " · ").map(localizeStatusPart)
    }

    private static func localizeStatusPart(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = value.lowercased()
        let mappings: [(String, String)] = [
            ("permanently closed", "Zamknięte na stałe"),
            ("temporarily closed", "Tymczasowo zamknięte"),
            ("closed", "Zamknięte"),
            ("open 24 hours", "Czynne całą dobę"),
            ("open", "Otwarte"),
            ("opens", "Otwiera się o"),
            ("closes", "Zamyka się o"),
            ("opening", "Wkrótce otwarte"),
            ("closing", "Wkrótce zamknięte")
        ]
        for (prefix, polish) in mappings where lower.hasPrefix(prefix) {
            var remainder = String(value.dropFirst(prefix.count))
            remainder = remainder.replacingOccurrences(of: #"^\s*at\s+"#, with: " ", options: .regularExpression)
            return polish + localizeTimes(remainder)
        }
        return localizeTimes(value)
    }

    private static func localizeTimes(_ value: String) -> String {
        let pattern = #"(?i)\b(\d{1,2})(?::(\d{2}))?\s*(AM|PM)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return value }
        let source = value as NSString
        var output = value
        for match in regex.matches(in: value, range: NSRange(location: 0, length: source.length)).reversed() {
            let hour = Int(source.substring(with: match.range(at: 1))) ?? 0
            let minute = match.range(at: 2).location == NSNotFound ? 0 : Int(source.substring(with: match.range(at: 2))) ?? 0
            let period = source.substring(with: match.range(at: 3)).uppercased()
            let hour24 = (hour % 12) + (period == "PM" ? 12 : 0)
            if let range = Range(match.range, in: output) {
                output.replaceSubrange(range, with: String(format: "%02d:%02d", hour24, minute))
            }
        }
        return output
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
            let parts = PlaceLocalization.statusParts(s)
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
            let rest = [place.distanceMeters.map(Fmt.distance), PlaceLocalization.category(place.category), place.priceText].compactMap { $0 }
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
                            colors: [Color(hex: 0x173A57), Color(hex: 0x08141F)],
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
                        .foregroundColor(Vela.accent)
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
