import MapKit
import SwiftUI

/**
 * The weather where you are: the small badge on the map and the sheet behind it. From Open-Meteo
 * (free, no key); only your position rounded to about 10 km is sent. The rain radar is the German
 * weather service's (DWD) open radar.
 */
@MainActor
final class WeatherNow: ObservableObject {
    static let shared = WeatherNow()

    struct Reading: Equatable {
        var temperature: Double
        var code: Int
        var isDay: Bool
    }

    struct Hour: Identifiable, Equatable {
        let id: String
        let label: String
        let temperature: Double
        let rain: Int
        let code: Int
        let isDay: Bool
    }

    struct Detail: Equatable {
        var feelsLike: Double
        var humidity: Int
        var wind: Double
        var gust: Double
        var rainNow: Double
        var high: Double
        var low: Double
        var sunrise: String
        var sunset: String
        var hours: [Hour]
    }

    @Published private(set) var reading: Reading?
    @Published private(set) var detail: Detail?
    private var key = ""
    private var at = Date.distantPast
    private var loading = false

    /** Fahrenheit only where miles are used with feet (the US); the UK uses miles but degrees Celsius. */
    static var fahrenheit: Bool { !Fmt.metric && !Fmt.yards }

    func refresh(lat: Double, lng: Double) async {
        let rLat = (lat * 10).rounded() / 10, rLng = (lng * 10).rounded() / 10
        let k = "\(rLat),\(rLng),\(Self.fahrenheit),\(Fmt.metric)"
        guard !loading, k != key || Date().timeIntervalSince(at) > 600 else { return }
        loading = true
        defer { loading = false }
        guard var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast") else { return }
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: String(rLat)),
            URLQueryItem(name: "longitude", value: String(rLng)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,weather_code,is_day,wind_speed_10m,wind_gusts_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min,sunrise,sunset"),
            URLQueryItem(name: "forecast_days", value: "2"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "temperature_unit", value: Self.fahrenheit ? "fahrenheit" : "celsius"),
            URLQueryItem(name: "wind_speed_unit", value: Fmt.metric ? "kmh" : "mph"),
        ]
        guard let url = comps.url,
              let (data, resp) = try? await URLSession.shared.data(from: url),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let cur = json["current"] as? [String: Any],
              let temp = cur["temperature_2m"] as? Double,
              let code = cur["weather_code"] as? Int else { return }
        let isDay = (cur["is_day"] as? Int ?? 1) == 1
        reading = Reading(temperature: temp, code: code, isDay: isDay)

        // The next twelve hours, found by comparing the local time strings ("2026-11-01T10:00").
        var hours: [Hour] = []
        if let h = json["hourly"] as? [String: Any], let times = h["time"] as? [String] {
            let temps = h["temperature_2m"] as? [Any] ?? []
            let rain = h["precipitation_probability"] as? [Any] ?? []
            let codes = h["weather_code"] as? [Any] ?? []
            let days = h["is_day"] as? [Any] ?? []
            let now = (cur["time"] as? String).map { String($0.prefix(13)) + ":00" } ?? ""
            for (i, t) in times.enumerated() where t >= now && hours.count < 12 {
                guard i < temps.count, let tv = temps[i] as? Double else { continue }
                hours.append(Hour(id: t, label: String(t.suffix(5)), temperature: tv,
                                  rain: i < rain.count ? (rain[i] as? Int ?? 0) : 0,
                                  code: i < codes.count ? (codes[i] as? Int ?? 3) : 3,
                                  isDay: i < days.count ? (days[i] as? Int ?? 1) == 1 : true))
            }
        }
        let daily = json["daily"] as? [String: Any]
        func first(_ name: String) -> Any? { (daily?[name] as? [Any])?.first }
        detail = Detail(feelsLike: cur["apparent_temperature"] as? Double ?? temp,
                        humidity: cur["relative_humidity_2m"] as? Int ?? 0,
                        wind: cur["wind_speed_10m"] as? Double ?? 0,
                        gust: cur["wind_gusts_10m"] as? Double ?? 0,
                        rainNow: cur["precipitation"] as? Double ?? 0,
                        high: first("temperature_2m_max") as? Double ?? temp,
                        low: first("temperature_2m_min") as? Double ?? temp,
                        sunrise: (first("sunrise") as? String).map { String($0.suffix(5)) } ?? "",
                        sunset: (first("sunset") as? String).map { String($0.suffix(5)) } ?? "",
                        hours: hours)
        key = k
        at = Date()
    }

    /** The picture for an Open-Meteo weather code (the WMO codes). */
    static func symbol(code: Int, isDay: Bool) -> String {
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...66: return "cloud.rain.fill"
        case 67: return "cloud.sleet.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 80...82: return "cloud.heavyrain.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    static func symbol(_ r: Reading) -> String { symbol(code: r.code, isDay: r.isDay) }

    /** Short localized condition for the compact map badge, including strong dry-weather wind. */
    static func symbol(_ r: Reading, wind: Double?) -> String {
        if let wind, wind >= 40, !(45...99).contains(r.code) { return "wind" }
        return symbol(r)
    }

    static func condition(_ r: Reading, wind: Double?) -> String {
        if r.code == 45 || r.code == 48 { return L.t("Mgła", "Nebel", "Fog") }
        if (51...57).contains(r.code) { return L.t("Lekki deszcz", "Nieselregen", "Light rain") }
        if (61...67).contains(r.code) || (80...82).contains(r.code) { return L.t("Pada", "Regen", "Rain") }
        if (71...77).contains(r.code) || r.code == 85 || r.code == 86 { return L.t("Śnieg", "Schnee", "Snow") }
        if (95...99).contains(r.code) { return L.t("Burza", "Gewitter", "Thunderstorm") }
        if let wind, wind >= 40 { return L.t("Wiatr", "Wind", "Windy") }
        switch r.code {
        case 0: return L.t("Słonecznie", "Sonnig", "Sunny")
        case 1, 2: return L.t("Zachmurzenie", "Bewölkt", "Cloudy")
        case 3: return L.t("Zachmurzenie", "Bewölkt", "Cloudy")
        default: return L.t("Zachmurzenie", "Bewölkt", "Cloudy")
        }
    }

    static func words(_ code: Int) -> String {
        switch code {
        case 0: return "Słonecznie"
        case 1: return "Przeważnie bezchmurnie"
        case 2: return "Częściowe zachmurzenie"
        case 3: return "Pochmurno"
        case 45, 48: return "Mgła"
        case 51...57: return "Mżawka"
        case 61...65: return "Deszcz"
        case 66, 67: return "Marznący deszcz"
        case 71...77: return "Śnieg"
        case 80...82: return "Przelotny deszcz"
        case 85, 86: return "Przelotny śnieg"
        case 95...99: return "Burza"
        default: return "Zachmurzenie"
        }
    }
}

/** A small round badge: the weather symbol over the temperature. Tap for the details and the radar. */
struct WeatherBall: View {
    @ObservedObject private var weather = WeatherNow.shared
    let action: () -> Void

    var body: some View {
        if let r = weather.reading {
            Button(action: action) {
                HStack(spacing: 10) {
                    Image(systemName: WeatherNow.symbol(r))
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 25, weight: .bold))
                        .frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Int(r.temperature.rounded()))°\(WeatherNow.fahrenheit ? "F" : "C")")
                            .font(.system(size: 21, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                        Text(WeatherNow.condition(r, wind: weather.detail?.wind))
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                            .foregroundColor(Color(hex: 0xC5D0DC))
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 13)
                .frame(height: 66)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: 0x07111D).opacity(0.96)))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(hex: 0x50627D).opacity(0.85), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.28), radius: 14, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Weather")
        }
    }
}

/** A tiny, weather-specific motion accent. It animates only while the badge is on screen. */
private struct WeatherBadgeIcon: View {
    let reading: WeatherNow.Reading
    let wind: Double?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animationActive = false

    private var motion: String {
        if reading.code == 45 || reading.code == 48 { return "fog" }
        if (71...77).contains(reading.code) || reading.code == 85 || reading.code == 86 { return "snow" }
        if (51...67).contains(reading.code) || (80...82).contains(reading.code) || (95...99).contains(reading.code) { return "rain" }
        if reading.code == 0 { return "sun" }
        if let wind, wind >= 40 { return "wind" }
        return "still"
    }

    private var motionAnimation: Animation {
        let scale = KiteMotion.durationScale
        switch motion {
        case "rain", "snow": return .linear(duration: (motion == "snow" ? 2.2 : 1.35) * scale).repeatForever(autoreverses: true)
        case "fog": return .easeInOut(duration: 3.2 * scale).repeatForever(autoreverses: true)
        case "sun": return .easeInOut(duration: 2.8 * scale).repeatForever(autoreverses: true)
        case "wind": return .easeInOut(duration: 1.9 * scale).repeatForever(autoreverses: true)
        default: return .default
        }
    }

    var body: some View {
        ZStack {
            Image(systemName: WeatherNow.symbol(reading, wind: wind))
                .symbolRenderingMode(.multicolor)
                .font(.system(size: 18, weight: .bold))
                .scaleEffect(motion == "sun" && animationActive ? 1.16 : (motion == "sun" ? 0.96 : 1))
                .rotationEffect(.degrees(motion == "wind" && animationActive ? 7 : (motion == "wind" ? -7 : 0)))
                .offset(x: motion == "wind" && animationActive ? 3 : 0)

            if motion == "rain" {
                ForEach(0..<2, id: \.self) { index in
                    Capsule()
                        .fill(Color(hex: 0x9CCFFF).opacity(0.9))
                        .frame(width: 2.4, height: 7)
                        .offset(x: index == 0 ? -7 : 7, y: animationActive ? 10 : -1)
                        .opacity(animationActive ? 0.25 : 0.9)
                }
            } else if motion == "snow" {
                ForEach(0..<2, id: \.self) { index in
                    Image(systemName: "snowflake")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(Color(hex: 0xD9F0FF))
                        .offset(x: index == 0 ? -8 : 8, y: animationActive ? 9 : -4)
                        .opacity(animationActive ? 0.35 : 0.95)
                }
            } else if motion == "fog" {
                VStack(spacing: 2) {
                    Capsule().fill(Color(hex: 0xD6E0EA).opacity(0.75)).frame(width: 18, height: 2)
                        .offset(x: animationActive ? 5 : -4)
                    Capsule().fill(Color(hex: 0xD6E0EA).opacity(0.55)).frame(width: 14, height: 2)
                        .offset(x: animationActive ? -5 : 4)
                }
                .offset(y: 7)
            }
        }
        .frame(width: 26, height: 26)
        .animation(reduceMotion ? nil : motionAnimation, value: animationActive)
        .onAppear { if !reduceMotion && motion != "still" { animationActive = true } }
        .onChange(of: motion) { _ in
            animationActive = false
            if !reduceMotion && motion != "still" { animationActive = true }
        }
        .onChange(of: reduceMotion) { enabled in
            animationActive = !enabled && motion != "still"
        }
        .accessibilityHidden(true)
    }
}

/** Compact weather pill used in the upper-right map area in preview and live navigation. */
struct WeatherMiniBadge: View {
    @ObservedObject private var weather = WeatherNow.shared

    var body: some View {
        if let reading = weather.reading {
            let wind = weather.detail?.wind
            HStack(spacing: 6) {
                WeatherBadgeIcon(reading: reading, wind: wind)
                Text("\(Int(reading.temperature.rounded()))°")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(Color(hex: 0xF3F6FA))
                Text(WeatherNow.condition(reading, wind: wind))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color(hex: 0xD5DFE9))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .allowsTightening(true)
                    .layoutPriority(-1)
            }
            .padding(.horizontal, 9)
            .frame(maxWidth: 184, alignment: .trailing)
            .frame(height: 38)
            .background(Capsule().fill(Color(hex: 0x111B27).opacity(0.96)))
            .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1))
            .shadow(color: .black.opacity(0.18), radius: 7, y: 2)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Pogoda: \(WeatherNow.condition(reading, wind: wind)), \(Int(reading.temperature.rounded())) stopni")
        }
    }
}

// MARK: Rain radar (Deutscher Wetterdienst)

/** The DWD's rain radar, asked for as map tiles from their open WMS server. Covers Germany and its surroundings. */
final class DWDRadarOverlay: MKTileOverlay {
    init() {
        super.init(urlTemplate: nil)
        canReplaceMapContent = false
        tileSize = CGSize(width: 256, height: 256)
        minimumZ = 3
        maximumZ = 12
    }

    override func url(forTilePath path: MKTileOverlayPath) -> URL {
        let half = 20_037_508.342789244
        let size = half * 2 / pow(2, Double(path.z))
        let minX = -half + Double(path.x) * size
        let maxY = half - Double(path.y) * size
        // The last number changes every five minutes, so a newer picture is never hidden behind an old copy.
        let stamp = Int(Date().timeIntervalSince1970 / 300)
        let s = "https://maps.dwd.de/geoserver/dwd/wms?service=WMS&version=1.3.0&request=GetMap&layers=dwd:Niederschlagsradar"
            + "&styles=&format=image/png&transparent=true&crs=EPSG:3857&width=256&height=256"
            + "&bbox=\(minX),\(maxY - size),\(minX + size),\(maxY)&t=\(stamp)"
        return URL(string: s) ?? URL(fileURLWithPath: "/")
    }
}


/** A small map for the weather sheet: the rain radar over where you are. */
/** Weather at the hour you will be there, not the weather right now. Open-Meteo, one point at a time. */
enum RouteSky {
    static func lines(along line: [LatLng], arrive: Date) async -> [String] {
        guard line.count >= 2 else { return [] }
        let cum = Geo.cumulative(line)
        let total = max(cum.last ?? 1, 1)
        let forecastSpan = max(0, arrive.timeIntervalSinceNow)
        // One representative point keeps the compact route badge quick.
        let marks: [(String, Double)] = [(L.t("Na trasie", "Unterwegs", "Along route"), 0.55)]
        var out: [String] = []
        for (name, frac) in marks {
            let p = Geo.point(along: line, meters: total * min(frac, 0.98), cumulative: cum)
            let when = Date().addingTimeInterval(forecastSpan * frac)
            if let text = await one(p, at: when) { out.append("\(name) · \(text)") }
        }
        return out
    }

    private static func one(_ p: LatLng, at when: Date) async -> String? {
        guard var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast") else { return nil }
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.3f", p.lat)),
            URLQueryItem(name: "longitude", value: String(format: "%.3f", p.lng)),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code,visibility,wind_speed_10m"),
            URLQueryItem(name: "forecast_days", value: "2"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        guard let url = comps.url else { return nil }
        let request = URLRequest(url: url, timeoutInterval: 8)
        guard let (data, resp) = try? await URLSession.shared.data(for: request),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let h = json["hourly"] as? [String: Any],
              let times = h["time"] as? [String],
              let temps = h["temperature_2m"] as? [Double],
              let codes = h["weather_code"] as? [Int] else { return nil }
        let rain = h["precipitation_probability"] as? [Int] ?? []
        let vis = h["visibility"] as? [Double] ?? []
        let wind = h["wind_speed_10m"] as? [Double] ?? []
        let stamp = Self.stamp.string(from: when)
        guard let i = times.firstIndex(where: { $0 >= stamp }) ?? times.indices.last else { return nil }
        let code = codes[i]
        let temp = temps[i]
        let wet = i < rain.count ? rain[i] : 0
        let see = i < vis.count ? vis[i] : 20_000
        let windSpeed = i < wind.count ? wind[i] : 0
        return phrase(code: code, temp: temp, rain: wet, visibility: see,
                      wind: windSpeed, hour: TripClock.time.string(from: when))
    }

    private static func phrase(code: Int, temp: Double, rain: Int, visibility: Double, wind: Double, hour: String) -> String {
        let t = "\(Int(temp.rounded()))°"
        let what: String
        if code == 45 || code == 48 || visibility < 1_000 {
            what = L.t("mgła", "Nebel", "fog")
        } else if temp <= 0, [56, 57, 66, 67, 71, 73, 75, 77, 85, 86].contains(code) {
            what = L.t("lód", "Glätte", "ice")
        } else if (51...67).contains(code) || (80...82).contains(code) || rain >= 50 {
            what = L.t("deszcz", "Regen", "rain")
        } else if (71...77).contains(code) || code == 85 || code == 86 {
            what = L.t("śnieg", "Schnee", "snow")
        } else if (95...99).contains(code) {
            what = L.t("burza", "Gewitter", "storm")
        } else if wind >= 50 {
            what = L.t("silny wiatr", "starker Wind", "strong wind")
        } else {
            what = L.t("sucho", "trocken", "dry")
        }
        return "\(hour) · \(what) · \(t) · \(rain)%"
    }

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f
    }()
}

struct RadarMiniMap: UIViewRepresentable {
    let center: CLLocationCoordinate2D
    let dark: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.tintColor = UIColor(hex: 0x8FD3FF)
        map.showsCompass = false
        map.isPitchEnabled = false
        map.preferredConfiguration = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        map.overrideUserInterfaceStyle = dark ? .dark : .light
        map.region = MKCoordinateRegion(center: center, latitudinalMeters: 220_000, longitudinalMeters: 220_000)
        map.addOverlay(DWDRadarOverlay(), level: .aboveRoads)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        map.overrideUserInterfaceStyle = dark ? .dark : .light
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tiles = overlay as? MKTileOverlay {
                let r = MKTileOverlayRenderer(tileOverlay: tiles)
                r.alpha = 0.8
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

// MARK: The sheet

struct WeatherSheet: View {
    let spot: LatLng?
    @ObservedObject var settings: AppSettings
    @ObservedObject private var weather = WeatherNow.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    private var unit: String { WeatherNow.fahrenheit ? "°F" : "°C" }
    private var windUnit: String { Fmt.metric ? "km/h" : "mph" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Pogoda").font(.system(size: 26, weight: .heavy))
                    Spacer()
                    CircleIconButton(icon: "xmark") { dismiss() }
                }
                if let r = weather.reading, let d = weather.detail {
                    header(r, d)
                    stats(d)
                    if !d.hours.isEmpty { hourly(d) }
                    radar
                } else {
                    HStack { ProgressView(); Text("Wczytuję pogodę…").foregroundColor(.secondary) }
                        .padding(.vertical, 30)
                }
                Text("Pogoda: Open-Meteo.com. Radar: Deutscher Wetterdienst (DWD).")
                    .font(.caption2).foregroundColor(.secondary)
            }
            .padding(20)
        }
        .background(Vela.sheet(scheme).ignoresSafeArea())
        .task {
            if let s = spot { await WeatherNow.shared.refresh(lat: s.lat, lng: s.lng) }
        }
    }

    private func header(_ r: WeatherNow.Reading, _ d: WeatherNow.Detail) -> some View {
        HStack(spacing: 16) {
            Image(systemName: WeatherNow.symbol(r))
                .symbolRenderingMode(.multicolor)
                .font(.system(size: 54))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Int(r.temperature.rounded()))\(unit)").font(.system(size: 44, weight: .heavy)).monospacedDigit()
                Text(WeatherNow.words(r.code)).font(.system(size: 18, weight: .semibold))
                Text("Maks. \(Int(d.high.rounded()))° · min. \(Int(d.low.rounded()))°").font(.subheadline).foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private func stats(_ d: WeatherNow.Detail) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            stat("thermometer.medium", "Odczuwalna", "\(Int(d.feelsLike.rounded()))°")
            stat("wind", "Wiatr", "\(Int(d.wind.rounded())) \(windUnit)" + (d.gust > d.wind + 8 ? " (porywy \(Int(d.gust.rounded())))" : ""))
            stat("humidity.fill", "Wilgotność", "\(d.humidity)%")
            stat("drop.fill", "Deszcz teraz", d.rainNow > 0 ? String(format: "%.1f mm", d.rainNow) : "Brak")
            if !d.sunrise.isEmpty { stat("sunrise.fill", "Wschód słońca", d.sunrise) }
            if !d.sunset.isEmpty { stat("sunset.fill", "Zachód słońca", d.sunset) }
        }
    }

    private func stat(_ icon: String, _ title: String, _ value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundColor(Vela.accentText(scheme)).frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.caption).foregroundColor(.secondary)
                Text(value).font(.system(size: 15, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Vela.chip(scheme)))
    }

    private func hourly(_ d: WeatherNow.Detail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Najbliższe godziny").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(d.hours) { h in
                        VStack(spacing: 6) {
                            Text(h.label).font(.caption).foregroundColor(.secondary)
                            Image(systemName: WeatherNow.symbol(code: h.code, isDay: h.isDay))
                                .symbolRenderingMode(.multicolor).font(.system(size: 20))
                            Text("\(Int(h.temperature.rounded()))°").font(.system(size: 15, weight: .bold)).monospacedDigit()
                            Text(h.rain > 0 ? "\(h.rain)%" : " ").font(.caption2).foregroundColor(Color(hex: 0x2F7BFF))
                        }
                        .frame(width: 58)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Vela.chip(scheme)))
                    }
                }
            }
        }
    }

    private var radar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Radar opadów").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
            if let s = spot {
                RadarMiniMap(center: CLLocationCoordinate2D(latitude: s.lat, longitude: s.lng), dark: scheme == .dark)
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            Toggle(isOn: $settings.radarOn) {
                Text("Pokaż radar na mapie").font(.system(size: 16, weight: .semibold))
            }
            .tint(Vela.accentText(scheme))
            Text("Niebieski to słaby deszcz, żółty, czerwony i fiolet to ulewa. Radar obejmuje Niemcy i okolice.")
                .font(.caption).foregroundColor(.secondary)
        }
    }
}
