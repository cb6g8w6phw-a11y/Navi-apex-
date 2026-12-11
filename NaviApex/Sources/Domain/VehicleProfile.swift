import Foundation

enum VehicleFuelType: String, Codable, CaseIterable, Identifiable {
    case diesel
    case petrolE5
    case petrolE10
    case lpg

    var id: String { rawValue }
}

struct VehicleProfile: Codable, Equatable {
    var name: String
    var fuelType: VehicleFuelType
    var tankCapacityLiters: Double
    var fuelRemainingLiters: Double
    var averageConsumptionLitersPer100Km: Double
    var odometerKilometers: Double?

    var estimatedRangeKilometers: Double? {
        guard averageConsumptionLitersPer100Km > 0,
              fuelRemainingLiters >= 0 else { return nil }
        return fuelRemainingLiters / averageConsumptionLitersPer100Km * 100
    }

    var estimatedLitersToFill: Double {
        max(0, tankCapacityLiters - fuelRemainingLiters)
    }

    mutating func recordRefuel(addedLiters: Double) {
        guard addedLiters > 0 else { return }
        fuelRemainingLiters = min(tankCapacityLiters, fuelRemainingLiters + addedLiters)
    }

    mutating func updateFuelLevel(liters: Double) {
        fuelRemainingLiters = min(max(0, liters), max(0, tankCapacityLiters))
    }
}
