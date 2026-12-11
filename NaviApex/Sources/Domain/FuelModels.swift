import Foundation

enum FuelKind: String, Codable, CaseIterable, Identifiable {
    case diesel
    case e5
    case e10
    case lpg

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .diesel: "Diesel"
        case .e5: "Super E5"
        case .e10: "Super E10"
        case .lpg: "LPG"
        }
    }
}

struct FuelPrice: Codable, Equatable, Identifiable {
    var id: String { "\(stationID)-\(fuelKind.rawValue)" }
    var stationID: String
    var fuelKind: FuelKind
    var pricePerLiter: Decimal
    var updatedAt: Date
}

struct FuelStation: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var latitude: Double
    var longitude: Double
    var address: String?
    var prices: [FuelPrice]
    var lastUpdatedAt: Date

    func price(for fuelKind: FuelKind) -> FuelPrice? {
        prices.first { $0.fuelKind == fuelKind }
    }

    func hasFreshPrices(maxAgeMinutes: Double, now: Date = Date()) -> Bool {
        guard maxAgeMinutes > 0 else { return false }
        return now.timeIntervalSince(lastUpdatedAt) <= maxAgeMinutes * 60
    }
}

enum FuelPriceSort: String, Codable, CaseIterable, Identifiable {
    case cheapest
    case nearest
    case alongRoute

    var id: String { rawValue }
}
