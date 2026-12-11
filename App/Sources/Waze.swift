import Foundation

/**
 * A live report from Waze drivers: police, a crash, something on the road, a closure. From the
 * keyless feed behind waze.com/live-map, the one apps like Highway Radar read.
 */
public struct WazeAlert: Hashable, Sendable, Identifiable {
    /** What Kite groups the reports into; each kind has its own switch in Settings. */
    public enum Kind: String, CaseIterable, Sendable {
        case police, accident, hazard, weather, roadworks, closure, jam
    }

    public var id: String
    public var kind: Kind
    /// Original provider category retained for normalization and unknown-type fallback.
    public var sourceType: String?
    /** Waze's own detail, like "POLICE_HIDING" or "HAZARD_ON_ROAD_POT_HOLE". */
    public var subtype: String
    public var location: LatLng
    public var street: String?
    public var reportedAt: Date
    /** How many drivers confirmed it ("thumbs up"). */
    public var thumbsUp: Int
    /** Waze's 0-10 trust in the report. */
    public var reliability: Int
    /** Which way the reporting driver was heading, in degrees, when Waze has it. */
    public var heading: Double?
    /** Optional comment supplied with the report, when Waze includes one. */
    public var reportDescription: String?

    public init(id: String, kind: Kind, subtype: String = "", location: LatLng, street: String? = nil,
                reportedAt: Date = Date(), thumbsUp: Int = 0, reliability: Int = 5, heading: Double? = nil,
                reportDescription: String? = nil, sourceType: String? = nil) {
        self.id = id
        self.kind = kind
        self.sourceType = sourceType
        self.subtype = subtype
        self.location = location
        self.street = street
        self.reportedAt = reportedAt
        self.thumbsUp = thumbsUp
        self.reliability = reliability
        self.heading = heading
        self.reportDescription = reportDescription
    }

    /// Fixed enforcement camera type when Waze includes a mapped camera subtype.
    public var cameraKind: RoadCamera.Kind? { CameraTypeCatalog.kind(wazeSubtype: subtype) }

    /** Compass direction, when Waze supplies the reporting driver's heading. */
    public var directionText: String? {
        guard let heading, heading.isFinite else { return nil }
        let points = ["Północ", "Północny wschód", "Wschód", "Południowy wschód",
                      "Południe", "Południowy zachód", "Zachód", "Północny zachód"]
        let normalized = (heading.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let index = Int(((normalized + 22.5).truncatingRemainder(dividingBy: 360)) / 45)
        return points[index]
    }

    /** A short name for the warning card and the voice: "Police", "Pothole", "Car stopped on the road". */
    public var title: String {
        switch subtype {
        case "POLICE_HIDING": return "Hidden police"
        case "POLICE_WITH_MOBILE_CAMERA", "POLICE_MOBILE_CAMERA": return "Mobile speed camera"
        case "RED_LIGHT_CAMERA", "TRAFFIC_LIGHT_CAMERA": return "Red-light camera"
        case "ACCIDENT_MAJOR": return "Major crash"
        case "ACCIDENT_MINOR": return "Minor crash"
        case "HAZARD_ON_ROAD_POT_HOLE": return "Pothole"
        case "HAZARD_ON_ROAD_CAR_STOPPED": return "Car stopped on the road"
        case "HAZARD_ON_SHOULDER_CAR_STOPPED": return "Car stopped on the side"
        case "HAZARD_ON_ROAD_ROAD_KILL", "HAZARD_ON_SHOULDER_ANIMALS": return "Animal on the road"
        case "HAZARD_ON_ROAD_OBJECT": return "Object on the road"
        case "HAZARD_ON_ROAD_TRAFFIC_LIGHT_FAULT": return "Broken traffic light"
        case "HAZARD_ON_ROAD_LANE_CLOSED": return "Lane closed"
        case "HAZARD_ON_ROAD_OIL": return "Oil on the road"
        case "HAZARD_ON_ROAD_ICE", "HAZARD_WEATHER_FREEZING_RAIN": return "Ice on the road"
        case "HAZARD_WEATHER_FOG": return "Fog"
        case "HAZARD_WEATHER_HAIL": return "Hail"
        case "HAZARD_WEATHER_FLOOD", "HAZARD_WEATHER_HEAVY_RAIN": return "Flooding"
        case "HAZARD_WEATHER_HEAVY_SNOW": return "Heavy snow"
        case "HAZARD_ON_SHOULDER_MISSING_SIGN": return "Missing sign"
        case "JAM_STAND_STILL_TRAFFIC": return "Standstill traffic"
        case "JAM_HEAVY_TRAFFIC": return "Heavy traffic"
        default: break
        }
        switch kind {
        case .police: return "Police"
        case .accident: return "Crash"
        case .hazard: return "Hazard"
        case .weather: return "Bad weather"
        case .roadworks: return "Roadworks"
        case .closure: return "Road closed"
        case .jam: return "Traffic jam"
        }
    }

    /** A short Polish name for the window while driving. */
    public var plTitle: String {
        switch subtype {
        case "POLICE_HIDING": return "Ukryty patrol"
        case "POLICE_WITH_MOBILE_CAMERA", "POLICE_MOBILE_CAMERA": return "Kontrola prędkości z radiowozu"
        case "POLICE_VISIBLE": return "Widoczny patrol"
        case "SPEED_CAMERA", "CAMERA", "POLICE_CAMERA", "FIXED_SPEED_CAMERA": return "Fotoradar stacjonarny"
        case "RED_LIGHT_CAMERA", "TRAFFIC_LIGHT_CAMERA": return "Fotoradar na czerwonym świetle"
        case "SPEED_RED_LIGHT_CAMERA", "RED_LIGHT_AND_SPEED": return "Fotoradar prędkości i czerwonego światła"
        case "AVERAGE_SPEED_CAMERA", "SECTION_CONTROL", "AVERAGE_SPEED_CONTROL": return "Odcinkowy pomiar prędkości"
        case "DUMMY_CAMERA": return "Kamera pozorna"
        case "MOBILE_PHONE_CAMERA": return "Kamera wykrywająca telefon"
        case "BUS_LANE_CAMERA": return "Kamera pasa autobusowego"
        case "SEAT_BELT_CAMERA": return "Kamera kontroli pasów"
        case "PLATE_READER": return "Czytnik tablic rejestracyjnych"
        case "ROAD_MONITORING": return "Monitoring drogowy"
        case "ACCIDENT_MAJOR": return "Poważny wypadek"
        case "ACCIDENT_MINOR": return "Kolizja"
        case "HAZARD_ON_ROAD": return "Zagrożenie na drodze"
        case "HAZARD_ON_ROAD_POT_HOLE": return "Dziura w jezdni"
        case "HAZARD_ON_ROAD_CAR_STOPPED": return "Uszkodzony pojazd na drodze"
        case "HAZARD_ON_SHOULDER_CAR_STOPPED": return "Uszkodzony pojazd na poboczu"
        case "HAZARD_ON_ROAD_ROAD_KILL", "HAZARD_ON_SHOULDER_ANIMALS": return "Zwierzę na drodze"
        case "HAZARD_ON_ROAD_OBJECT": return "Przeszkoda na drodze"
        case "HAZARD_ON_ROAD_TRAFFIC_LIGHT_FAULT": return "Awaria sygnalizacji świetlnej"
        case "HAZARD_ON_ROAD_LANE_CLOSED": return "Zablokowany pas"
        case "HAZARD_ON_ROAD_OIL": return "Plama na jezdni"
        case "HAZARD_ON_ROAD_ICE", "HAZARD_WEATHER_FREEZING_RAIN": return "Śliska nawierzchnia"
        case "HAZARD_WEATHER_FOG": return "Mgła"
        case "HAZARD_WEATHER_HAIL": return "Grad"
        case "HAZARD_WEATHER_FLOOD", "HAZARD_WEATHER_HEAVY_RAIN": return "Zalana droga"
        case "HAZARD_WEATHER_HEAVY_SNOW": return "Intensywne opady śniegu"
        case "HAZARD_ON_SHOULDER_MISSING_SIGN": return "Brak znaku drogowego"
        case "ROAD_CLOSED_HAZARD": return "Droga zamknięta z powodu zagrożenia"
        case "ROAD_CLOSED_CONSTRUCTION": return "Zamknięcie z powodu robót drogowych"
        case "ROAD_CLOSED_EVENT": return "Droga zamknięta z powodu wydarzenia"
        case "JAM_LIGHT_TRAFFIC": return "Niewielkie spowolnienie"
        case "JAM_MODERATE_TRAFFIC": return "Spowolnienie"
        case "JAM_HEAVY_TRAFFIC": return "Duży korek"
        case "JAM_STAND_STILL_TRAFFIC": return "Zator drogowy"
        case "HAZARD_ON_ROAD_CONSTRUCTION": return "Roboty drogowe"
        case "HAZARD_ON_ROAD_EMERGENCY_VEHICLE": return "Pojazd służb"
        default: break
        }
        switch kind {
        case .police: return "Policja"
        case .accident: return "Wypadek"
        case .hazard: return "Zagrożenie"
        case .weather: return "Trudna pogoda"
        case .roadworks: return "Roboty drogowe"
        case .closure: return "Droga zamknięta"
        case .jam: return "Korek"
        }
    }

    /** „Policja przed tobą.” i podobne, dla lektora. */
    public var spoken: String {
        switch subtype {
        case "SPEED_CAMERA", "CAMERA", "POLICE_CAMERA", "FIXED_SPEED_CAMERA":
            return "Fotoradar stacjonarny przed tobą."
        case "RED_LIGHT_CAMERA", "TRAFFIC_LIGHT_CAMERA":
            return "Fotoradar na czerwonym świetle przed tobą."
        case "SPEED_RED_LIGHT_CAMERA", "RED_LIGHT_AND_SPEED":
            return "Fotoradar prędkości i czerwonego światła przed tobą."
        case "AVERAGE_SPEED_CAMERA", "SECTION_CONTROL", "AVERAGE_SPEED_CONTROL":
            return "Odcinkowy pomiar prędkości przed tobą."
        case "DUMMY_CAMERA":
            return "Kamera pozorna przed tobą."
        case "MOBILE_PHONE_CAMERA":
            return "Kamera wykrywająca telefon przed tobą."
        case "BUS_LANE_CAMERA":
            return "Kamera pasa autobusowego przed tobą."
        case "SEAT_BELT_CAMERA":
            return "Kamera kontroli pasów przed tobą."
        case "PLATE_READER":
            return "Czytnik tablic rejestracyjnych przed tobą."
        case "ROAD_MONITORING":
            return "Monitoring drogowy przed tobą."
        case "HAZARD_ON_SHOULDER_CAR_STOPPED": return "Auto na poboczu przed tobą."
        case "HAZARD_ON_ROAD_CAR_STOPPED": return "Auto na jezdni przed tobą."
        case "ACCIDENT_MAJOR": return "Poważny wypadek przed tobą."
        case "ACCIDENT_MINOR": return "Wypadek przed tobą."
        case "HAZARD_ON_ROAD_LANE_CLOSED": return "Zamknięty pas przed tobą."
        case "JAM_STAND_STILL_TRAFFIC", "JAM_HEAVY_TRAFFIC": return "Korek przed tobą."
        default: break
        }
        switch kind {
        case .closure: return "Zamknięta droga przed tobą."
        case .jam: return "Korek przed tobą."
        case .police: return "Policja przed tobą."
        case .accident: return "Wypadek przed tobą."
        case .hazard: return "Zagrożenie na drodze przed tobą."
        case .weather: return "Trudna pogoda przed tobą."
        case .roadworks: return "Roboty drogowe przed tobą."
        }
    }
}

public enum Waze {
    /**
     * The kinds Kite can get. Since October 2026 Waze's live map shares only road closures; the
     * rest (police, crashes, hazards...) come from Waze's app servers while navigating (see
     * [WazeLive]). Settings shows a switch for each.
     */
    public static let shares = Set(WazeAlert.Kind.allCases)
    /** Waze keeps the Americas, Israel and the rest of the world on separate servers. */
    public static func env(for p: LatLng) -> String {
        if p.lat > 29, p.lat < 33.6, p.lng > 34, p.lng < 36 { return "il" }
        return p.lng < -25 ? "na" : "row"
    }

    /** Keeps the live map page's cookies between requests, the way a browser would. */
    public static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        // The live map's own page asks this way; Waze turns away requests that don't look like it.
        c.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1",
            "Referer": "https://www.waze.com/live-map/",
            "Accept": "application/json, text/plain, */*",
        ]
        return URLSession(configuration: c)
    }()

    public static func url(south: Double, west: Double, north: Double, east: Double) -> URL {
        let env = env(for: LatLng((south + north) / 2, (west + east) / 2))
        let q = String(format: "top=%.5f&bottom=%.5f&left=%.5f&right=%.5f", north, south, west, east)
        return URL(string: "https://www.waze.com/live-map/api/georss?\(q)&env=\(env)&types=alerts")!
    }

    public static let pageURL = URL(string: "https://www.waze.com/live-map/")!

    /** How the last ask went, for the status line in Settings: when, the HTTP code (0 = no network), how many reports. */
    public struct Status: Sendable {
        public var at: Date
        public var code: Int
        public var count: Int
        /** Answered through the hidden web view rather than directly. */
        public var viaPage = false
        /** What the answer held, by Waze's own type: ["POLICE": 3, "ROAD_CLOSED": 140]. */
        public var types: [String: Int] = [:]

        public init(at: Date, code: Int, count: Int, viaPage: Bool = false, types: [String: Int] = [:]) {
            self.at = at
            self.code = code
            self.count = count
            self.viaPage = viaPage
            self.types = types
        }

        /** "3 police · 140 road closures", most first, for the status line. */
        public var summary: String {
            guard !types.isEmpty else { return "nothing" }
            return types.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
                .map { "\($0.value) \(Waze.typeName($0.key, $0.value))" }.joined(separator: " · ")
        }
    }

    /** Waze's type in plain words: "police", "crashes", "road closures". */
    public static func typeName(_ type: String, _ n: Int) -> String {
        switch type {
        case "POLICE", "POLICEMAN": return "police"
        case "ACCIDENT": return n == 1 ? "crash" : "crashes"
        case "HAZARD", "WEATHERHAZARD": return n == 1 ? "hazard" : "hazards"
        case "ROAD_CLOSED": return n == 1 ? "road closure" : "road closures"
        case "JAM": return n == 1 ? "jam" : "jams"
        case "CONSTRUCTION": return "roadworks"
        default: return type.lowercased()
        }
    }

    /** How many reports of each Waze type an answer holds, including types Kite doesn't show. */
    public static func types(_ data: Data) -> [String: Int] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        var out: [String: Int] = [:]
        for a in root["alerts"] as? [[String: Any]] ?? [] { out[a["type"] as? String ?? "?", default: 0] += 1 }
        return out
    }
    /** Asks for [url] the way the live map page itself would, when Waze turns plain requests away. */
    nonisolated(unsafe) public static var fallback: (@Sendable (URL) async -> Data?)?
    nonisolated(unsafe) public private(set) static var lastStatus: Status?
    nonisolated(unsafe) private static var openedPage = false

    /**
     * Reports in a box. Nil when Waze didn't answer, so the caller can keep what it had. When the
     * feed turns us away, open the live map page first, as a browser would have, and ask once more;
     * then let [fallback] (a hidden web view in the app) ask from inside the page itself.
     */
    public static func alerts(south: Double, west: Double, north: Double, east: Double) async -> [WazeAlert]? {
        let u = url(south: south, west: west, north: north, east: east)
        // Once the page route has worked, go straight to it: the plain one will only be refused.
        if lastStatus?.viaPage == true, let fallback, let data = await fallback(u), let list = parse(data) {
            lastStatus = Status(at: Date(), code: 200, count: list.count, viaPage: true, types: types(data))
            return list
        }
        var status = 0
        for attempt in 0..<2 {
            if attempt == 1 {
                // Only once per launch: if Waze still says no, a page load each time won't change it.
                guard !openedPage else { break }
                openedPage = true
                _ = try? await session.data(from: pageURL)
            }
            guard let (data, resp) = try? await session.data(for: URLRequest(url: u)) else { status = 0; break }
            status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if status == 200 {
                let list = parse(data)
                lastStatus = Status(at: Date(), code: list == nil ? -1 : 200, count: list?.count ?? 0, types: types(data))
                return list
            }
            if status != 403 && status != 401 { break }
        }
        if status == 403 || status == 401, let fallback, let data = await fallback(u), let list = parse(data) {
            lastStatus = Status(at: Date(), code: 200, count: list.count, viaPage: true, types: types(data))
            return list
        }
        lastStatus = Status(at: Date(), code: status, count: 0)
        return nil
    }

    /**
     * Reports along a route: the line cut into pieces of about 15 km, one box each, since Waze
     * sends only so many reports per box. Nil when every box failed.
     */
    public static func alongRoute(_ line: [LatLng]) async -> [WazeAlert]? {
        guard line.count >= 2 else { return [] }
        var found: [String: WazeAlert] = [:]
        var answered = false
        for piece in Overpass.pieces(line, meters: 15_000) {
            // A route card can disappear or be retried while a long route is still being checked.
            // Stop between boxes instead of continuing stale requests in the background.
            if Task.isCancelled { return answered ? Array(found.values) : nil }
            let pad = 0.004
            let s = piece.map(\.lat).min()! - pad, n = piece.map(\.lat).max()! + pad
            let w = piece.map(\.lng).min()! - pad, e = piece.map(\.lng).max()! + pad
            guard let list = await alerts(south: s, west: w, north: n, east: e) else { continue }
            answered = true
            for a in list { found[a.id] = a }
        }
        return answered ? Array(found.values) : nil
    }

    public static func kind(type: String, subtype: String) -> WazeAlert.Kind? {
        switch type {
        case "POLICE", "POLICEMAN", "CAMERA", "SPEED_CAMERA", "RED_LIGHT_CAMERA", "AVERAGE_SPEED_CAMERA": return .police
        case "ACCIDENT": return .accident
        case "ROAD_CLOSED": return .closure
        case "JAM": return .jam
        case "CONSTRUCTION": return .roadworks
        case "WEATHERHAZARD", "HAZARD":
            if subtype == "HAZARD_ON_ROAD_CONSTRUCTION" { return .roadworks }
            if subtype.hasPrefix("HAZARD_WEATHER") || subtype == "HAZARD_ON_ROAD_ICE" { return .weather }
            return .hazard
        case "ANIMAL", "ANIMAL_ON_ROAD", "CYCLIST", "ROAD_FEATURE", "ROAD_PROPERTY",
             "ACCIDENT_BLACKSPOT", "UNFALLSCHWERPUNKT", "WAZER_NEEDS_HELP", "MAP_CHAT": return .hazard
        default: return .hazard
        }
    }

    public static func parse(_ data: Data) -> [WazeAlert]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let items = root["alerts"] as? [[String: Any]] ?? []
        return items.compactMap { a in
            guard let loc = a["location"] as? [String: Any],
                  let x = (loc["x"] as? NSNumber)?.doubleValue, let y = (loc["y"] as? NSNumber)?.doubleValue,
                  let type = a["type"] as? String else { return nil }
            let sub = a["subtype"] as? String ?? ""
            let kind = kind(type: type, subtype: sub) ?? .hazard
            let id = a["uuid"] as? String ?? a["id"] as? String ?? "\(type)\(x),\(y)"
            let ms = (a["pubMillis"] as? NSNumber)?.doubleValue
            let street = (a["street"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            let description = (a["description"] as? String ?? a["reportDescription"] as? String ?? a["comments"] as? String)
                .flatMap { value in value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : value }
            return WazeAlert(id: id, kind: kind, subtype: sub, location: LatLng(y, x), street: street,
                             reportedAt: ms.map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date(),
                             thumbsUp: (a["nThumbsUp"] as? NSNumber)?.intValue ?? 0,
                             reliability: (a["reliability"] as? NSNumber)?.intValue ?? 5,
                             heading: (a["magvar"] as? NSNumber)?.doubleValue,
                             reportDescription: description, sourceType: type)
        }
    }

    /**
     * Where each report sits along [line]: close to the road, and for one with a heading, made by
     * someone driving the same way (police on the other carriageway isn't ahead of you).
     */
    public static func project(_ alerts: [WazeAlert], on line: [LatLng], maxOffset: Double = 40) -> [(alert: WazeAlert, along: Double)] {
        guard line.count >= 2 else { return [] }
        let cumulative = Geo.cumulative(line)
        var out: [(alert: WazeAlert, along: Double)] = []

        // Keep reports close to the selected route unless their own heading clearly
        // points against the local A-to-B direction. Missing or ambiguous headings
        // are not evidence of an opposing carriageway.
        for alert in alerts {
            let projected = Geo.project(alert.location, on: line, cumulative: cumulative)
            guard projected.offset <= maxOffset else { continue }
            if alert.kind != .closure,
               RouteDirection.matches(heading: alert.heading, at: alert.location, on: line, maxOffset: maxOffset) == false {
                continue
            }
            out.append((alert, projected.along))
        }
        return out.sorted { $0.along < $1.along }
    }
}


/** Compares a report's travel heading with the local A-to-B bearing at its nearest route point. */
public enum RouteDirection {
    /** nil means the source did not provide enough directional data to make a safe claim. */
    public static func matches(heading: Double?, at point: LatLng, on line: [LatLng], maxOffset: Double = 40) -> Bool? {
        guard let heading, heading.isFinite, line.count >= 2 else { return nil }
        let cumulative = Geo.cumulative(line)
        let projected = Geo.project(point, on: line, cumulative: cumulative)
        guard projected.offset <= maxOffset else { return nil }
        let before = Geo.point(along: line, meters: max(0, projected.along - 25), cumulative: cumulative)
        let after = Geo.point(along: line, meters: min(cumulative.last ?? projected.along, projected.along + 25), cumulative: cumulative)
        let routeHeading = Geo.bearing(before, after)
        let difference = abs((heading - routeHeading + 540).truncatingRemainder(dividingBy: 360) - 180)
        if difference <= 60 { return true }
        if difference >= 120 { return false }
        return nil
    }
}
