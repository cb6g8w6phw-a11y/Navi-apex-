import Foundation

struct PlaceSearchResult: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let category: String
    let categorySymbol: String
    let latitude: Double
    let longitude: Double
}

// Enriched Photon results: address hierarchy and OpenStreetMap place categories.
enum PhotonPlaceSearchService {
    static func search(query: String) async throws -> [PlaceSearchResult] {
        var components = URLComponents(string: "https://photon.komoot.io/api/")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: "8"),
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
            let streetLine = [properties.street, properties.housenumber]
                .compactMap { $0?.trimmedNonEmpty }
                .joined(separator: " ")
            let title = properties.name?.trimmedNonEmpty
                ?? (!streetLine.isEmpty ? streetLine : nil)
                ?? properties.city?.trimmedNonEmpty
                ?? properties.locality?.trimmedNonEmpty
                ?? properties.district?.trimmedNonEmpty
                ?? properties.country?.trimmedNonEmpty
                ?? "Wybrane miejsce"

            let city = properties.city?.trimmedNonEmpty
                ?? properties.locality?.trimmedNonEmpty
                ?? properties.district?.trimmedNonEmpty
            let postcodeCity = [properties.postcode?.trimmedNonEmpty, city]
                .compactMap { $0 }
                .joined(separator: " ")
            let addressParts = [
                streetLine,
                postcodeCity,
                properties.district?.trimmedNonEmpty,
                properties.county?.trimmedNonEmpty,
                properties.state?.trimmedNonEmpty,
                properties.country?.trimmedNonEmpty
            ]
            let subtitle = addressParts
                .compactMap { $0 }
                .filter { !$0.localizedCaseInsensitiveContains(title) || $0.localizedCaseInsensitiveCompare(title) != .orderedSame }
                .reduce(into: [String]()) { parts, part in
                    if !parts.contains(where: { $0.localizedCaseInsensitiveCompare(part) == .orderedSame }) {
                        parts.append(part)
                    }
                }
                .joined(separator: ", ")

            let stableID: String
            if let osmID = properties.osmID {
                stableID = "\(properties.osmType ?? "place")-\(osmID)"
            } else {
                stableID = String(format: "%.6f,%.6f", latitude, longitude)
            }

            let category = categoryLabel(key: properties.osmKey, value: properties.osmValue, layer: properties.layerType)
            let symbol = categorySymbol(key: properties.osmKey, value: properties.osmValue)

            return PlaceSearchResult(
                id: stableID,
                title: title,
                subtitle: subtitle,
                category: category,
                categorySymbol: symbol,
                latitude: latitude,
                longitude: longitude
            )
        }
    }

    private static func categoryLabel(key: String?, value: String?, layer: String?) -> String {
        switch (key?.lowercased(), value?.lowercased()) {
        case ("amenity", "restaurant"): return "Restauracja"
        case ("amenity", "cafe"): return "Kawiarnia"
        case ("amenity", "fast_food"): return "Fast food"
        case ("amenity", "bar"), ("amenity", "pub"): return "Bar"
        case ("amenity", "fuel"): return "Stacja paliw"
        case ("amenity", "pharmacy"): return "Apteka"
        case ("amenity", "hospital"), ("amenity", "clinic"): return "Opieka medyczna"
        case ("amenity", "parking"): return "Parking"
        case ("amenity", "school"), ("amenity", "kindergarten"): return "Edukacja"
        case ("amenity", "bank"), ("amenity", "atm"): return "Bankomat / bank"
        case ("shop", "supermarket"), ("shop", "convenience"): return "Sklep"
        case ("shop", _): return "Sklep"
        case ("tourism", "hotel"), ("tourism", "guest_house"): return "Nocleg"
        case ("tourism", "museum"): return "Muzeum"
        case ("tourism", "attraction"): return "Atrakcja turystyczna"
        case ("leisure", "park"): return "Park"
        case ("highway", "bus_stop"): return "Przystanek autobusowy"
        case ("railway", "station"): return "Stacja kolejowa"
        case ("place", "city"): return "Miasto"
        case ("place", "town"): return "Miasteczko"
        case ("place", "village"), ("place", "hamlet"): return "Miejscowość"
        case ("place", "suburb"), ("place", "neighbourhood"): return "Dzielnica"
        case ("building", _): return "Budynek"
        default:
            switch layer?.lowercased() {
            case "house": return "Adres"
            case "street": return "Ulica"
            case "city": return "Miejscowość"
            case "district": return "Dzielnica"
            case "locality": return "Lokalizacja"
            case "country": return "Kraj"
            default: return "Miejsce"
            }
        }
    }

    private static func categorySymbol(key: String?, value: String?) -> String {
        switch (key?.lowercased(), value?.lowercased()) {
        case ("amenity", "restaurant"), ("amenity", "fast_food"): return "fork.knife"
        case ("amenity", "cafe"), ("amenity", "bar"), ("amenity", "pub"): return "cup.and.saucer"
        case ("amenity", "fuel"): return "fuelpump"
        case ("amenity", "pharmacy"): return "cross.case"
        case ("amenity", "hospital"), ("amenity", "clinic"): return "cross"
        case ("amenity", "parking"): return "parkingsign.circle"
        case ("amenity", "bank"), ("amenity", "atm"): return "banknote"
        case ("shop", _): return "bag"
        case ("tourism", "hotel"), ("tourism", "guest_house"): return "bed.double"
        case ("tourism", _): return "camera"
        case ("leisure", "park"): return "tree"
        case ("highway", "bus_stop"): return "bus"
        case ("railway", "station"): return "tram"
        case ("place", _): return "building.2"
        default: return "mappin.and.ellipse"
        }
    }
}

private extension String {
    var trimmedNonEmpty: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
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
    let locality: String?
    let district: String?
    let county: String?
    let state: String?
    let country: String?
    let osmKey: String?
    let osmValue: String?
    let layerType: String?
    let osmType: String?
    let osmID: Int64?

    enum CodingKeys: String, CodingKey {
        case name, street, housenumber, postcode, city, locality, district, county, state, country
        case osmKey = "osm_key"
        case osmValue = "osm_value"
        case layerType = "type"
        case osmType = "osm_type"
        case osmID = "osm_id"
    }
}
