import Foundation

struct PlaceSearchResult: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let latitude: Double
    let longitude: Double
}

enum PhotonPlaceSearchService {
    static func search(query: String) async throws -> [PlaceSearchResult] {
        var components = URLComponents(string: "https://photon.komoot.io/api/")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: "6"),
            URLQueryItem(name: "lang", value: "pl")
        ]

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("NaviApex-iOS/1.12.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let payload = try JSONDecoder().decode(PhotonResponse.self, from: data)
        return payload.features.compactMap { feature in
            guard feature.geometry.coordinates.count >= 2 else { return nil }

            let longitude = feature.geometry.coordinates[0]
            let latitude = feature.geometry.coordinates[1]
            let properties = feature.properties
            let title = properties.name
                ?? properties.street
                ?? properties.city
                ?? properties.district
                ?? properties.country
                ?? "Wybrane miejsce"

            let streetLine = [properties.street, properties.housenumber]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            let cityLine = [properties.postcode, properties.city ?? properties.district]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            let regionLine = [properties.state, properties.country]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: ", ")

            let subtitle = [streetLine, cityLine, regionLine]
                .filter { !$0.isEmpty && $0.localizedCaseInsensitiveCompare(title) != .orderedSame }
                .joined(separator: ", ")

            let stableID: String
            if let osmID = properties.osmID {
                stableID = "\(properties.osmType ?? "place")-\(osmID)"
            } else {
                stableID = String(format: "%.6f,%.6f", latitude, longitude)
            }

            return PlaceSearchResult(
                id: stableID,
                title: title,
                subtitle: subtitle,
                latitude: latitude,
                longitude: longitude
            )
        }
    }
}

private struct PhotonResponse: Decodable {
    let features: [PhotonFeature]
}

private struct PhotonFeature: Decodable {
    let geometry: PhotonGeometry
    let properties: PhotonProperties
}

private struct PhotonGeometry: Decodable {
    let coordinates: [Double]
}

private struct PhotonProperties: Decodable {
    let name: String?
    let street: String?
    let housenumber: String?
    let postcode: String?
    let city: String?
    let district: String?
    let state: String?
    let country: String?
    let osmType: String?
    let osmID: Int64?

    enum CodingKeys: String, CodingKey {
        case name, street, housenumber, postcode, city, district, state, country
        case osmType = "osm_type"
        case osmID = "osm_id"
    }
}
