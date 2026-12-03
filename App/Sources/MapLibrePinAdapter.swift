import CoreLocation

/// Converts the app's existing domain models into MapLibre's native pin model.
/// Keep filtering (zoom, visibility switches and viewport bounds) at the caller,
/// where the current MapKit coordinator already applies those rules.
enum MapLibrePinAdapter {
    static func makePins(
        results: [Place] = [],
        selected: Place? = nil,
        saved: [Place] = [],
        home: Place? = nil,
        work: Place? = nil,
        parking: Place? = nil,
        waze: [WazeAlert] = [],
        cameras: [HighwayCamera] = [],
        roadCameras: [RoadCamera] = [],
        speedCameras: Bool = true,
        plateCameras: Bool = true,
        watchCameras: Bool = false,
        roadEvents: [RoadEvent] = [],
        closures: [UserClosure] = [],
        signals: [LatLng] = [],
        user: LatLng? = nil,
        userHeading: Double = 0,
        route: [LatLng] = [],
        speedLimits: [SpeedLimit] = [],
        maneuver: Maneuver? = nil,
        fuel: [FuelStation] = []
    ) -> [MapLibrePin] {
        var pins: [MapLibrePin] = []
        var seen = Set<String>()

        func append(_ id: String, _ location: LatLng, _ kind: MapLibrePin.Kind, _ title: String, glyph: String? = nil) {
            guard location.lat.isFinite, location.lng.isFinite,
                  (-90...90).contains(location.lat), (-180...180).contains(location.lng),
                  seen.insert(id).inserted else { return }
            pins.append(MapLibrePin(
                id: id,
                coordinate: CLLocationCoordinate2D(latitude: location.lat, longitude: location.lng),
                kind: kind,
                title: title,
                glyphText: glyph
            ))
        }

        func wazeGlyph(_ subtype: String, _ kind: WazeAlert.Kind) -> String {
            switch subtype.uppercased() {
            case "POLICE_HIDING": return "👮"
            case "POLICE_WITH_MOBILE_CAMERA", "POLICE_MOBILE_CAMERA": return "📸"
            case "POLICE_VISIBLE": return "🚔"
            case "ACCIDENT_MAJOR": return "🚗💥"
            case "ACCIDENT_MINOR": return "🚙💥"
            case "HAZARD_ON_ROAD_POT_HOLE": return "🕳️"
            case "HAZARD_ON_ROAD_CAR_STOPPED", "HAZARD_ON_SHOULDER_CAR_STOPPED": return "🚗"
            case "HAZARD_ON_ROAD_ROAD_KILL", "HAZARD_ON_SHOULDER_ANIMALS": return "🦌"
            case "HAZARD_ON_ROAD_OBJECT": return "📦"
            case "HAZARD_ON_ROAD_TRAFFIC_LIGHT_FAULT": return "🚦"
            case "HAZARD_ON_ROAD_LANE_CLOSED", "HAZARD_ON_ROAD_CONSTRUCTION": return "🚧"
            case "HAZARD_ON_ROAD_OIL": return "🛢️"
            case "HAZARD_ON_ROAD_ICE", "HAZARD_WEATHER_FREEZING_RAIN": return "🧊"
            case "HAZARD_WEATHER_FOG": return "🌫️"
            case "HAZARD_WEATHER_HAIL": return "🌨️"
            case "HAZARD_WEATHER_FLOOD", "HAZARD_WEATHER_HEAVY_RAIN": return "🌊"
            case "HAZARD_WEATHER_HEAVY_SNOW": return "❄️"
            case "HAZARD_ON_SHOULDER_MISSING_SIGN": return "⚠️"
            case "HAZARD_ON_ROAD_EMERGENCY_VEHICLE": return "🚑"
            case "JAM_STAND_STILL_TRAFFIC": return "🚗🚗"
            case "JAM_HEAVY_TRAFFIC": return "🚙🚙"
            case "JAM_MODERATE_TRAFFIC": return "🚘"
            default:
                switch kind {
                case .police: return "🚓"
                case .accident: return "🚗💥"
                case .hazard: return "⚠️"
                case .weather: return "🌦️"
                case .roadworks: return "🚧"
                case .closure: return "⛔"
                case .jam: return "🚗🚗"
                }
            }
        }

        for place in results {
            guard place.id != selected?.id else { continue }
            append("result:\(place.id)", place.location, .result, place.name)
        }
        if let selected {
            append("selected:\(selected.id)", selected.location, .selected, selected.name)
        }

        var savedPlaces = [home, work, parking].compactMap { $0 }
        savedPlaces.append(contentsOf: saved)
        for place in savedPlaces {
            append("saved:\(place.id)", place.location, .saved, place.name)
        }

        for alert in waze {
            let subtype = alert.subtype.uppercased()
            let kind: MapLibrePin.Kind
            switch alert.kind {
            case .police: kind = .wazePolice
            case .accident: kind = .wazeAccident
            case .hazard:
                if subtype.contains("CAR_STOPPED") { kind = .wazeVehicle }
                else if subtype.contains("WEATHER") || subtype.contains("FOG") || subtype.contains("SNOW") { kind = .wazeWeather }
                else if subtype.contains("CONSTRUCTION") || subtype.contains("ROADWORK") { kind = .roadwork }
                else { kind = .wazeHazard }
            case .weather: kind = .wazeWeather
            case .roadworks: kind = .roadwork
            case .closure: kind = .closure
            case .jam:
                kind = (subtype.contains("HEAVY") || subtype.contains("STAND_STILL"))
                    ? .wazeHeavyTraffic : .wazeTraffic
            }
            append("waze:\(alert.id)", alert.location, kind, alert.plTitle, glyph: wazeGlyph(subtype, alert.kind))
        }

        for camera in cameras {
            let coordinate = LatLng(camera.lat, camera.lng)
            append("highway-camera:\(camera.id)", coordinate, .camera, camera.title + " · " + camera.road)
        }

        for camera in roadCameras {
            let enabled: Bool
            let kind: MapLibrePin.Kind
            let title: String
            switch camera.kind {
            case .speed:
                enabled = speedCameras
                kind = .speedCamera
                title = "Fotoradar" + (camera.maxspeedKmh.map { " · \(Int($0)) km/h" } ?? "")
            case .plate:
                enabled = plateCameras
                kind = .plateCamera
                title = camera.operatorName.map { "Czytnik tablic · \($0)" } ?? "Czytnik tablic"
            case .watch:
                enabled = watchCameras
                kind = .watchCamera
                title = "Monitoring"
            }
            if enabled { append("road-camera:\(camera.id)", camera.location, kind, title) }
        }

        for event in roadEvents {
            let kind: MapLibrePin.Kind
            switch event.kind {
            case .roadworks: kind = .roadwork
            case .warning: kind = .wazeHazard
            case .closure: kind = .closure
            }
            append("road-event:\(event.id)", event.location, kind, event.title)
        }

        for closure in closures {
            append("user-closure:\(closure.id)", closure.location, .closure,
                   closure.mode == "bike" ? "Zamknięta ścieżka" : "Zamknięta droga")
        }

        if let user {
            pins.append(MapLibrePin(
                id: "vehicle",
                coordinate: CLLocationCoordinate2D(latitude: user.lat, longitude: user.lng),
                kind: .vehicle,
                title: "Twoja pozycja",
                heading: userHeading
            ))
        }

        if route.count > 1 {
            var lastLimit: Double?
            for limit in speedLimits.sorted(by: { $0.startMeters < $1.startMeters }).prefix(20) {
                guard let kmh = limit.kmh, kmh > 0 else { continue }
                if let lastLimit, abs(lastLimit - kmh) < 0.1 { continue }
                lastLimit = kmh
                let point = Geo.point(along: route, meters: limit.startMeters)
                pins.append(MapLibrePin(
                    id: "speed-limit:\(Int(limit.startMeters)):\(Int(kmh))",
                    coordinate: CLLocationCoordinate2D(latitude: point.lat, longitude: point.lng),
                    kind: .speedLimit,
                    title: "Ograniczenie \(Int(kmh)) km/h",
                    glyphText: String(Int(kmh))
                ))
            }
        }

        for (index, signal) in signals.prefix(80).enumerated() {
            append("signal:\(index):\(signal.lat):\(signal.lng)", signal, .signal, "Sygnalizacja świetlna")
        }

        if let maneuver, maneuver.type != .arrive, maneuver.type != .depart {
            let arrow: String
            switch maneuver.type {
            case .turnLeft, .slightLeft, .keepLeft, .forkLeft, .rampLeft: arrow = "↰"
            case .turnRight, .slightRight, .keepRight, .forkRight, .rampRight: arrow = "↱"
            case .sharpLeft: arrow = "⤺"
            case .sharpRight: arrow = "⤻"
            case .uturn: arrow = "↶"
            case .roundabout: arrow = "↻"
            case .merge: arrow = "⇄"
            default: arrow = "↑"
            }
            pins.append(MapLibrePin(
                id: "maneuver:next",
                coordinate: CLLocationCoordinate2D(latitude: maneuver.location.lat, longitude: maneuver.location.lng),
                kind: .maneuver,
                title: maneuver.instruction,
                glyphText: arrow
            ))
        }

        for station in fuel {
            append("fuel:\(station.id)", station.location, .fuel,
                   station.title + (station.price > 0 ? " · " + station.priceText : ""))
        }
        return pins
    }
}
