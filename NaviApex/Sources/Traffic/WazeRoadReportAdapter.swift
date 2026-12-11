import Foundation

enum WazeRoadReportAdapter {
    static func makeReport(_ alert: WazeAlert) -> RoadReport {
        let subtype = alert.subtype.uppercased()
        let type: RoadReportType
        if subtype == "POLICE_WITH_MOBILE_CAMERA" || subtype == "POLICE_MOBILE_CAMERA" ||
            subtype == "POLICE_VISIBLE" || subtype == "POLICE_HIDING" {
            // Mobilna kontrola policyjna to patrol, nie stały fotoradar.
            type = .police
        } else if subtype.contains("AVERAGE_SPEED") || subtype.contains("SECTION_CONTROL") {
            type = .averageSpeedCamera
        } else if subtype.contains("RED_LIGHT") || subtype.contains("TRAFFIC_LIGHT_CAMERA") {
            type = .redLightCamera
        } else if subtype.contains("SPEED_CAMERA") || subtype == "CAMERA" ||
                    subtype == "POLICE_CAMERA" || subtype == "FIXED_SPEED_CAMERA" {
            type = .speedCamera
        } else if subtype.contains("MOBILE_CAMERA") {
            type = .mobileSpeedCamera
        } else {
            switch alert.kind {
            case .police: type = .police
            case .accident: type = .accident
            case .roadworks, .closure: type = .roadworks
            case .hazard, .weather, .jam: type = .hazard
            }
        }
        let hex = alert.id.utf8.map { String(format: "%02x", $0) }.joined()
        let padded = String((hex + String(repeating: "0", count: 32)).prefix(32))
        let uuid = UUID(uuidString: "\(padded.prefix(8))-\(padded.dropFirst(8).prefix(4))-\(padded.dropFirst(12).prefix(4))-\(padded.dropFirst(16).prefix(4))-\(padded.dropFirst(20).prefix(12))") ?? UUID()
        let details = [alert.street, alert.reportDescription].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " • ")
        let iconMetadata = "WAZE|\(alert.kind.rawValue)|\(subtype)"
        let displayDetails = [alert.plTitle, details].filter { !$0.isEmpty }.joined(separator: " • ")
        return RoadReport(
            id: uuid,
            type: type,
            latitude: alert.location.lat,
            longitude: alert.location.lng,
            createdAt: alert.reportedAt,
            updatedAt: alert.reportedAt,
            source: .imported,
            details: "\(iconMetadata) • \(displayDetails)",
            confirmationCount: alert.thumbsUp,
            externalID: alert.id
        )
    }
}
