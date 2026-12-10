import CoreLocation
import Foundation

enum FuelSearchError: LocalizedError {
    case missingAPIKey, invalidURL, invalidResponse, api(String), rateLimited(Date)
    var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "Najpierw wpisz klucz Tankerkönig w ustawieniach cen paliw."
        case .invalidURL, .invalidResponse: return "Nie udało się odczytać odpowiedzi Tankerkönig."
        case .api(let message): return "Tankerkönig: \(message)"
        case .rateLimited(let date):
            return "Limit Tankerkönig: następne wyszukiwanie za około \(max(1, Int(ceil(date.timeIntervalSinceNow)))) s."
        }
    }
}

final class FuelSearchService {
    private let keyStore = FuelAPIKeyStore()
    private let session: URLSession
    private let lastRequestKey = "NaviApex.Tankerkonig.lastSearch"
    init(session: URLSession = .shared) { self.session = session }

    func searchNearby(latitude: Double, longitude: Double, radiusKilometers: Int) async throws -> [FuelStation] {
        guard let apiKey = try keyStore.load(), !apiKey.isEmpty else { throw FuelSearchError.missingAPIKey }
        let defaults = UserDefaults.standard
        if let last = defaults.object(forKey: lastRequestKey) as? Date {
            let next = last.addingTimeInterval(60)
            if Date() < next { throw FuelSearchError.rateLimited(next) }
        }

        guard var components = URLComponents(string: "https://creativecommons.tankerkoenig.de/api/v4/stations/search") else {
            throw FuelSearchError.invalidURL
        }
        components.queryItems = [
            URLQueryItem(name: "apikey", value: apiKey),
            URLQueryItem(name: "lat", value: String(latitude)),
            URLQueryItem(name: "lng", value: String(longitude)),
            URLQueryItem(name: "rad", value: String(min(max(radiusKilometers, 1), 25)))
        ]
        guard let url = components.url else { throw FuelSearchError.invalidURL }

        // This URL contains the private API key. Never print or log it.
        defaults.set(Date(), forKey: lastRequestKey)
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FuelSearchError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            let payload = try? JSONDecoder().decode(APIErrorPayload.self, from: data)
            throw FuelSearchError.api(payload?.message ?? "Błąd HTTP \(http.statusCode).")
        }

        let decoded: TankerkoenigSearchResponse
        do { decoded = try JSONDecoder().decode(TankerkoenigSearchResponse.self, from: data) }
        catch { throw FuelSearchError.invalidResponse }

        let updatedAt = ISO8601DateFormatter().date(from: decoded.timestamp) ?? Date()
        return decoded.stations.map { station in
            let prices = station.fuels.compactMap { fuel -> FuelPrice? in
                let name = fuel.name.lowercased()
                let kind: FuelKind?
                if name.contains("e10") { kind = .e10 }
                else if name.contains("e5") { kind = .e5 }
                else if name.contains("diesel") { kind = .diesel }
                else { kind = nil }
                guard let kind, let amount = fuel.price, amount > 0 else { return nil }
                return FuelPrice(stationID: station.id, fuelKind: kind, pricePerLiter: Decimal(amount), updatedAt: updatedAt)
            }
            let address = [station.street, station.postalCode, station.place]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
            return FuelStation(
                id: station.id,
                name: station.brand?.isEmpty == false ? station.brand! : station.name,
                latitude: station.coords.lat,
                longitude: station.coords.lng,
                address: address.isEmpty ? nil : address,
                prices: prices,
                lastUpdatedAt: updatedAt
            )
        }
    }
}

private struct TankerkoenigSearchResponse: Decodable {
    let timestamp: String
    let stations: [TankerkoenigStation]
}
private struct TankerkoenigStation: Decodable {
    let id: String
    let name: String
    let brand: String?
    let street: String?
    let postalCode: String?
    let place: String?
    let coords: TankerkoenigCoordinates
    let fuels: [TankerkoenigFuel]
}
private struct TankerkoenigCoordinates: Decodable { let lat: Double; let lng: Double }
private struct TankerkoenigFuel: Decodable { let name: String; let price: Double? }
private struct APIErrorPayload: Decodable { let message: String? }
