import CoreLocation
import Foundation

/// Keyless Google Maps web search, matching the request flow used by Kite Maps.
/// This uses undocumented Google web endpoints, not the supported Google Maps Platform API.
enum GoogleMapsPlaceSearchService {
    private static let searchEndpoint = "https://www.google.com/search?tbm=map&authuser=0&hl=pl&gl=de"
    private static let sessionWarmURL = "https://www.google.com/maps?hl=pl&gl=de"
    private static let userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36"
    private static let acceptLanguage = "pl-PL,pl;q=0.9,de;q=0.8,en;q=0.7"

    private static let searchTemplate = """
    !1s{QUERY}!4m8!1m3!1d25229.167291701906!2d{LNG}!3d{LAT}!3m2!1i1024!2i768!4f13.1!7i20!10b1!    12m52!1m5!18b1!30b1!31m1!1b1!34e1!2m4!5m1!6e2!20e3!39b1!6m25!32i1!49b1!63m0!66b1!85b1!114b    1!149b1!206b1!209b1!212b1!216b1!222b1!223b1!232b1!234b1!235b1!244b1!246b1!250b1!253b1!260b    1!266b1!273b1!281b1!291m0!10b1!12b1!13b1!14b1!16b1!17m1!3e1!20m3!5e2!6b1!14b1!46m1!1b0!96b    1!99b1!19m4!2m3!1i360!2i120!4i8!20m57!2m2!1i203!2i100!3m2!2i4!5b1!6m6!1m2!1i86!2i86!1m2!1i    408!2i240!7m33!1m3!1e1!2b0!3e3!1m3!1e2!2b1!3e2!1m3!1e2!2b0!3e3!1m3!1e8!2b0!3e3!1m3!1e10!2b    0!3e3!1m3!1e10!2b1!3e2!1m3!1e10!2b0!3e4!1m3!1e9!2b1!3e2!2b1!9b0!15m8!1m7!1m2!1m1!1e2!2m2!1    i195!2i195!3i20!15i9937!24m107!1m25!13m9!2b1!3b1!4b1!6i1!8b1!9b1!14b1!20b1!25b1!18m14!3b1!    4b1!5b1!6b1!13b1!14b1!17b1!21b1!22b1!32b1!33m1!1b1!34b1!36e2!10m1!8e3!11m1!3e1!17b1!20m2!1    e3!1e6!24b1!25b1!26b1!27b1!29b1!30m1!2b1!36b1!37b1!39m3!2m2!2i1!3i1!43b1!52b1!54m1!1b1!55b    1!56m1!1b1!61m2!1m1!1e1!65m5!3m4!1m3!1m2!1i224!2i298!72m22!1m8!2b1!5b1!7b1!12m4!1b1!2b1!4m    1!1e1!4b1!8m10!1m6!4m1!1e1!4m1!1e3!4m1!1e4!3sother_user_google_review_posts__and__hotel_an    d_vr_partner_review_posts!6m1!1e1!9b1!89b1!90m2!1m1!1e2!98m3!1b1!2b1!3b1!103b1!113b1!114m3    !1b1!2m1!1b1!117b1!122m1!1b1!126b1!127b1!128m1!1b0!26m4!2m3!1i80!2i92!4i8!30m28!1m6!1m2!1i    0!2i0!2m2!1i530!2i768!1m6!1m2!1i974!2i0!2m2!1i1024!2i768!1m6!1m2!1i0!2i0!2m2!1i1024!2i20!1    m6!1m2!1i0!2i748!2m2!1i1024!2i768!34m19!2b1!3b1!4b1!6b1!8m6!1b1!3b1!4b1!5b1!6b1!7b1!9b1!12    b1!14b1!20b1!23b1!25b1!26b1!31b1!37m1!1e81!42b1!49m10!3b1!6m2!1b1!2b1!7m2!1e3!2b1!8b1!9b1!    10e2!50m3!2e2!3m1!3b1!61b1!67m5!7b1!10b1!14b1!15m1!1b0!69i782!77b1
    """

    private static let cookies: HTTPCookieStorage = {
        let storage = HTTPCookieStorage()
        for (name, value) in [("SOCS", "CAESHAgBEhIaAB"), ("CONSENT", "YES+")] {
            if let cookie = HTTPCookie(properties: [
                .domain: ".google.com",
                .path: "/",
                .name: name,
                .value: value,
                .secure: "TRUE",
                .expires: Date().addingTimeInterval(365 * 86_400)
            ]) {
                storage.setCookie(cookie)
            }
        }
        return storage
    }()

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = cookies
        configuration.httpCookieAcceptPolicy = .always
        configuration.timeoutIntervalForRequest = 15
        configuration.httpShouldSetCookies = true
        return URLSession(configuration: configuration)
    }()

    private static var warmed = false
    private static let warmLock = NSLock()

    static func openingHours(for result: PlaceSearchResult, center: CLLocationCoordinate2D) async -> PlaceSearchResult {
        let googleID = result.id.replacingOccurrences(of: "google:", with: "")
        let pb = "!1m6!1s\(googleID)!3m1!1d1000!4m2!3d\(center.latitude)!4d\(center.longitude)!3m1!1e3!15m111!1m29!4e2!13m9!2b1!3b1!4b1!6i1!8b1!9b1!14b1!20b1!25b1!18m17!3b1!4b1!5b1!6b1!9b1!13b1!14b1!17b1!20b1!21b1!22b1!30b1!32b1!33m1!1b1!34b1!36e2!10m1!8e3!11m1!3e1!17b1!20m2!1e3!1e6!24b1!25b1!26b1!27b1!29b1!30m1!2b1!36b1!37b1!39m3!2m2!2i1!3i1!43b1!52b1!54m1!1b1!55b1!56m1!1b1!61m2!1m1!1e1!65m5!3m4!1m3!1m2!1i224!2i298!72m22!1m8!2b1!5b1!7b1!12m4!1b1!2b1!4m1!1e1!4b1!8m10!1m6!4m1!1e1!4m1!1e3!4m1!1e4!3sother_user_google_review_posts__and__hotel_and_vr_partner_review_posts!6m1!1e1!9b1!89b1!90m2!1m1!1e2!98m3!1b1!2b1!3b1!103b1!113b1!114m3!1b1!2m1!1b1!117b1!122m1!1b1!126b1!127b1!128m1!1b0";
        var components = URLComponents(string: "https://www.google.com/maps/preview/place")!
        components.queryItems = [
            URLQueryItem(name: "authuser", value: "0"),
            URLQueryItem(name: "hl", value: "pl"),
            URLQueryItem(name: "gl", value: "de"),
            URLQueryItem(name: "pb", value: pb),
            URLQueryItem(name: "q", value: result.title)
        ]
        guard let url = components.url else { return result }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(acceptLanguage, forHTTPHeaderField: "Accept-Language")
        request.setValue("https://www.google.com/maps", forHTTPHeaderField: "Referer")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = parseGoogleJSON(String(decoding: data, as: UTF8.self)) else { return result }
            let info = node(root, [1]) ?? node(root, [6])
            let hoursBlock = node(info, [203])
            let dayEntries = node(hoursBlock, [0]) as? [Any] ?? []
            let hours = dayEntries.compactMap { entry -> String? in
                guard let day = string(node(entry, [0])),
                      let value = string(node(entry, [3, 0, 0])),
                      !day.isEmpty, !value.isEmpty else { return nil }
                return "\(day): \(value)"
            }
            let rawOpen = node(hoursBlock, [3]) ?? node(hoursBlock, [1, 3])
            let openNow = (rawOpen as? NSNumber).map { $0.boolValue }
            return PlaceSearchResult(
                id: result.id, title: result.title, subtitle: result.subtitle,
                category: result.category, categorySymbol: result.categorySymbol,
                latitude: result.latitude, longitude: result.longitude,
                openingHours: hours.isEmpty ? nil : hours, isOpenNow: openNow
            )
        } catch {
            return result
        }
    }

    static func search(query: String, center: CLLocationCoordinate2D, pages: Int = 3) async throws -> [PlaceSearchResult] {
        try await warmSession()
        let first = try await fetchPage(query: query, center: center, offset: 0)
        guard pages > 1, first.count >= 18 else { return first }
        var extraPages: [[PlaceSearchResult]] = []
        for page in 1..<pages {
            let results = (try? await fetchPage(query: query, center: center, offset: page * 20)) ?? []
            extraPages.append(results)
        }
        var seen = Set(first.map(\.id))
        return first + extraPages.flatMap { $0 }.filter { seen.insert($0.id).inserted }
    }

    private static func warmSession() async throws {
        warmLock.lock()
        let alreadyWarmed = warmed
        warmLock.unlock()
        guard !alreadyWarmed else { return }
        var request = URLRequest(url: URL(string: sessionWarmURL)!)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(acceptLanguage, forHTTPHeaderField: "Accept-Language")
        _ = try? await session.data(for: request)
        warmLock.lock()
        warmed = true
        warmLock.unlock()
    }

    private static func fetchPage(query: String, center: CLLocationCoordinate2D, offset: Int) async throws -> [PlaceSearchResult] {
        let compactTemplate = searchTemplate
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        var pb = compactTemplate
            .replacingOccurrences(of: "{QUERY}", with: query.replacingOccurrences(of: "!", with: " ").trimmingCharacters(in: .whitespacesAndNewlines))
            .replacingOccurrences(of: "{LNG}", with: String(center.longitude))
            .replacingOccurrences(of: "{LAT}", with: String(center.latitude))
        if offset > 0, let range = pb.range(of: "!7i20") {
            pb.replaceSubrange(range, with: "!7i20!8i\(offset)")
        }
        var components = URLComponents(string: searchEndpoint)!
        components.queryItems = (components.queryItems ?? []) + [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "pb", value: pb)
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue(acceptLanguage, forHTTPHeaderField: "Accept-Language")
        request.setValue("https://www.google.com/", forHTTPHeaderField: "Referer")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw GoogleSearchError.http(code)
        }
        let body = String(decoding: data, as: UTF8.self)
        guard let root = parseGoogleJSON(body) else { throw GoogleSearchError.unexpectedResponse }
        return parseResults(root, center: center)
    }

    private static func parseGoogleJSON(_ body: String) -> Any? {
        var text = body
        for prefix in [")]}'\n", ")]}',\n", ")]}'", ")]}", "while(1);", "for(;;);"] where text.hasPrefix(prefix) {
            text = String(text.dropFirst(prefix.count))
            break
        }
        guard let data = text.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    private static func node(_ value: Any?, _ path: [Int]) -> Any? {
        var current = value
        for index in path {
            guard let array = current as? [Any], array.indices.contains(index) else { return nil }
            current = array[index]
        }
        return current
    }

    private static func string(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return nil
    }

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value) }
        return nil
    }

    private static func parseResults(_ root: Any, center: CLLocationCoordinate2D) -> [PlaceSearchResult] {
        let resultEntries = node(root, [64]) as? [Any]
        var entries = resultEntries?.isEmpty == false ? resultEntries! : []
        if entries.isEmpty, let single = node(root, [0, 1, 0, 14]) {
            entries = [[NSNull(), single]]
        }
        if entries.isEmpty, let atThisPlace = node(root, [0, 1, 0, 14, 68]) as? [Any] {
            entries = atThisPlace.compactMap { item in
                guard let placeNode = node(item, [0]) else { return nil }
                return [NSNull(), placeNode]
            }
        }

        var seen = Set<String>()
        return entries.compactMap { entry -> PlaceSearchResult? in
            let name = string(node(entry, [1, 11]))?.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let name, !name.isEmpty,
                  let latitude = number(node(entry, [1, 9, 2])),
                  let longitude = number(node(entry, [1, 9, 3])) else { return nil }
            let featureID = string(node(entry, [1, 10]))
            let id = featureID ?? "\(name)|\(Int(latitude * 10_000))|\(Int(longitude * 10_000))"
            guard seen.insert(id).inserted else { return nil }
            let category = string(node(entry, [1, 13, 0])) ?? "Miejsce"
            let rawAddress = string(node(entry, [1, 39]))
            let addressParts = (node(entry, [1, 2]) as? [Any])?.compactMap { string($0) } ?? []
            let address = rawAddress ?? addressParts.filter { $0.localizedCaseInsensitiveCompare(name) != .orderedSame }.joined(separator: ", ")
            let cleanAddress = address.hasPrefix(name + ", ") ? String(address.dropFirst(name.count + 2)) : address
            let symbol = categorySymbol(category)
            return PlaceSearchResult(
                id: "google:\(id)",
                title: name,
                subtitle: cleanAddress,
                category: category,
                categorySymbol: symbol,
                latitude: latitude,
                longitude: longitude
            )
        }
    }

    private static func categorySymbol(_ category: String) -> String {
        let value = category.lowercased()
        if value.contains("restaurant") || value.contains("restaurant") || value.contains("fast food") { return "fork.knife" }
        if value.contains("cafe") || value.contains("coffee") || value.contains("bar") || value.contains("pub") { return "cup.and.saucer" }
        if value.contains("gas station") || value.contains("fuel") || value.contains("tankstelle") { return "fuelpump" }
        if value.contains("pharmacy") || value.contains("apotheke") { return "cross.case" }
        if value.contains("parking") || value.contains("parkplatz") { return "parkingsign.circle" }
        if value.contains("supermarket") || value.contains("shop") || value.contains("store") { return "bag" }
        if value.contains("hotel") || value.contains("accommodation") { return "bed.double" }
        if value.contains("hospital") || value.contains("clinic") { return "cross" }
        return "mappin.and.ellipse"
    }
}

private enum GoogleSearchError: LocalizedError {
    case http(Int)
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .http(let code): return "Google Maps answered with HTTP \(code)."
        case .unexpectedResponse: return "Google Maps returned an unexpected search response."
        }
    }
}

struct PlaceSearchResult: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let category: String
    let categorySymbol: String
    let latitude: Double
    let longitude: Double
    var openingHours: [String]? = nil
    var isOpenNow: Bool? = nil

    var todayOpeningHours: String? {
        guard let openingHours else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        let weekdaySymbols = formatter.weekdaySymbols ?? []
        let weekdayIndex = Calendar.current.component(.weekday, from: Date()) - 1
        guard weekdaySymbols.indices.contains(weekdayIndex) else { return openingHours.first }
        let today = weekdaySymbols[weekdayIndex].lowercased()
        return openingHours.first { $0.lowercased().hasPrefix(today) } ?? openingHours.first
    }
}
