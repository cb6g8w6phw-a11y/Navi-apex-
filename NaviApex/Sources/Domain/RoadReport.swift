import Foundation

enum RoadReportType: String, Codable, CaseIterable, Identifiable {
    case speedCamera
    case redLightCamera
    case averageSpeedCamera
    case mobileSpeedCamera
    case police
    case policeAircraft
    case accident
    case hazard
    case roadworks

    var id: String { rawValue }
}

enum RoadReportSource: String, Codable {
    case community
    case official
    case imported
}

struct RoadReport: Codable, Identifiable, Equatable {
    let id: UUID
    var type: RoadReportType
    var latitude: Double
    var longitude: Double
    var createdAt: Date
    var updatedAt: Date
    var source: RoadReportSource
    var details: String?
    var confirmationCount: Int
    var externalID: String? = nil

    init(
        id: UUID = UUID(),
        type: RoadReportType,
        latitude: Double,
        longitude: Double,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        source: RoadReportSource,
        details: String? = nil,
        confirmationCount: Int = 0,
        externalID: String? = nil
    ) {
        self.id = id
        self.type = type
        self.latitude = latitude
        self.longitude = longitude
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.source = source
        self.details = details
        self.confirmationCount = max(0, confirmationCount)
        self.externalID = externalID
    }

    func isFresh(maxAgeHours: Double, now: Date = Date()) -> Bool {
        guard maxAgeHours > 0 else { return false }
        return now.timeIntervalSince(updatedAt) <= maxAgeHours * 3_600
    }
}

struct ReportPreferences: Codable, Equatable {
    var enabledTypes: Set<RoadReportType> = Set(RoadReportType.allCases)
    var voiceAlertsEnabled = true
    var vibrationEnabled = true
    var maxAgeHours: Double = 24
    var alertDistanceMeters: Double = 700
    var speedingWarningEnabled = true
    var speedingToleranceKmh: Int = 5
}
