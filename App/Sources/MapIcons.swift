import UIKit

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
        if name == "camera-plate-reader" || name == "cam-plate" { img = plateCamera() }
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
        wazeCombinedCamera ?? cameraWithTrafficLight(cameraColor: UIColor(hex: 0x087F9B))
    }

    static func redLightCamera() -> UIImage {
        wazeCombinedCamera ?? cameraWithTrafficLight(cameraColor: UIColor(hex: 0x087F9B))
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
        let size = CGSize(width: 24, height: 24)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let disc = CGRect(origin: .zero, size: size).insetBy(dx: 0.7, dy: 0.7)
            color.setFill()
            UIBezierPath(ovalIn: disc).fill()

            // High-contrast CCTV glyph: large enough to read over streets, without a thick white frame.
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(x: 4.4, y: 8.0, width: 15.2, height: 10.0), cornerRadius: 2.1).fill()
            UIBezierPath(roundedRect: CGRect(x: 8.7, y: 5.7, width: 6.7, height: 3.3), cornerRadius: 1.0).fill()
            color.setFill()
            UIBezierPath(ovalIn: CGRect(x: 10.0, y: 10.3, width: 4.8, height: 4.8)).fill()
        }
    }

    /// Blue tile with a white shield, the mark Apple puts on a reported camera or police.
    static func roadShield() -> UIImage {
        // Compact blue police marker: thin edge, restrained shadow and no oversized white tile.
        let s: CGFloat = 22
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { ctx in
            let g = ctx.cgContext
            g.scaleBy(x: s / 30, y: s / 30)
            let rect = CGRect(x: 2, y: 2, width: 26, height: 26)
            let tile = UIBezierPath(roundedRect: rect, cornerRadius: 7)
            g.setShadow(offset: CGSize(width: 0, height: 0.8), blur: 1.6,
                        color: UIColor.black.withAlphaComponent(0.24).cgColor)
            UIColor(hex: 0x1A73E8).setFill()
            tile.fill()
            g.setShadow(offset: .zero, blur: 0, color: nil)
            UIColor.white.withAlphaComponent(0.82).setStroke()
            tile.lineWidth = 0.9
            tile.stroke()
            let x: CGFloat = 8.5, y: CGFloat = 6.5, w: CGFloat = 13, h: CGFloat = 16
            let sh = UIBezierPath()
            sh.move(to: CGPoint(x: x + w / 2, y: y))
            sh.addLine(to: CGPoint(x: x + w, y: y + 2.5))
            sh.addLine(to: CGPoint(x: x + w, y: y + h * 0.55))
            sh.addQuadCurve(to: CGPoint(x: x + w / 2, y: y + h), controlPoint: CGPoint(x: x + w - 1, y: y + h - 2))
            sh.addQuadCurve(to: CGPoint(x: x, y: y + h * 0.55), controlPoint: CGPoint(x: x + 1, y: y + h - 2))
            sh.addLine(to: CGPoint(x: x, y: y + 2.5))
            sh.close()
            UIColor.white.setFill()
            sh.fill()
        }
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
        let size = CGSize(width: 30, height: 30)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let g = ctx.cgContext
            let tile = CGRect(x: 1, y: 1, width: 28, height: 28)
            g.setShadow(offset: CGSize(width: 0, height: 1), blur: 2,
                        color: UIColor.black.withAlphaComponent(0.35).cgColor)
            UIColor(hex: 0x7B1FA2).setFill()
            UIBezierPath(roundedRect: tile, cornerRadius: 8).fill()
            g.setShadow(offset: .zero, blur: 0, color: nil)

            // Filled camera body and lens: remains recognizable when the map scales it down.
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(x: 6.5, y: 10, width: 15, height: 10), cornerRadius: 2.4).fill()
            let lens = UIBezierPath()
            lens.move(to: CGPoint(x: 20, y: 12))
            lens.addLine(to: CGPoint(x: 26.5, y: 9))
            lens.addLine(to: CGPoint(x: 26.5, y: 21))
            lens.addLine(to: CGPoint(x: 20, y: 18))
            lens.close()
            lens.fill()

            UIColor(hex: 0x7B1FA2).setFill()
            UIBezierPath(ovalIn: CGRect(x: 15, y: 12.5, width: 5, height: 5)).fill()

            // The downward support bracket is part of the reader symbol, not a generic camera.
            let mount = UIBezierPath()
            mount.move(to: CGPoint(x: 11, y: 20))
            mount.addLine(to: CGPoint(x: 9.5, y: 23.2))
            mount.addLine(to: CGPoint(x: 6.5, y: 24.2))
            mount.move(to: CGPoint(x: 6.5, y: 24.2))
            mount.addLine(to: CGPoint(x: 14, y: 24.2))
            mount.lineWidth = 2.4
            mount.lineCapStyle = .round
            mount.lineJoinStyle = .round
            UIColor.white.setStroke()
            mount.stroke()
        }
    }

    /** A plain town camera: slate badge, small so a street of them stays readable. */
    static func watchCamera() -> UIImage { compactCamera(UIColor(hex: 0x475569)) }

    /** One icon name for the map and report cards, including camera subtypes. */
    static func wazeIconName(_ alert: WazeAlert) -> String {
        let subtype = alert.subtype.uppercased()
        // Give fixed cameras their own Waze-style glyphs instead of disguising them as police reports.
        // Red-light cameras must visibly include the traffic signal; combined cameras include both.
        switch alert.cameraKind {
        case .plate: return "camera-plate-reader"
        case .redLight: return "cam-redlight"
        case .combined: return "camera-speed-red-light"
        case .average: return "camera-average-speed"
        case .speed: return "cam-speed"
        case .dummy: return "camera-dummy"
        case .mobilePhone: return "camera-mobile-phone"
        case .busLane: return "camera-bus-lane"
        case .seatBelt: return "camera-seat-belt"
        case .watch: return "camera-monitoring"
        case nil: break
        }
        if subtype == "HAZARD_ON_ROAD_LANE_CLOSED" { return "waze-lane-closed" }
        if subtype.contains("CAR_STOPPED") { return "waze-car-shoulder" }
        return "waze-\(alert.kind.rawValue)"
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
        switch k {
        case .closure: return noEntrySign()
        case .hazard: return warningSign()
        default: break
        }
        let symbol: String
        switch k {
        case .police: return roadShield()
        case .accident: symbol = "burst.fill"
        case .hazard: symbol = "exclamationmark.triangle.fill"
        case .weather: symbol = "cloud.fog.fill"
        case .roadworks: symbol = "wrench.and.screwdriver.fill"
        case .closure: symbol = "nosign"
        case .jam: symbol = "car.2.fill"
        }
        return badge(wazeColor(k)) { _ in
            draw(symbol, in: CGRect(x: 12, y: 12, width: 22, height: 22), color: .white)
        }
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
