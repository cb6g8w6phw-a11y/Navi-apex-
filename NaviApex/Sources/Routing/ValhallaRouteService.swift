import CoreLocation
import Foundation

enum RouteTravelMode: String, CaseIterable, Identifiable {
    case car, bicycle, walking
    var id: String { rawValue }
    var title: String {
        switch self { case .car: "Samochód"; case .bicycle: "Rower"; case .walking: "Pieszo" }
    }
    var symbol: String {
        switch self { case .car: "car.fill"; case .bicycle: "bicycle"; case .walking: "figure.walk" }
    }
    var costing: String {
        switch self { case .car: "auto"; case .bicycle: "bicycle"; case .walking: "pedestrian" }
    }
}

struct RouteManeuver: Identifiable {
    let id: String
    let instruction: String
    let distanceKilometers: Double
    let durationSeconds: Double
}

struct RouteOption: Identifiable {
    let id: String
    let distanceKilometers: Double
    let durationSeconds: Double
    let coordinates: [CLLocationCoordinate2D]
    let maneuvers: [RouteManeuver]
    let title: String
    var distanceText: String {
        distanceKilometers < 1 ? "\(Int((distanceKilometers * 1000).rounded())) m" : String(format: "%.1f km", distanceKilometers)
    }
    var durationText: String {
        let minutes = max(1, Int((durationSeconds / 60).rounded()))
        return minutes >= 60 ? "\(minutes / 60) godz. \(minutes % 60) min" : "\(minutes) min"
    }
}

struct RouteDestination: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let title: String
}

enum ValhallaRouteError: LocalizedError {
    case invalidResponse, noRoute, server(String)
    var errorDescription: String? {
        switch self {
        case .invalidResponse: "Serwer tras zwrócił nieprawidłową odpowiedź."
        case .noRoute: "Nie znaleziono trasy dla tego środka transportu."
        case .server(let message): message
        }
    }
}

enum ValhallaRouteService {
    // Public FOSSGIS Valhalla demo endpoint. Best-effort service under fair-use limits;
    // requests are made only when the user explicitly calculates or changes a route.
    private static let endpoint = URL(string: "https://valhalla1.openstreetmap.de/route")!

    static func calculate(from origin: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D, mode: RouteTravelMode) async throws -> [RouteOption] {
        if mode == .car,
           let savedKey = try? RoutingAPIKeyStore().load(),
           let apiKey = savedKey,
           !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return try await calculateOpenRouteService(from: origin, to: destination, apiKey: apiKey)
        }
        return try await calculateValhalla(from: origin, to: destination, mode: mode)
    }

    private static func calculateValhalla(from origin: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D, mode: RouteTravelMode) async throws -> [RouteOption] {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Navi-Apex-iOS", forHTTPHeaderField: "X-Client-Id")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "locations": [
                ["lat": origin.latitude, "lon": origin.longitude],
                ["lat": destination.latitude, "lon": destination.longitude]
            ],
            "costing": mode.costing,
            "units": "kilometers",
            "language": "pl-PL",
            "alternates": 2
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ValhallaRouteError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 429 { throw ValhallaRouteError.server("Serwer tras jest chwilowo przeciążony. Spróbuj za chwilę.") }
            if let body = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let message = body["error"] as? String {
                throw ValhallaRouteError.server(message)
            }
            throw ValhallaRouteError.server("Nie udało się pobrać trasy (HTTP \(http.statusCode)).")
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let mainTrip = root["trip"] as? [String: Any] else { throw ValhallaRouteError.invalidResponse }

        var trips = [mainTrip]
        if let alternatives = root["alternates"] as? [[String: Any]] {
            trips.append(contentsOf: alternatives.compactMap { $0["trip"] as? [String: Any] })
        }
        let options = trips.enumerated().compactMap { index, trip -> RouteOption? in
            guard let summary = trip["summary"] as? [String: Any],
                  let legs = trip["legs"] as? [[String: Any]] else { return nil }
            let coordinates = legs.compactMap { $0["shape"] as? String }.flatMap(decodePolyline6)
            guard coordinates.count > 1 else { return nil }
            let maneuverObjects = legs.flatMap { $0["maneuvers"] as? [[String: Any]] ?? [] }
            let maneuvers = maneuverObjects.enumerated().compactMap { maneuverIndex, maneuver -> RouteManeuver? in
                guard let instruction = maneuver["instruction"] as? String,
                      !instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
                return RouteManeuver(
                    id: "\(mode.rawValue)-\(index)-\(maneuverIndex)",
                    instruction: instruction,
                    distanceKilometers: (maneuver["length"] as? NSNumber)?.doubleValue ?? 0,
                    durationSeconds: (maneuver["time"] as? NSNumber)?.doubleValue ?? 0
                )
            }
            return RouteOption(
                id: "\(mode.rawValue)-\(index)-\(UUID().uuidString)",
                distanceKilometers: (summary["length"] as? NSNumber)?.doubleValue ?? 0,
                durationSeconds: (summary["time"] as? NSNumber)?.doubleValue ?? 0,
                coordinates: coordinates,
                maneuvers: maneuvers,
                title: index == 0 ? "Najszybsza" : "Alternatywa \(index)"
            )
        }
        guard !options.isEmpty else { throw ValhallaRouteError.noRoute }
        return options
    }

    private static func calculateOpenRouteService(from origin: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D, apiKey: String) async throws -> [RouteOption] {
        guard let url = URL(string: "https://api.heigit.org/openrouteservice/v2/directions/driving-car") else {
            throw ValhallaRouteError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(apiKey, forHTTPHeaderField: "Authorization")

        let straightLineMeters = CLLocation(latitude: origin.latitude, longitude: origin.longitude)
            .distance(from: CLLocation(latitude: destination.latitude, longitude: destination.longitude))
        var body: [String: Any] = [
            "coordinates": [
                [origin.longitude, origin.latitude],
                [destination.longitude, destination.latitude]
            ],
            "instructions": true,
            "language": "pl",
            "units": "m",
            "geometry": true
        ]
        if straightLineMeters <= 95_000 {
            body["alternative_routes"] = [
                "target_count": 2,
                "weight_factor": 1.4,
                "share_factor": 0.6
            ]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ValhallaRouteError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 {
                throw ValhallaRouteError.server("Klucz OpenRouteService jest nieprawidłowy. Sprawdź go w ustawieniach nawigacji.")
            }
            if http.statusCode == 403 {
                throw ValhallaRouteError.server("OpenRouteService odrzucił żądanie. Sprawdź aktywność klucza i dzienny limit.")
            }
            if http.statusCode == 429 {
                throw ValhallaRouteError.server("Wykorzystano limit zapytań na minutę. Odczekaj chwilę i spróbuj ponownie.")
            }
            if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let error = root["error"] as? [String: Any],
               let message = error["message"] as? String {
                throw ValhallaRouteError.server(message)
            }
            throw ValhallaRouteError.server("OpenRouteService zwrócił błąd HTTP \(http.statusCode).")
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let routeObjects = root["routes"] as? [[String: Any]] else {
            throw ValhallaRouteError.invalidResponse
        }

        let options = routeObjects.enumerated().compactMap { index, route -> RouteOption? in
            guard let summary = route["summary"] as? [String: Any],
                  let geometry = route["geometry"] as? String else { return nil }
            let coordinates = decodePolyline(geometry, precision: 100_000)
            guard coordinates.count > 1 else { return nil }
            let segments = route["segments"] as? [[String: Any]] ?? []
            let stepObjects = segments.flatMap { $0["steps"] as? [[String: Any]] ?? [] }
            let maneuvers = stepObjects.enumerated().compactMap { stepIndex, step -> RouteManeuver? in
                guard let instruction = step["instruction"] as? String,
                      !instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
                return RouteManeuver(
                    id: "ors-\(index)-\(stepIndex)",
                    instruction: instruction,
                    distanceKilometers: ((step["distance"] as? NSNumber)?.doubleValue ?? 0) / 1000,
                    durationSeconds: (step["duration"] as? NSNumber)?.doubleValue ?? 0
                )
            }
            return RouteOption(
                id: "ors-\(index)-\(UUID().uuidString)",
                distanceKilometers: ((summary["distance"] as? NSNumber)?.doubleValue ?? 0) / 1000,
                durationSeconds: (summary["duration"] as? NSNumber)?.doubleValue ?? 0,
                coordinates: coordinates,
                maneuvers: maneuvers,
                title: index == 0 ? "Najszybsza" : "Alternatywa \(index)"
            )
        }
        guard !options.isEmpty else { throw ValhallaRouteError.noRoute }
        return options
    }

    private static func decodePolyline(_ encoded: String, precision: Double) -> [CLLocationCoordinate2D] {
        let bytes = Array(encoded.utf8)
        var index = 0, latitude = 0, longitude = 0
        var coordinates: [CLLocationCoordinate2D] = []
        func readDelta() -> Int? {
            var value = 0, shift = 0
            while index < bytes.count {
                let byte = Int(bytes[index]) - 63
                index += 1
                value |= (byte & 0x1f) << shift
                shift += 5
                if byte < 0x20 { return (value & 1) == 1 ? ~(value >> 1) : value >> 1 }
                if shift > 30 { return nil }
            }
            return nil
        }
        while index < bytes.count {
            guard let latDelta = readDelta(), let lonDelta = readDelta() else { break }
            latitude += latDelta
            longitude += lonDelta
            coordinates.append(CLLocationCoordinate2D(latitude: Double(latitude) / precision, longitude: Double(longitude) / precision))
        }
        return coordinates
    }

    private static func decodePolyline6(_ encoded: String) -> [CLLocationCoordinate2D] {
        let bytes = Array(encoded.utf8)
        var index = 0, latitude = 0, longitude = 0
        var coordinates: [CLLocationCoordinate2D] = []
        func readDelta() -> Int? {
            var value = 0, shift = 0
            while index < bytes.count {
                let byte = Int(bytes[index]) - 63
                index += 1
                value |= (byte & 0x1f) << shift
                shift += 5
                if byte < 0x20 { return (value & 1) == 1 ? ~(value >> 1) : value >> 1 }
                if shift > 30 { return nil }
            }
            return nil
        }
        while index < bytes.count {
            guard let latDelta = readDelta(), let lonDelta = readDelta() else { break }
            latitude += latDelta
            longitude += lonDelta
            coordinates.append(CLLocationCoordinate2D(latitude: Double(latitude) / 1_000_000, longitude: Double(longitude) / 1_000_000))
        }
        return coordinates
    }
}
