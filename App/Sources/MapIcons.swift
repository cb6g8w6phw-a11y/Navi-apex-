import UIKit

/// One visual taxonomy for every live report, map marker, detail card and navigation alert.
enum RoadEventVisual: String {
    case police, accident, jam, roadworks, closure, hazard, weather
    case speedCamera, redLightCamera, combinedCamera, plateReader
    case laneClosed, shoulderCar, animal, cyclist, roadFeature, accidentHotspot, help, mapChat, unknown

    var spec: (symbol: String, color: UIColor) {
        switch self {
        case .police: return ("star.fill", UIColor(hex: 0x1677F2))
        case .accident: return ("car.2.fill", UIColor(hex: 0xE53945))
        case .jam: return ("car.2.fill", UIColor(hex: 0xF59E0B))
        case .roadworks: return ("cone.fill", UIColor(hex: 0xF59E0B))
        case .closure, .laneClosed: return ("nosign", UIColor(hex: 0xE53945))
        case .hazard, .accidentHotspot: return ("exclamationmark.triangle.fill", UIColor(hex: 0xE53945))
        case .weather: return ("cloud.rain.fill", UIColor(hex: 0x2586E8))
        case .speedCamera: return ("camera.fill", UIColor(hex: 0xF59E0B))
        case .redLightCamera: return ("trafficlight.fill", UIColor(hex: 0xF59E0B))
        case .combinedCamera: return ("camera.metering.center", UIColor(hex: 0xF59E0B))
        case .plateReader: return ("video.fill", UIColor(hex: 0x8B5CF6))
        case .shoulderCar: return ("car.side.fill", UIColor(hex: 0xF59E0B))
        case .animal: return ("pawprint.fill", UIColor(hex: 0x16A36A))
        case .cyclist: return ("bicycle", UIColor(hex: 0x0D9488))
        case .roadFeature: return ("road.lanes", UIColor(hex: 0x64748B))
        case .help: return ("hand.raised.fill", UIColor(hex: 0x2586E8))
        case .mapChat: return ("bubble.left.and.bubble.right.fill", UIColor(hex: 0x0D9488))
        case .unknown: return ("road.lanes", UIColor(hex: 0x64748B))
        }
    }

    static func normalize(type rawType: String, subtype rawSubtype: String, cameraKind: RoadCamera.Kind? = nil) -> RoadEventVisual {
        if let cameraKind {
            switch cameraKind {
            case .plate: return .plateReader
            case .redLight: return .redLightCamera
            case .combined: return .combinedCamera
            case .speed, .average, .dummy, .mobilePhone, .busLane, .seatBelt, .watch: return .speedCamera
            }
        }
        let type = rawType.uppercased()
            .replacingOccurrences(of: "Ä", with: "AE")
            .replacingOccurrences(of: "Ö", with: "OE")
            .replacingOccurrences(of: "Ü", with: "UE")
            .replacingOccurrences(of: "ß", with: "SS")
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")
        let subtype = rawSubtype.uppercased()
            .replacingOccurrences(of: "Ä", with: "AE")
            .replacingOccurrences(of: "Ö", with: "OE")
            .replacingOccurrences(of: "Ü", with: "UE")
            .replacingOccurrences(of: "ß", with: "SS")
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")
        let value = type + "_" + subtype

        // Patrols/mobile controls must win before the generic CAMERA test.
        if value.contains("POLICE_WITH_MOBILE_CAMERA") || value.contains("POLICE_MOBILE_CAMERA")
            || value.contains("KONTROLLE") || value.contains("POLICE") || value.contains("POLICEMAN")
            || value.contains("ENFORCEMENT") { return .police }
        if value.contains("PLATE_READER") || value.contains("ALPR") || value.contains("LPR") { return .plateReader }
        if value.contains("SPEED_RED_LIGHT") || value.contains("RED_LIGHT_AND_SPEED") { return .combinedCamera }
        if value.contains("RED_LIGHT") || value.contains("TRAFFIC_LIGHT_CAMERA") { return .redLightCamera }
        if value.contains("AVERAGE_SPEED") || value.contains("SECTION_CONTROL") || value.contains("SPEED_CAMERA")
            || value.contains("FIXED_SPEED_CAMERA") || value == "CAMERA_CAMERA" { return .speedCamera }
        if value.contains("ACCIDENT_BLACKSPOT") || value.contains("UNFALLSCHWERPUNKT") { return .accidentHotspot }
        if value.contains("ACCIDENT") || value.contains("UNFALL") || value.contains("CRASH") || value.contains("COLLISION") { return .accident }
        if value.contains("JAM") || value.contains("CONGEST") || value.contains("QUEUE") || value.contains("STAU")
            || value.contains("STOCKENDER_VERKEHR") { return .jam }
        if value.contains("LANE_CLOSED") || value.contains("GESPERrTE_SPUR") || value.contains("GESPERrTE_SPUR".uppercased()) { return .laneClosed }
        if value.contains("CLOSED") || value.contains("CLOSURE") || value.contains("BLOCKED") || value.contains("SPERRUNG") { return .closure }
        if value.contains("CONSTRUCTION") || value.contains("ROADWORK") || value.contains("WORKS") || value.contains("BAUSTELLE") { return .roadworks }
        if value.contains("SHOULDER_CAR") || value.contains("CAR_STOPPED") || value.contains("FAHRZEUG_AM_STRASSENRAND")
            || value.contains("FAHRZEUG_AM_STRASSENRAND") { return .shoulderCar }
        if value.contains("WEATHER") || value.contains("FOG") || value.contains("RAIN") || value.contains("SNOW")
            || value.contains("ICE") || value.contains("FLOOD") || value.contains("SCHLECHTES_WETTER") { return .weather }
        if value.contains("ANIMAL") || value.contains("TIER") || value.contains("ROAD_KILL") { return .animal }
        if value.contains("CYCLIST") || value.contains("BIKE") || value.contains("RADFAHRER") { return .cyclist }
        if value.contains("ROAD_FEATURE") || value.contains("ROAD_PROPERTY") || value.contains("STRASSENEIGENSCHAFT") { return .roadFeature }
        if value.contains("WAZER_NEEDS_HELP") || value.contains("WAZER_HELP") || value.contains("BRAUCHT_HILFE") { return .help }
        if value.contains("MAP_CHAT") || value.contains("KARTEN_CHAT") { return .mapChat }
        if value.contains("HAZARD") || value.contains("GEFAHR") || value.contains("OBJECT") || value.contains("POT_HOLE")
            || value.contains("STOPPED") || value.contains("OBSTACLE") { return .hazard }
        switch type {
        case "POLICE", "POLICEMAN": return .police
        case "ACCIDENT": return .accident
        case "JAM": return .jam
        case "CONSTRUCTION", "ROADWORKS": return .roadworks
        case "ROAD_CLOSED", "CLOSURE": return .closure
        case "WEATHERHAZARD", "WEATHER": return .weather
        case "HAZARD": return .hazard
        default: return .unknown
        }
    }
}
/** The images Vela's map layers draw: category pins, the red picked pin, the puck, route bubbles. */
enum MapIcons {
    struct Kind {
        let name: String
        let symbol: String
        let color: UInt32
        let words: [String]
    }

    static let kinds: [Kind] = [
        Kind(name: "cat-coffee", symbol: "cup.and.saucer.fill", color: 0xE8710A, words: ["coffee", "cafe", "café", "bakery", "tea", "donut"]),
        Kind(name: "cat-food", symbol: "fork.knife", color: 0xE8453C, words: ["restaurant", "food", "pizza", "sushi", "burger", "grill", "bar", "pub", "diner", "taco", "bistro", "steak", "ramen", "noodle", "kitchen", "eatery", "sandwich", "chicken"]),
        Kind(name: "cat-gas", symbol: "fuelpump.fill", color: 0x1A73E8, words: ["gas", "fuel", "petrol", "charging"]),
        Kind(name: "cat-shop", symbol: "cart.fill", color: 0x1A73E8, words: ["grocery", "supermarket", "store", "shop", "market", "mall", "pharmacy", "drugstore"]),
        Kind(name: "cat-hotel", symbol: "bed.double.fill", color: 0xD01884, words: ["hotel", "motel", "inn", "lodging", "hostel", "resort"]),
        Kind(name: "cat-park", symbol: "leaf.fill", color: 0x188038, words: ["park", "garden", "trail", "playground", "beach"]),
        Kind(name: "cat-health", symbol: "cross.case.fill", color: 0xC5221F, words: ["hospital", "clinic", "doctor", "dentist", "medical", "urgent"]),
        Kind(name: "cat-transit", symbol: "tram.fill", color: 0x12B5A5, words: ["station", "bus", "subway", "metro", "train", "airport"]),
        Kind(name: "cat-money", symbol: "banknote.fill", color: 0x5F6368, words: ["atm", "bank"]),
        Kind(name: "cat-parking", symbol: "parkingsign", color: 0x1A73E8, words: ["parking", "garage"]),
    ]

    static func iconName(for p: Place) -> String {
        let c = (p.category ?? "").lowercased()
        return kinds.first { k in k.words.contains { c.contains($0) } }?.name ?? "cat-default"
    }

    private static var cache: [String: UIImage] = [:]

    /** The picture for an icon name used by the map layers (category pins, cameras, Waze badges, the car…). */
    static func image(_ name: String, dark: Bool) -> UIImage? {
        let key = name == "puck" ? "puck-\(dark)" : name
        if let hit = cache[key] { return hit }
        let img: UIImage?
        if name.hasPrefix("event-"), let type = RoadEventVisual(rawValue: String(name.dropFirst(6))) { img = colorVisionEvent(type) }
        else         if name == "camera-plate-reader" || name == "cam-plate" { img = plateCamera() }
        else if let asset = UIImage(named: name) { img = asset.withRenderingMode(.alwaysOriginal) }
        else if let k = kinds.first(where: { $0.name == name }) {
            img = dot(k.symbol, UIColor(hex: k.color))
        } else if name.hasPrefix("waze-"), let k = WazeAlert.Kind(rawValue: String(name.dropFirst(5))) {
            img = waze(k)
        } else {
            switch name {
            case "cat-default": img = dot("mappin", UIColor(hex: 0xE8453C))
            case "pin-selected": img = selectedPin()
            case "pin-origin": img = originDot()
            case "puck": img = puck(dark: dark)
            case "cam-speed", "camera-speed": img = speedCamera()
            case "cam-redlight", "camera-red-light": img = redLightCamera()
            case "camera-average-speed": img = speedCamera()
            case "camera-speed-red-light": img = redLightCamera()
            case "camera-dummy": img = watchCamera()
            case "camera-mobile-phone": img = speedCamera()
            case "camera-bus-lane": img = speedCamera()
            case "camera-seat-belt": img = speedCamera()
            case "camera-plate-reader", "cam-plate": img = plateCamera()
            case "camera-monitoring", "cam-watch": img = watchCamera()
            case "traffic-light": img = trafficLight()
            case "turn-head": img = turnHead()
            case "fuel": img = dot("fuelpump.fill", UIColor(hex: 0x2563EB))
            case "fuel-best": img = dot("fuelpump.fill", UIColor(hex: 0x16A34A))
            case "road-works": img = waze(.roadworks)
            case "road-closure": img = noEntrySign()
            case "road-warning": img = warningSign()
            case "waze-car-shoulder": img = carShoulderBadge()
            case "waze-lane-closed": img = laneClosedBadge()
            case "pin-stop": img = dot("smallcircle.filled.circle", UIColor(hex: 0x5F6368))
            case "mine-home": img = dot("house.fill", UIColor(hex: 0x1A73E8))
            case "mine-work": img = dot("briefcase.fill", UIColor(hex: 0x8D6E63))
            case "mine-parking": img = dot("parkingsign", UIColor(hex: 0x1967D2))
            case "mine-saved": img = dot("bookmark.fill", UIColor(hex: 0x0F9D58))
            default: img = nil
            }
        }
        if let img { cache[key] = img }
        return img
    }

    /** The head of the turn arrow drawn on the road: chunky white with a dark red edge and a soft shadow, pointing up. */
    static func turnHead() -> UIImage {
        let size = CGSize(width: 40, height: 40)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 20, y: 5))
            p.addLine(to: CGPoint(x: 35, y: 34))
            p.addLine(to: CGPoint(x: 5, y: 34))
            p.close()
            p.lineJoinStyle = .round
            ctx.cgContext.setShadow(offset: CGSize(width: 0, height: 2), blur: 3, color: UIColor.black.withAlphaComponent(0.4).cgColor)
            UIColor(hex: 0x4FB3FF).setStroke()
            p.lineWidth = 7
            p.stroke()
            ctx.cgContext.setShadow(offset: .zero, blur: 0, color: nil)
            UIColor.white.setFill()
            UIColor.white.setStroke()
            p.lineWidth = 2.5
            p.fill()
            p.stroke()
        }
    }

    /// Waze-style combined speed + red-light camera badge, sampled from the user's exact reference screenshot.
    /// Keep the camera tile and three-light signal as one asset so map pins and detail cards match.
    private static let wazeCombinedCamera: UIImage? = {
        let encoded = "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"
        // The source atlas is high-resolution; render it at 3x so the map footprint stays compact.
        guard let data = Data(base64Encoded: encoded), let image = UIImage(data: data, scale: 3.0) else { return nil }
        return image.withRenderingMode(.alwaysOriginal)
    }()

    static func speedCamera() -> UIImage {
        kiteMarker(color: UIColor(hex: 0xFF9F1C), symbol: "camera.fill")
    }

    static func redLightCamera() -> UIImage {
        kiteMarker(color: UIColor(hex: 0xFF9F1C), symbol: "trafficlight.fill")
    }

    private static func cameraWithTrafficLight(cameraColor: UIColor) -> UIImage {
        let size = CGSize(width: 42, height: 34)
        return UIGraphicsImageRenderer(size: size).image { _ in
            cameraColor.setFill()
            UIBezierPath(roundedRect: CGRect(x: 0.8, y: 7.0, width: 24.0, height: 21.0), cornerRadius: 5.0).fill()
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(x: 5.0, y: 12.0, width: 15.0, height: 10.0), cornerRadius: 2.0).fill()
            UIBezierPath(roundedRect: CGRect(x: 9.0, y: 8.8, width: 7.0, height: 3.8), cornerRadius: 1.2).fill()
            cameraColor.setFill()
            UIBezierPath(ovalIn: CGRect(x: 9.8, y: 13.4, width: 5.5, height: 5.5)).fill()
            UIColor(hex: 0x18232D).setFill()
            UIBezierPath(roundedRect: CGRect(x: 27.0, y: 1.0, width: 14.0, height: 31.0), cornerRadius: 4.0).fill()
            for (index, color) in [0xFF453A, 0xFFB020, 0x34C759].enumerated() {
                UIColor(hex: UInt32(color)).setFill()
                UIBezierPath(ovalIn: CGRect(x: 30.5, y: 4.0 + CGFloat(index) * 9.0, width: 7.0, height: 7.0)).fill()
            }
        }
    }

    /// Compact fixed-camera marker: no white outer frame, just a small camera glyph.
    private static func compactCamera(_ color: UIColor) -> UIImage {
        kiteMarker(color: color, symbol: "video.fill")
    }

    /// Blue tile with a white shield, the mark Apple puts on a reported camera or police.
    static func roadShield() -> UIImage {
        kiteMarker(color: UIColor(hex: 0x398BFF), symbol: "shield.fill")
    }

    /** A small traffic light, like Waze's: a dark upright box with red, amber and green lamps. */
    static func trafficLight() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 12, height: 25.5)).image { ctx in
            // Drawn in the old 14x30 space, shrunk to fit: same look, smaller on the map.
            ctx.cgContext.scaleBy(x: 12.0 / 14.0, y: 12.0 / 14.0)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 14, height: 30), cornerRadius: 5).fill()
            UIColor(hex: 0x263238).setFill()
            UIBezierPath(roundedRect: CGRect(x: 1.5, y: 1.5, width: 11, height: 27), cornerRadius: 4).fill()
            for (i, c) in [0xFF3B30, 0xFFB300, 0x34C759].enumerated() {
                UIColor(hex: UInt32(c)).setFill()
                UIBezierPath(ovalIn: CGRect(x: 3.5, y: 3.5 + CGFloat(i) * 8, width: 7, height: 7)).fill()
            }
        }
    }

    /**
     * Compact ALPR marker: the CCTV camera-on-bracket glyph from the user's reference,
     * reduced to the same map-pin footprint as the police marker. The purple tile stays
     * small; only the white camera silhouette is drawn inside it.
     */
    static func plateCamera() -> UIImage {
        kiteMarker(color: UIColor(hex: 0xB28AE8), symbol: "camera.metering.center")
    }

    /** A plain town camera: slate badge, small so a street of them stays readable. */
    static func watchCamera() -> UIImage { compactCamera(UIColor(hex: 0x475569)) }

    /// The one canonical resolver used by map annotations, cards and alerts.
    static func eventVisual(type: String, subtype: String = "", cameraKind: RoadCamera.Kind? = nil) -> RoadEventVisual {
        RoadEventVisual.normalize(type: type, subtype: subtype, cameraKind: cameraKind)
    }

    static func eventIconName(type: String, subtype: String = "", cameraKind: RoadCamera.Kind? = nil) -> String {
        "event-\(eventVisual(type: type, subtype: subtype, cameraKind: cameraKind).rawValue)"
    }

    static func eventIconName(for alert: WazeAlert) -> String {
        eventIconName(type: alert.sourceType ?? alert.kind.rawValue, subtype: alert.subtype, cameraKind: alert.cameraKind)
    }

    static func eventImage(for alert: WazeAlert) -> UIImage {
        image(eventIconName(for: alert), dark: true) ?? colorVisionEvent(.unknown)
    }

    static func cameraIconName(_ kind: RoadCamera.Kind) -> String {
        eventIconName(type: "CAMERA", subtype: kind.rawValue, cameraKind: kind)
    }

    /** Same normalized asset for the map, reports and alert cards. */
    static func wazeIconName(_ alert: WazeAlert) -> String {
        eventIconName(for: alert)
    }

    static func eventColor(for alert: WazeAlert) -> UIColor {
        eventVisual(type: alert.sourceType ?? alert.kind.rawValue, subtype: alert.subtype, cameraKind: alert.cameraKind).spec.color
    }
    static func roadEventIconName(_ kind: RoadEvent.Kind, delayMinutes: Int?) -> String {
        let visual: RoadEventVisual
        switch kind {
        case .roadworks: visual = .roadworks
        case .closure: visual = .closure
        case .warning: visual = (delayMinutes ?? 0) > 0 ? .jam : .hazard
        }
        return "event-\(visual.rawValue)"
    }

    /// Flat Color Vision symbols: no generic tile, heavy ring or map-pin frame.
    private static func colorVisionEvent(_ type: RoadEventVisual) -> UIImage {
        let size = CGSize(width: 34, height: 34)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let g = ctx.cgContext
            g.setAllowsAntialiasing(true)
            g.setShouldAntialias(true)
            let c = type.spec.color
            func symbol(_ name: String, _ rect: CGRect, _ color: UIColor) {
                if UIImage(systemName: name) != nil { draw(name, in: rect, color: color) }
                else { draw("road.lanes", in: rect, color: UIColor(hex: 0x64748B)) }
            }
            func shield() {
                let p = UIBezierPath()
                p.move(to: CGPoint(x: 17, y: 2)); p.addLine(to: CGPoint(x: 29, y: 7))
                p.addLine(to: CGPoint(x: 27, y: 22)); p.addLine(to: CGPoint(x: 17, y: 32))
                p.addLine(to: CGPoint(x: 7, y: 22)); p.addLine(to: CGPoint(x: 5, y: 7)); p.close()
                c.setFill(); p.fill()
                symbol("star.fill", CGRect(x: 10, y: 10, width: 14, height: 14), .white)
            }
            func camera(_ color: UIColor, at origin: CGPoint, scale: CGFloat = 1) {
                let r = CGRect(x: origin.x, y: origin.y, width: 25 * scale, height: 18 * scale)
                color.setFill()
                UIBezierPath(roundedRect: r, cornerRadius: 4 * scale).fill()
                UIColor.white.setFill()
                UIBezierPath(roundedRect: CGRect(x: r.minX + 4 * scale, y: r.minY + 4 * scale, width: 15 * scale, height: 10 * scale), cornerRadius: 2 * scale).fill()
                UIColor(hex: 0x263238).setFill()
                UIBezierPath(ovalIn: CGRect(x: r.minX + 8.5 * scale, y: r.minY + 5.5 * scale, width: 6 * scale, height: 6 * scale)).fill()
                color.setFill()
                UIBezierPath(roundedRect: CGRect(x: r.minX + 8 * scale, y: r.maxY - 1 * scale, width: 9 * scale, height: 4 * scale), cornerRadius: 1.5 * scale).fill()
            }
            func trafficLight() {
                let body = CGRect(x: 9, y: 2, width: 16, height: 30)
                UIColor(hex: 0x263238).setFill()
                UIBezierPath(roundedRect: body, cornerRadius: 4).fill()
                for (i, hex) in [0xFF453A, 0xFFB020, 0x34C759].enumerated() {
                    UIColor(hex: UInt32(hex)).setFill()
                    UIBezierPath(ovalIn: CGRect(x: 13, y: 5 + CGFloat(i) * 9, width: 8, height: 8)).fill()
                }
            }
            switch type {
            case .police:
                shield()
            case .accident:
                symbol("car.2.fill", CGRect(x: 1, y: 7, width: 32, height: 22), c)
            case .jam:
                symbol("car.2.fill", CGRect(x: 1, y: 7, width: 32, height: 22), c)
            case .roadworks:
                let cone = UIBezierPath()
                cone.move(to: CGPoint(x: 17, y: 2)); cone.addLine(to: CGPoint(x: 31, y: 30))
                cone.addLine(to: CGPoint(x: 3, y: 30)); cone.close()
                c.setFill(); cone.fill()
                UIColor.white.setStroke()
                let stripe = UIBezierPath(); stripe.move(to: CGPoint(x: 10, y: 21)); stripe.addLine(to: CGPoint(x: 24, y: 21))
                stripe.lineWidth = 3; stripe.stroke()
                UIColor(hex: 0x263238).setFill()
                UIBezierPath(roundedRect: CGRect(x: 2, y: 29, width: 30, height: 3), cornerRadius: 1.5).fill()
            case .closure:
                UIColor(hex: 0xE53945).setFill()
                UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 28, height: 28)).fill()
                UIColor.white.setFill()
                UIBezierPath(roundedRect: CGRect(x: 8, y: 14, width: 18, height: 6), cornerRadius: 2).fill()
            case .laneClosed:
                symbol("road.lanes", CGRect(x: 2, y: 2, width: 30, height: 30), UIColor(hex: 0x64748B))
                UIColor(hex: 0xE53945).setStroke()
                let bar = UIBezierPath(); bar.move(to: CGPoint(x: 4, y: 17)); bar.addLine(to: CGPoint(x: 30, y: 17))
                bar.lineWidth = 4; bar.lineCapStyle = .round; bar.stroke()
            case .hazard, .accidentHotspot:
                let tri = UIBezierPath()
                tri.move(to: CGPoint(x: 17, y: 2)); tri.addLine(to: CGPoint(x: 32, y: 30))
                tri.addLine(to: CGPoint(x: 2, y: 30)); tri.close()
                c.setFill(); tri.fill()
                symbol("exclamationmark", CGRect(x: 12, y: 10, width: 10, height: 15), UIColor.white)
            case .weather:
                symbol("cloud.rain.fill", CGRect(x: 1, y: 3, width: 32, height: 28), c)
            case .speedCamera:
                camera(UIColor(hex: 0xF59E0B), at: CGPoint(x: 4, y: 9))
            case .redLightCamera:
                trafficLight()
            case .combinedCamera:
                camera(UIColor(hex: 0xF59E0B), at: CGPoint(x: 0, y: 10), scale: 0.78)
                let body = CGRect(x: 23, y: 2, width: 10, height: 23)
                UIColor(hex: 0x263238).setFill(); UIBezierPath(roundedRect: body, cornerRadius: 3).fill()
                for (i, hex) in [0xFF453A, 0xFFB020, 0x34C759].enumerated() {
                    UIColor(hex: UInt32(hex)).setFill()
                    UIBezierPath(ovalIn: CGRect(x: 25, y: 4 + CGFloat(i) * 6, width: 6, height: 6)).fill()
                }
            case .plateReader:
                UIColor(hex: 0x8B5CF6).setFill()
                UIBezierPath(roundedRect: CGRect(x: 2, y: 5, width: 30, height: 24), cornerRadius: 5).fill()
                camera(UIColor.white, at: CGPoint(x: 6, y: 10), scale: 0.86)
            case .shoulderCar:
                symbol("car.side.fill", CGRect(x: 1, y: 7, width: 32, height: 22), c)
            case .animal:
                symbol("pawprint.fill", CGRect(x: 4, y: 4, width: 26, height: 26), c)
            case .cyclist:
                symbol("bicycle", CGRect(x: 2, y: 2, width: 30, height: 30), c)
            case .roadFeature, .unknown:
                symbol("road.lanes", CGRect(x: 2, y: 2, width: 30, height: 30), UIColor(hex: 0x64748B))
            case .help:
                symbol("hand.raised.fill", CGRect(x: 4, y: 3, width: 26, height: 28), c)
            case .mapChat:
                symbol("bubble.left.and.bubble.right.fill", CGRect(x: 2, y: 4, width: 30, height: 26), c)
            }
        }
    }

    /** Red roadside badge with a side-on stopped car and a short shoulder marking. */
    private static func carShoulderBadge() -> UIImage {
        badge(UIColor(hex: 0xD93025)) { _ in
            draw("car.side.fill", in: CGRect(x: 8, y: 12, width: 30, height: 19), color: .white)
            let lane = UIBezierPath()
            lane.move(to: CGPoint(x: 9, y: 35))
            lane.addLine(to: CGPoint(x: 37, y: 35))
            lane.lineWidth = 2.2
            lane.lineCapStyle = .round
            UIColor.white.withAlphaComponent(0.88).setStroke()
            lane.stroke()
        }
    }

    /** Waze report badges, in Waze's own colors: blue police, red crashes, amber hazards… */
    /** A closed lane: lane markings crossed by a closure bar, not a generic warning triangle. */
    private static func laneClosedBadge() -> UIImage {
        badge(UIColor(hex: 0xD93025)) { _ in
            let road = UIBezierPath()
            road.move(to: CGPoint(x: 14, y: 10)); road.addLine(to: CGPoint(x: 14, y: 36))
            road.move(to: CGPoint(x: 32, y: 10)); road.addLine(to: CGPoint(x: 32, y: 36))
            road.lineWidth = 3
            road.lineCapStyle = .round
            UIColor.white.withAlphaComponent(0.95).setStroke()
            road.stroke()
            let barrier = UIBezierPath()
            barrier.move(to: CGPoint(x: 10, y: 23)); barrier.addLine(to: CGPoint(x: 36, y: 23))
            barrier.lineWidth = 5
            barrier.lineCapStyle = .round
            UIColor.white.setStroke()
            barrier.stroke()
        }
    }

    static func waze(_ k: WazeAlert.Kind) -> UIImage {
        let visual: RoadEventVisual
        switch k {
        case .police: visual = .police
        case .accident: visual = .accident
        case .hazard: visual = .hazard
        case .weather: visual = .weather
        case .roadworks: visual = .roadworks
        case .closure: visual = .closure
        case .jam: visual = .jam
        }
        return colorVisionEvent(visual)
    }

    static func wazeColor(_ k: WazeAlert.Kind) -> UIColor {
        switch k {
        case .police: return UIColor(hex: 0x1E88E5)
        case .accident, .jam: return UIColor(hex: 0xD93025)
        case .hazard: return UIColor(hex: 0xF29900)
        case .weather: return UIColor(hex: 0x00897B)
        case .roadworks: return UIColor(hex: 0xE8710A)
        case .closure: return UIColor(hex: 0xB71C1C)
        }
    }

    /**
     * Original compact road pin, inspired by Kite's visual language but drawn independently:
     * dark slim silhouette, colored ring, white centre and a crisp category glyph.
     */
    private static func kiteMarker(color: UIColor, symbol: String) -> UIImage {
        let size = CGSize(width: 22, height: 28)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let g = ctx.cgContext
            let center = CGPoint(x: 11, y: 10.5)
            let pin = UIBezierPath()
            pin.move(to: CGPoint(x: 5.1, y: 16.2))
            pin.addLine(to: CGPoint(x: 11, y: 27))
            pin.addLine(to: CGPoint(x: 16.9, y: 16.2))
            pin.addArc(withCenter: center, radius: 9.4, startAngle: .pi * 0.03, endAngle: .pi * 0.97, clockwise: false)
            pin.close()
            pin.usesEvenOddFillRule = false
            g.setShadow(offset: CGSize(width: 0, height: 0.8), blur: 1.5,
                        color: UIColor.black.withAlphaComponent(0.28).cgColor)
            UIColor(hex: 0x111B2A).setFill()
            pin.fill()
            g.setShadow(offset: .zero, blur: 0, color: nil)
            let outer = UIBezierPath(ovalIn: CGRect(x: 2.9, y: 2.4, width: 16.2, height: 16.2))
            color.setFill()
            outer.fill()
            let inner = UIBezierPath(ovalIn: CGRect(x: 5.0, y: 4.5, width: 12.0, height: 12.0))
            UIColor.white.setFill()
            inner.fill()
            draw(symbol, in: CGRect(x: 7.0, y: 6.5, width: 8.0, height: 8.0),
                 color: UIColor(hex: 0x142033))
        }
    }

    /** Lightweight Waze-style event badge: smaller colored tile, fine edge and soft shadow. */
    private static func badge(_ color: UIColor, glyph: (UIColor) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 18, height: 18)).image { ctx in
            let g = ctx.cgContext
            g.scaleBy(x: 18.0 / 46.0, y: 18.0 / 46.0)
            let tile = UIBezierPath(roundedRect: CGRect(x: 5, y: 5, width: 36, height: 36), cornerRadius: 12)
            g.setShadow(offset: CGSize(width: 0, height: 1.0), blur: 2.0,
                        color: UIColor.black.withAlphaComponent(0.24).cgColor)
            color.setFill()
            tile.fill()
            g.setShadow(offset: .zero, blur: 0, color: nil)
            UIColor.white.withAlphaComponent(0.72).setStroke()
            tile.lineWidth = 1.15
            tile.stroke()
            glyph(color)
        }
    }


    // MARK: Road signs (what the road shows, drawn small)

    /** A warning triangle with a red rim, like the one on the road. */
    private static func triangleSign(fill: UIColor, glyph: (CGRect) -> Void) -> UIImage {
        let size = CGSize(width: 20, height: 18.5)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            // Drawn in the old 26x24 space, shrunk to fit: same look, smaller on the map.
            ctx.cgContext.scaleBy(x: 20.0 / 26.0, y: 20.0 / 26.0)
            let g = ctx.cgContext
            let tri = UIBezierPath()
            tri.move(to: CGPoint(x: 13, y: 3))
            tri.addLine(to: CGPoint(x: 23, y: 20))
            tri.addLine(to: CGPoint(x: 3, y: 20))
            tri.close()
            tri.lineJoinStyle = .round
            g.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            UIColor(hex: 0xD32F2F).setStroke()
            tri.lineWidth = 2.4
            tri.stroke()
            g.setShadow(offset: .zero, blur: 0, color: nil)
            fill.setFill()
            tri.fill()
            UIColor(hex: 0xD32F2F).setStroke()
            tri.lineWidth = 1.7
            tri.stroke()
            glyph(CGRect(x: 8.5, y: 9.5, width: 9, height: 9))
        }
    }

    /** A traffic warning: the white triangle with the exclamation mark. */
    static func warningSign() -> UIImage {
        triangleSign(fill: .white) { r in draw("exclamationmark", in: r.insetBy(dx: 1.2, dy: 0), color: UIColor(hex: 0x1F1F1F)) }
    }

    /** A closed road: the red disc with the white bar. */
    static func noEntrySign() -> UIImage {
        let size = CGSize(width: 19, height: 19)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            // Drawn in the old 24x24 space, shrunk to fit: same look, smaller on the map.
            ctx.cgContext.scaleBy(x: 19.0 / 24.0, y: 19.0 / 24.0)
            let g = ctx.cgContext
            let disc = CGRect(x: 2, y: 2, width: 20, height: 20)
            g.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            UIColor(hex: 0xD32F2F).setFill()
            UIBezierPath(ovalIn: disc.insetBy(dx: 0.7, dy: 0.7)).fill()
            UIColor.white.withAlphaComponent(0.86).setStroke()
            let rim = UIBezierPath(ovalIn: disc.insetBy(dx: 0.7, dy: 0.7))
            rim.lineWidth = 0.8
            rim.stroke()
            g.setShadow(offset: .zero, blur: 0, color: nil)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(x: 6.5, y: 10, width: 11, height: 4), cornerRadius: 1).fill()
        }
    }

    private static func dot(_ symbol: String, _ color: UIColor) -> UIImage {
        let size = CGSize(width: 22, height: 22)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            ctx.cgContext.scaleBy(x: 22.0 / 28.0, y: 22.0 / 28.0)
            let r = CGRect(x: 0, y: 0, width: 28, height: 28).insetBy(dx: 1.5, dy: 1.5)
            color.setFill()
            UIColor.white.setStroke()
            let path = UIBezierPath(ovalIn: r)
            path.lineWidth = 2
            path.fill()
            path.stroke()
            draw(symbol, in: r.insetBy(dx: 6, dy: 6), color: .white)
        }
    }

    private static func draw(_ symbol: String, in r: CGRect, color: UIColor) {
        let cfg = UIImage.SymbolConfiguration(pointSize: r.height, weight: .semibold)
        guard let img = UIImage(systemName: symbol, withConfiguration: cfg)?.withTintColor(color, renderingMode: .alwaysOriginal) else { return }
        let s = img.size
        let scale = min(r.width / s.width, r.height / s.height)
        let w = s.width * scale, h = s.height * scale
        img.draw(in: CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
    }

    private static func selectedPin() -> UIImage {
        let size = CGSize(width: 34, height: 46)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let red = UIColor(hex: 0xEA4335)
            let head = CGRect(x: 2, y: 2, width: 30, height: 30)
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 17, y: 44))
            p.addCurve(to: CGPoint(x: 3.5, y: 23), controlPoint1: CGPoint(x: 13, y: 37), controlPoint2: CGPoint(x: 6, y: 29))
            p.addArc(withCenter: CGPoint(x: head.midX, y: head.midY), radius: 15, startAngle: .pi * 0.86, endAngle: .pi * 0.14, clockwise: true)
            p.addCurve(to: CGPoint(x: 17, y: 44), controlPoint1: CGPoint(x: 28, y: 29), controlPoint2: CGPoint(x: 21, y: 37))
            p.close()
            red.setFill()
            UIColor(hex: 0xA50E0E).setStroke()
            p.lineWidth = 1.5
            p.fill()
            p.stroke()
            UIColor(hex: 0x7A0B0B).setFill()
            UIBezierPath(ovalIn: CGRect(x: 12, y: 12, width: 10, height: 10)).fill()
        }
    }

    private static func originDot() -> UIImage {
        let size = CGSize(width: 22, height: 22)
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)).fill()
            UIColor(hex: 0x8FD3FF).setStroke()
            let ring = UIBezierPath(ovalIn: CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4))
            ring.lineWidth = 4
            ring.stroke()
        }
    }

    /**
     * The car while navigating, Waze-style in OnePlus Red: a chunky red arrow with a white rim and a
     * darker right half so it reads as raised, sitting on a disc with a red ring (navy at night,
     * white by day).
     */
    static func puck(dark: Bool) -> UIImage {
        let size = CGSize(width: 58, height: 58)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let g = ctx.cgContext
            g.scaleBy(x: 58.0 / 76.0, y: 58.0 / 76.0)
            let disc = UIBezierPath(ovalIn: CGRect(x: 6, y: 6, width: 64, height: 64))
            (dark ? UIColor(hex: 0x0F172A, alpha: 0.6) : UIColor(white: 1, alpha: 0.75)).setFill()
            disc.fill()
            UIColor(hex: 0x8FD3FF, alpha: 0.75).setStroke()
            disc.lineWidth = 2.5
            disc.stroke()
            let tip = CGPoint(x: 38, y: 13), left = CGPoint(x: 18, y: 60), right = CGPoint(x: 58, y: 60), notch = CGPoint(x: 38, y: 50)
            let outline = UIBezierPath()
            outline.move(to: tip); outline.addLine(to: right); outline.addLine(to: notch); outline.addLine(to: left); outline.close()
            outline.lineJoinStyle = .round
            g.setShadow(offset: CGSize(width: 0, height: 2), blur: 4, color: UIColor.black.withAlphaComponent(0.45).cgColor)
            UIColor.white.setStroke()
            outline.lineWidth = 5
            outline.stroke()
            g.setShadow(offset: .zero, blur: 0, color: nil)
            g.saveGState()
            outline.addClip()
            let space = CGColorSpaceCreateDeviceRGB()
            if let grad = CGGradient(colorsSpace: space, colors: [UIColor(hex: 0xBFE6FF).cgColor, UIColor(hex: 0x4FB3FF).cgColor] as CFArray, locations: [0, 1]) {
                g.drawLinearGradient(grad, start: tip, end: CGPoint(x: 52, y: 60), options: [])
            }
            // The right half a shade darker.
            UIColor(hex: 0x0F3A5C, alpha: 0.3).setFill()
            let shade = UIBezierPath()
            shade.move(to: tip); shade.addLine(to: right); shade.addLine(to: notch); shade.close()
            shade.fill()
            g.restoreGState()
        }
    }

}
