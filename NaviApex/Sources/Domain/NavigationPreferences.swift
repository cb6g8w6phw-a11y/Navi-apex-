import Foundation

struct NavigationPreferences: Codable, Equatable {
    var avoidHighways = false
    var avoidTollRoads = false
    var voiceGuidanceEnabled = true
    var voiceVolume: Double = 1
    var speedLimitWarningsEnabled = true
    var speedingToleranceKmh: Int = 5
}

struct FuelPreferences: Codable, Equatable {
    var preferredFuelKind: FuelKind = .diesel
    var showStationsAlongRoute = true
    var lowFuelWarningEnabled = true
    var lowFuelWarningRangeKilometers: Double = 80
    var maxPriceAgeMinutes: Double = 60
}
