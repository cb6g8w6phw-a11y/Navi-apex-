import Foundation

/// Waze community road report decoded from the SABRE Plus RT adapter.
public struct WazeAlert: Hashable, Sendable, Identifiable {
    enum Kind: String, CaseIterable, Sendable { case police, accident, hazard, weather, roadworks, closure, jam }
    public let id: String
    let kind: Kind
    let subtype: String
    let location: LatLng
    let street: String?
    let reportedAt: Date
    let thumbsUp: Int
    let reliability: Int
    let heading: Double?
    let reportDescription: String?

    var plTitle: String {
        switch subtype {
        case "POLICE_HIDING": return "Ukryty patrol"
        case "POLICE_WITH_MOBILE_CAMERA", "POLICE_MOBILE_CAMERA": return "Kontrola prędkości"
        case "POLICE_VISIBLE": return "Widoczny patrol"
        case "SPEED_CAMERA", "CAMERA", "POLICE_CAMERA", "FIXED_SPEED_CAMERA": return "Fotoradar"
        case "RED_LIGHT_CAMERA", "TRAFFIC_LIGHT_CAMERA": return "Fotoradar na czerwonym świetle"
        case "AVERAGE_SPEED_CAMERA", "SECTION_CONTROL", "AVERAGE_SPEED_CONTROL": return "Odcinkowy pomiar prędkości"
        case "ACCIDENT_MAJOR": return "Poważny wypadek"
        case "ACCIDENT_MINOR": return "Kolizja"
        case "HAZARD_ON_ROAD_POT_HOLE": return "Dziura w jezdni"
        case "HAZARD_ON_ROAD_CAR_STOPPED": return "Auto na jezdni"
        case "HAZARD_ON_SHOULDER_CAR_STOPPED": return "Auto na poboczu"
        case "HAZARD_ON_ROAD_OBJECT": return "Przeszkoda na drodze"
        case "HAZARD_ON_ROAD_ICE", "HAZARD_WEATHER_FREEZING_RAIN": return "Śliska nawierzchnia"
        case "HAZARD_WEATHER_FOG": return "Mgła"
        case "HAZARD_WEATHER_FLOOD", "HAZARD_WEATHER_HEAVY_RAIN": return "Zalana droga"
        case "ROAD_CLOSED_HAZARD": return "Droga zamknięta"
        case "ROAD_CLOSED_CONSTRUCTION", "HAZARD_ON_ROAD_CONSTRUCTION": return "Roboty drogowe"
        case "JAM_LIGHT_TRAFFIC": return "Niewielkie spowolnienie"
        case "JAM_MODERATE_TRAFFIC": return "Spowolnienie"
        case "JAM_HEAVY_TRAFFIC": return "Duży korek"
        case "JAM_STAND_STILL_TRAFFIC": return "Zator drogowy"
        default:
            switch kind {
            case .police: return "Policja"
            case .accident: return "Wypadek"
            case .hazard: return "Zagrożenie"
            case .weather: return "Trudna pogoda"
            case .roadworks: return "Roboty drogowe"
            case .closure: return "Droga zamknięta"
            case .jam: return "Korek"
            }
        }
    }

    var spoken: String {
        switch kind {
        case .police: return "Uwaga, zgłoszenie policji przed tobą."
        case .accident: return "Uwaga, wypadek przed tobą."
        case .hazard: return "Uwaga, zagrożenie na drodze."
        case .weather: return "Uwaga, trudne warunki na drodze."
        case .roadworks: return "Uwaga, roboty drogowe."
        case .closure: return "Uwaga, zamknięta droga."
        case .jam: return "Uwaga, korek przed tobą."
        }
    }
}

public enum Waze {
    public struct Status: Sendable {
        public var at: Date
        public var code: Int
        public var count: Int
        public var types: [String: Int] = [:]
        public init(at: Date, code: Int, count: Int, types: [String: Int] = [:]) {
            self.at = at; self.code = code; self.count = count; self.types = types
        }
    }

    static func kind(type: String, subtype: String) -> WazeAlert.Kind? {
        switch type {
        case "POLICE", "POLICEMAN", "CAMERA", "SPEED_CAMERA", "RED_LIGHT_CAMERA", "AVERAGE_SPEED_CAMERA": return .police
        case "ACCIDENT": return .accident
        case "ROAD_CLOSED": return .closure
        case "JAM": return .jam
        case "CONSTRUCTION": return .roadworks
        case "WEATHERHAZARD", "HAZARD":
            if subtype == "HAZARD_ON_ROAD_CONSTRUCTION" { return .roadworks }
            if subtype.hasPrefix("HAZARD_WEATHER") || subtype == "HAZARD_ON_ROAD_ICE" { return .weather }
            return .hazard
        default: return nil
        }
    }

    static func typeKey(_ kind: WazeAlert.Kind) -> String {
        switch kind {
        case .police: return "POLICE"
        case .accident: return "ACCIDENT"
        case .hazard: return "HAZARD"
        case .weather: return "WEATHERHAZARD"
        case .roadworks: return "CONSTRUCTION"
        case .closure: return "ROAD_CLOSED"
        case .jam: return "JAM"
        }
    }
}
