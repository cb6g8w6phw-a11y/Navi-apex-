import Foundation
import CoreLocation

/// Fetches current TomTom Orbis traffic incidents for small route-corridor bounding boxes.
final class TomTomTrafficService {
    private let keyStore = TomTomAPIKeyStore()
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 18
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config)
    }()

    private struct Response: Decodable { let incidents: [Incident] }
    private struct Incident: Decodable {
        let type: String?
        let geometry: Geometry
        let properties: Properties
    }
    private struct Geometry: Decodable {
        let type: String
        let point: [Double]?
        let line: [[Double]]?
        enum CodingKeys: String, CodingKey { case type, coordinates }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            type = try c.decode(String.self, forKey: .type)
            point = try? c.decode([Double].self, forKey: .coordinates)
            line = try? c.decode([[Double]].self, forKey: .coordinates)
        }
        var center: (latitude: Double, longitude: Double)? {
            let values = point.map { [$0] } ?? line
            guard let values, !values.isEmpty else { return nil }
            let valid = values.filter { $0.count >= 2 }
            guard !valid.isEmpty else { return nil }
            let longitude = valid.map { $0[0] }.reduce(0, +) / Double(valid.count)
            let latitude = valid.map { $0[1] }.reduce(0, +) / Double(valid.count)
            guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
            return (latitude, longitude)
        }
    }
    private struct Properties: Decodable {
        let id: String
        let iconCategory: String
        let events: [Event]?
        let from: String?
        let to: String?
        let delayInSeconds: Int?
        let roadNumbers: [String]?
        let lastReportTime: String?
    }
    private struct Event: Decodable {
        let description: String
        let iconCategory: String?
    }

    func incidents(along route: [CLLocationCoordinate2D]) async -> [RoadReport] {
        guard route.count > 1, let key = try? keyStore.load(), let key, !key.isEmpty else { return [] }
        let boxes = routeBoxes(route)
        guard !boxes.isEmpty else { return [] }
        var reportsByID: [String: RoadReport] = [:]
        for box in boxes {
            guard !Task.isCancelled else { break }
            do {
                let url = URL(string: "https://api.tomtom.com/maps/orbis/traffic/incidents/details?apiVersion=2&bbox=\(box)&timeValidity=present")!
                var request = URLRequest(url: url)
                request.httpMethod = "GET"
                request.setValue(key, forHTTPHeaderField: "TomTom-Api-Key")
                request.setValue("incidents(type,geometry(type,coordinates),properties(id,iconCategory,events(description,iconCategory),from,to,delayInSeconds,roadNumbers,lastReportTime))", forHTTPHeaderField: "Attributes")
                request.setValue("pl-PL", forHTTPHeaderField: "Accept-Language")
                request.setValue("application/json", forHTTPHeaderField: "Accept")
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { continue }
                let decoded = try JSONDecoder().decode(Response.self, from: data)
                for incident in decoded.incidents {
                    guard let report = makeReport(incident) else { continue }
                    reportsByID[report.externalID ?? report.id.uuidString] = report
                }
            } catch {
                // A failed area request must not block other route segments or navigation.
                continue
            }
        }
        return Array(reportsByID.values)
    }

    private func routeBoxes(_ route: [CLLocationCoordinate2D]) -> [String] {
        let sampled = stride(from: 0, to: route.count, by: 18).map { route[$0] } + [route[route.count - 1]]
        return sampled.prefix(10).compactMap { point in
            let latPad = 0.025
            let lonPad = 0.035 / max(0.35, cos(point.latitude * .pi / 180))
            let minLat = max(-90, point.latitude - latPad)
            let maxLat = min(90, point.latitude + latPad)
            let minLon = max(-180, point.longitude - lonPad)
            let maxLon = min(180, point.longitude + lonPad)
            return "\(minLon),\(minLat),\(maxLon),\(maxLat)"
        }
    }

    private func makeReport(_ incident: Incident) -> RoadReport? {
        guard let center = incident.geometry.center else { return nil }
        let category = incident.properties.iconCategory.lowercased()
        let type: RoadReportType
        switch category {
        case "accident": type = .accident
        case "roadworks", "roadworks", "roadclosed", "laneclosed": type = .roadworks
        default: type = .hazard
        }
        var details = incident.properties.events?.map(\.description).filter { !$0.isEmpty }.joined(separator: " • ") ?? ""
        let road = incident.properties.roadNumbers?.joined(separator: ", ")
        if let road, !road.isEmpty { details = details.isEmpty ? road : "\(details) • \(road)" }
        if let from = incident.properties.from, !from.isEmpty {
            let to = incident.properties.to.map { " → \($0)" } ?? ""
            let segment = "\(from)\(to)"
            details = details.isEmpty ? segment : "\(details) • \(segment)"
        }
        if let delay = incident.properties.delayInSeconds, delay > 0 {
            details += (details.isEmpty ? "" : " • ") + "Opóźnienie ok. \(max(1, delay / 60)) min"
        }
        let date = incident.properties.lastReportTime.flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()
        let id = incident.properties.id
        let hex = id.utf8.map { String(format: "%02x", $0) }.joined()
        let padded = String((hex + String(repeating: "0", count: 32)).prefix(32))
        let uuid = UUID(uuidString: "\(padded.prefix(8))-\(padded.dropFirst(8).prefix(4))-\(padded.dropFirst(12).prefix(4))-\(padded.dropFirst(16).prefix(4))-\(padded.dropFirst(20).prefix(12))") ?? UUID()
        return RoadReport(
            id: uuid,
            type: type,
            latitude: center.latitude,
            longitude: center.longitude,
            createdAt: date,
            updatedAt: date,
            source: .imported,
            details: details.isEmpty ? "Zdarzenie TomTom" : details,
            externalID: "tomtom:\(id)"
        )
    }
}
