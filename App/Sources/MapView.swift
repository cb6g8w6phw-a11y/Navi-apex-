import MapKit
import SwiftUI
import UIKit

// MARK: - Things drawn on the map

/** One pin, badge or the car: everything Kite puts on the map besides lines. */
final class KiteAnnotation: NSObject, MKAnnotation {
    enum Layer { case result, selected, mine, camera, signal, waze, roadEvent, fuel, bubble, puck, turnHead, chevron }

    @objc dynamic var coordinate: CLLocationCoordinate2D
    let layer: Layer
    let id: String
    var icon = ""
    var label = ""
    /** The icon's bottom tip sits on the spot (pins), instead of its middle. */
    var anchorBottom = false
    /** Cameras on your route are drawn bigger. */
    var big = false
    var opacity: Double = 1
    /** Degrees from north, for the car and the turn arrow's head. */
    var bearing: Double = 0
    var rank = 0
    var routeIndex = 0
    var routeSelected = false
    /// Fixed road cameras may cluster at city scale; Waze mobile-police reports never do.
    var clusterableCamera = false

    init(layer: Layer, id: String, coordinate: CLLocationCoordinate2D) {
        self.layer = layer
        self.id = id
        self.coordinate = coordinate
    }

    /** Which ones can be tapped. */
    var tappable: Bool {
        switch layer {
        case .result, .mine, .waze, .roadEvent, .camera, .fuel, .bubble: return true
        default: return false
        }
    }
}

final class KiteAnnotationView: MKAnnotationView {
    private let label = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        canShowCallout = false
        collisionMode = .none
        label.numberOfLines = 2
        label.textAlignment = .center
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(_ a: KiteAnnotation, dark: Bool, zoomLevel: Double) {
        layer.transform = CATransform3DIdentity
        transform = .identity
        isEnabled = a.tappable
        label.isHidden = true
        alpha = CGFloat(a.opacity)
        // Fixed cameras cluster only when they overlap at city scale; Waze mobile reports stay individual.
        clusteringIdentifier = a.clusterableCamera ? "navi-road-cameras" : nil
        collisionMode = a.clusterableCamera ? .circle : .none

        if a.layer == .bubble {
            image = Self.pill(a.label, selected: a.routeSelected)
            centerOffset = .zero
            zPriority = MKAnnotationViewZPriority(rawValue: 900)
            displayPriority = .required
            return
        }

        let img = MapIcons.image(a.icon, dark: dark)
        image = img
        let size = img?.size ?? .zero
        centerOffset = a.anchorBottom ? CGPoint(x: 0, y: -size.height / 2) : .zero
        displayPriority = a.clusterableCamera ? .defaultHigh : .required

        switch a.layer {
        case .puck: zPriority = .max
        case .turnHead: zPriority = MKAnnotationViewZPriority(rawValue: 800)
        case .chevron: zPriority = MKAnnotationViewZPriority(rawValue: 260)
        case .result, .selected: zPriority = MKAnnotationViewZPriority(rawValue: 600)
        case .mine: zPriority = MKAnnotationViewZPriority(rawValue: 500)
        case .waze: zPriority = MKAnnotationViewZPriority(rawValue: 400)
        case .camera:
            zPriority = MKAnnotationViewZPriority(rawValue: 300)
            displayPriority = .required
        case .roadEvent: zPriority = MKAnnotationViewZPriority(rawValue: 350)
        case .fuel: zPriority = MKAnnotationViewZPriority(rawValue: 420)
        default: zPriority = MKAnnotationViewZPriority(rawValue: 200)
        }
        if a.layer == .result { displayPriority = MKFeatureDisplayPriority(rawValue: Float(max(1, 999 - a.rank))) }
        applyZoomScale(zoomLevel)
        setPulse(nil)
        if a.layer == .roadEvent, a.big {
            let ring: UIColor = a.icon == "road-closure" ? UIColor(hex: 0xD32F2F) : UIColor(hex: 0xFFB300)
            setPulse(ring)
        } else if a.big, a.layer == .waze {
            setPulse(UIColor(hex: 0x1A73E8))
        }

        if !a.label.isEmpty, a.layer == .result || a.layer == .selected || a.layer == .mine || a.layer == .fuel {
            let text = dark ? UIColor(hex: 0xE8EAED) : UIColor(hex: 0x202124)
            let halo = dark ? UIColor(hex: 0x0B1526) : UIColor.white
            let size13 = a.layer == .selected ? 13.0 : (a.layer == .result ? 12.0 : 11.0)
            label.attributedText = NSAttributedString(string: a.label, attributes: [
                .font: UIFont.systemFont(ofSize: CGFloat(size13), weight: .bold),
                .foregroundColor: text,
                .strokeColor: halo,
                .strokeWidth: -4,
            ])
            label.textAlignment = a.layer == .result ? .left : .center
            let box = label.sizeThatFits(CGSize(width: 130, height: 60))
            if a.layer == .result {
                label.frame = CGRect(x: size.width + 3, y: (size.height - box.height) / 2, width: box.width, height: box.height)
            } else {
                label.frame = CGRect(x: (size.width - box.width) / 2, y: size.height + 1, width: box.width, height: box.height)
            }
            label.isHidden = false
        }
    }

    /** Keep road markers legible at every map zoom without rebuilding their images. */
    func applyZoomScale(_ zoomLevel: Double) {
        guard let a = annotation as? KiteAnnotation else { return }
        // Preserve the clustering policy while zooming; MapKit expands clusters naturally as the map closes in.
        clusteringIdentifier = a.clusterableCamera ? "navi-road-cameras" : nil
        collisionMode = a.clusterableCamera ? .circle : .none
        let base = CGFloat(min(1.08, max(0.72, 0.76 + (zoomLevel - 10) * 0.035)))
        let scale: CGFloat
        switch a.layer {
        case .camera:
            scale = base
        case .waze where a.icon.hasPrefix("cam-"):
            scale = base
        case .waze where a.big:
            scale = min(1.22, max(0.94, 0.96 + (zoomLevel - 10) * 0.032))
        case .signal, .roadEvent:
            scale = base
        default:
            scale = 1
        }
        let emphasis: CGFloat = ((a.layer == .roadEvent || a.layer == .fuel) && a.big) ? 1.12 : 1
        transform = CGAffineTransform(scaleX: scale * emphasis, y: scale * emphasis)
    }

    /** A sign that appears: it pops up with a bounce, and the ones on your route send out a ring. */
    func popIn(strong: Bool) {
        let final = transform
        let target = alpha
        if strong {
            transform = final.scaledBy(x: 0.15, y: 0.15)
            alpha = 0
            UIView.animate(withDuration: 0.34, delay: 0, usingSpringWithDamping: 0.76, initialSpringVelocity: 0.95,
                           options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.transform = final
                self.alpha = target
            }
        } else {
            transform = final.scaledBy(x: 0.6, y: 0.6)
            alpha = 0
            UIView.animate(withDuration: 0.18, delay: 0, options: [.allowUserInteraction, .curveEaseOut]) {
                self.transform = final
                self.alpha = target
            }
        }
    }

    private var pulseLayer: CAShapeLayer?

    /** A ring that grows and fades, over and over: this one is on your route. */
    func setPulse(_ color: UIColor?) {
        pulseLayer?.removeFromSuperlayer()
        pulseLayer = nil
        guard let color else { return }
        let side = max(bounds.width, bounds.height, 24)
        let ring = CAShapeLayer()
        ring.frame = CGRect(x: (bounds.width - side) / 2, y: (bounds.height - side) / 2, width: side, height: side)
        ring.path = UIBezierPath(ovalIn: ring.bounds.insetBy(dx: 2, dy: 2)).cgPath
        ring.fillColor = UIColor.clear.cgColor
        ring.strokeColor = color.cgColor
        ring.lineWidth = 2.5
        ring.opacity = 0
        layer.insertSublayer(ring, at: 0)
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.8
        grow.toValue = 2.1
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.85
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = 1.6
        group.repeatCount = .infinity
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        ring.add(group, forKey: "pulse")
        pulseLayer = ring
    }

    /** Turns the car and the arrow head to face their bearing on the map, and tips the car flat onto the road. */
    func applyRotation(in map: MKMapView) {
        guard let a = annotation as? KiteAnnotation else { return }
        let rel = CGFloat((a.bearing - map.camera.heading) * .pi / 180)
        switch a.layer {
        case .puck:
            var t = CATransform3DIdentity
            t.m34 = -1.0 / 700
            t = CATransform3DRotate(t, CGFloat(map.camera.pitch * .pi / 180) * 0.9, 1, 0, 0)
            t = CATransform3DRotate(t, rel, 0, 0, 1)
            layer.transform = t
        case .turnHead, .chevron:
            transform = CGAffineTransform(rotationAngle: rel)
        default:
            break
        }
    }

    /** A route's trip time in a pill: teal when it's the picked route, white when it's another. */
    private static func pill(_ text: String, selected: Bool) -> UIImage {
        let color = selected ? UIColor.white : UIColor(hex: 0x202124)
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: color]
        let ts = (text as NSString).size(withAttributes: attrs)
        let size = CGSize(width: ceil(ts.width) + 16, height: ceil(ts.height) + 8)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: rect.height / 2)
            (selected ? UIColor(hex: 0x4FB3FF) : UIColor.white).setFill()
            (selected ? UIColor.white : UIColor(hex: 0xBDC1C6)).setStroke()
            path.lineWidth = 1.5
            path.fill()
            path.stroke()
            (text as NSString).draw(at: CGPoint(x: (size.width - ts.width) / 2, y: (size.height - ts.height) / 2), withAttributes: attrs)
        }
    }
}

// MARK: - Lines and the police glow

struct LineStyle {
    var color: UIColor
    var width: CGFloat
    var alpha: CGFloat = 1
    var dash: [NSNumber]?
    var gradient: [UIColor]?
    /** When set, the line is this many times as wide as a road drawn at the current zoom (1 = exactly road width). */
    var relative: CGFloat?
}

/** How wide a road looks on screen at this zoom, in points: its real width (about 8 m), but never thinner than a visible line. */
func roadWidthOnScreen(zoomScale: MKZoomScale, latitude: Double) -> CGFloat {
    let physical = 7.0 * MKMapPointsPerMeterAtLatitude(latitude) * Double(zoomScale)
    let z = log2(Double(zoomScale) * 1_048_576)
    let floorPoints = 2.4 + 2.0 * min(max((z - 9) / 6, 0), 1)
    return CGFloat(min(max(physical, floorPoints), 30))
}

/** A route line that follows the width of the road under it, instead of a fixed width. */
final class RoadLineRenderer: MKPolylineRenderer {
    var relative: CGFloat = 1
    override func applyStrokeProperties(to context: CGContext, atZoomScale zoomScale: MKZoomScale) {
        super.applyStrokeProperties(to: context, atZoomScale: zoomScale)
        let w = max(roadWidthOnScreen(zoomScale: zoomScale, latitude: polyline.coordinate.latitude) * relative, 2)
        context.setLineWidth(w / zoomScale)
    }
}

final class RoadGradientRenderer: MKGradientPolylineRenderer {
    var relative: CGFloat = 1
    override func applyStrokeProperties(to context: CGContext, atZoomScale zoomScale: MKZoomScale) {
        super.applyStrokeProperties(to: context, atZoomScale: zoomScale)
        let w = max(roadWidthOnScreen(zoomScale: zoomScale, latitude: polyline.coordinate.latitude) * relative, 2)
        context.setLineWidth(w / zoomScale)
    }
}

typealias StyledLine = (line: MKPolyline, style: LineStyle)

/** The glow where police get reported: soft coloured blobs, drawn under the routes. */
final class HeatOverlay: NSObject, MKOverlay {
    let points: [MKMapPoint]
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: 0, longitude: 0) }
    var boundingMapRect: MKMapRect { MKMapRect.world }

    init(_ coords: [CLLocationCoordinate2D]) {
        points = coords.map { MKMapPoint($0) }
    }
}

final class HeatRenderer: MKOverlayRenderer {
    private static func radius(atZoom z: Double) -> Double {
        let stops: [(Double, Double)] = [(6, 14), (10, 26), (14, 48), (17, 70)]
        if z <= stops[0].0 { return stops[0].1 }
        for i in 1..<stops.count where z <= stops[i].0 {
            let (z0, r0) = stops[i - 1], (z1, r1) = stops[i]
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
        }
        return stops[stops.count - 1].1
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let heat = overlay as? HeatOverlay else { return }
        let zoom = log2(Double(zoomScale) * 1_048_576)
        let r = Self.radius(atZoom: zoom) / Double(zoomScale)
        let area = mapRect.insetBy(dx: -r, dy: -r)
        let colors = [
            UIColor(red: 213 / 255, green: 0, blue: 0, alpha: 0.55).cgColor,
            UIColor(red: 233 / 255, green: 30 / 255, blue: 99 / 255, alpha: 0.4).cgColor,
            UIColor(red: 124 / 255, green: 77 / 255, blue: 1, alpha: 0.25).cgColor,
            UIColor(red: 66 / 255, green: 133 / 255, blue: 244 / 255, alpha: 0).cgColor,
        ] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.35, 0.65, 1]) else { return }
        for p in heat.points where area.contains(p) {
            let c = point(for: p)
            context.drawRadialGradient(gradient, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(r), options: [])
        }
    }
}

// MARK: - The map

/** The full-screen map: Apple Maps, with Kite's own layers on top (result pins, routes with traffic,
 *  the navigation car, cameras, Waze reports, the police glow). */
struct VelaMapView: UIViewRepresentable {
    @ObservedObject var model: AppModel
    @ObservedObject var settings: AppSettings
    let dark: Bool

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        let c = context.coordinator
        map.delegate = c
        map.showsUserLocation = true
        // Your blue dot in Kite's teal, to match the route and the driving arrow.
        map.tintColor = UIColor(hex: 0x8FD3FF)
        map.showsCompass = false
        map.showsScale = false
        map.isPitchEnabled = true
        map.isRotateEnabled = true
        map.selectableMapFeatures = [.pointsOfInterest]
        map.overrideUserInterfaceStyle = dark ? .dark : .light
        map.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 40.7484, longitude: -73.9857),
                                        latitudinalMeters: 25_000, longitudinalMeters: 25_000)

        let tap = UITapGestureRecognizer(target: c, action: #selector(Coordinator.tapped(_:)))
        tap.delegate = c
        tap.cancelsTouchesInView = false
        let press = UILongPressGestureRecognizer(target: c, action: #selector(Coordinator.pressed(_:)))
        press.delegate = c
        // A long press must never also count as a tap, or the tap closes the pin it just dropped.
        tap.require(toFail: press)
        for r in (map.gestureRecognizers ?? []) + (map.subviews.first?.gestureRecognizers ?? []) {
            if let t = r as? UITapGestureRecognizer, t.numberOfTapsRequired == 2 { tap.require(toFail: t) }
        }
        map.addGestureRecognizer(press)
        map.addGestureRecognizer(tap)
        // While driving, the first touch that moves the map stops it following the car at once,
        // instead of the camera snapping back on the next frame.
        let pan = UIPanGestureRecognizer(target: c, action: #selector(Coordinator.userMoved(_:)))
        let pinch = UIPinchGestureRecognizer(target: c, action: #selector(Coordinator.userMoved(_:)))
        let twist = UIRotationGestureRecognizer(target: c, action: #selector(Coordinator.userMoved(_:)))
        for g in [pan, pinch, twist] as [UIGestureRecognizer] {
            g.delegate = c
            g.cancelsTouchesInView = false
            map.addGestureRecognizer(g)
        }

        c.dark = dark
        model.map = map
        // Reports found by the background sweep show on the heat map straight away.
        WazeHistory.shared.onChange = { [weak c, weak map] in if let c, let map { c.refreshDataLayers(map) } }
        RoadEvents.shared.onChange = { [weak c, weak map] in if let c, let map { c.refreshDataLayers(map) } }
        ClosureBoard.shared.onChange = { [weak c, weak map] in if let c, let map { c.refreshDataLayers(map) } }
        FuelPrices.shared.onChange = { [weak c, weak map] in if let c, let map { c.refreshDataLayers(map) } }
        CityAtlas.shared.onChange = { [weak c, weak map] in if let c, let map { c.refreshDataLayers(map) } }
        CityAtlas.shared.warm()
        // On a first launch, location is asked for after the welcome, not on top of it.
        if (settings.welcomed && !settings.needsWazeChoice) || DemoScript.active { model.location.start() }
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        if c.dark != dark {
            c.dark = dark
            c.repaint(map)
            c.lastUpdateKey = nil
        }
        let updateKey = c.updateKey(for: map)
        guard c.lastUpdateKey != updateKey else { return }
        c.lastUpdateKey = updateKey
        c.render(map)
        c.loadRouteCameras(map)
        c.loadCameras(map)
        c.loadWaze(map)
        c.loadRoadEvents(map)
        c.loadFuel(map)
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        let model: AppModel
        var dark = false
        private var movedToUser = false
        private var pinDroppedAt = Date.distantPast
        /** When the map itself last picked something (a place, a pin, a report), so the empty-map tap stays out of it. */
        private var lastPickAt = Date.distantPast

        private var lastResultsKey = ""
        private var lastRouteKey = ""
        private var lastBubbleKey = ""
        private var lastMineKey = ""
        private var lastCameraKey = ""
        private var lastSignalsKey = ""
        private var lastWazeKey = ""
        private var lastRoadKey = ""
        private var lastUserClosureKey = ""
        private var lastFuelKey = ""
        private var lastConfigKey = ""
        private var lastNavLayerRefreshAt = Date.distantPast
        private var lastNavViewportLoadAt = Date.distantPast
        private var lastIconZoomBucket = -1
        fileprivate var lastUpdateKey: Int?

        /** Which zoom-gated layers were showing, so zooming across a limit redraws them. */
        private var gates = [false, false, false, false]

        private var resultAnns: [KiteAnnotation] = []
        private var selectedAnns: [KiteAnnotation] = []
        private var mineAnns: [KiteAnnotation] = []
        private var cameraAnns: [KiteAnnotation] = []
        private var signalAnns: [KiteAnnotation] = []
        private var wazeAnns: [KiteAnnotation] = []
        private var roadAnns: [KiteAnnotation] = []
        private var userClosureAnns: [KiteAnnotation] = []
        private var fuelAnns: [KiteAnnotation] = []
        private var bubbleAnns: [KiteAnnotation] = []
        private var headAnns: [KiteAnnotation] = []
        private var chevronAnns: [KiteAnnotation] = []
        /// The coloured route is one overlay for the whole drive. Replacing it as the car moved
        /// made the stroke vanish and start again. Alternatives still live in `lockedLines`.
        private var lockedRouteId = ""
        private var lockedLines: [StyledLine] = []
        private var ribbon: RouteRibbon?
        private var roadNameOverlay: RoadNameOverlay?
        private var lastRoadNameKey = ""
        private var waveLink: CADisplayLink?
        private var wavePump: WavePump?

        private var heatOverlay: HeatOverlay?
        private var terrainOverlay: MKTileOverlay?
        private var radarOverlay: DWDRadarOverlay?
        private var cityOverlay: CityRingOverlay?
        private var zoneOverlay: CityRingOverlay?
        private var atlasRev = -1
        private var railLines: [StyledLine] = []
        private var routeLines: [StyledLine] = []
        private var trafficLines: [StyledLine] = []
        private var arrowLines: [StyledLine] = []
        private var lineStyles: [ObjectIdentifier: LineStyle] = [:]
        private var overlaysDirty = false
        private var wantedOverlays: Set<ObjectIdentifier> = []
        private var poppedSigns: Set<String> = []
        private var railShapes: [(points: [LatLng], color: UInt32)] = []

        /** Cameras fetched so far, and the 0.1° cells already asked for (cameras don't move). */
        private var cameras: [Int64: RoadCamera] = [:]
        private var routePreviewCameras: [Int64: RoadCamera] = [:]
        private var routeCameraRequestKey = ""
        private var routeCameraFetch: Task<Void, Never>?
        private var cameraCells: Set<String> = []
        private var cameraFetch: Task<Void, Never>?
        private var wazeCameraFetch: Task<Void, Never>?
        private var lastWazeCameraViewportKey = ""
        private var railFetch: Task<Void, Never>?
        /** Live Waze reports for the box last asked about, and when. */
        private var wazeAlerts: [WazeAlert] = []
        private var wazeBox: (s: Double, w: Double, n: Double, e: Double)?
        private var wazeAt = Date.distantPast
        private var wazeFetch: Task<Void, Never>?
        /** When Waze last didn't answer: wait a minute before asking again, rather than on every pan. */
        private var wazeFailedAt = Date.distantPast
        /** The box the drawn rail lines cover, so panning inside it asks nothing. */
        private var railBox: (s: Double, w: Double, n: Double, e: Double, z: Int)?

        init(model: AppModel) { self.model = model }

        func updateKey(for map: MKMapView) -> Int {
            var hasher = Hasher()
            hasher.combine(model.tab)
            hasher.combine(model.selected?.id)
            hasher.combine(model.results.map(\.id))
            hasher.combine(model.nav?.route.id)
            hasher.combine(model.nav?.currentRoad)
            hasher.combine(Int((model.nav?.progress?.alongMeters ?? 0) / 25))
            hasher.combine(model.directions?.route?.id)
            hasher.combine(model.directions?.current.map(\.id))
            hasher.combine(model.directions?.selected)
            hasher.combine(model.directions?.mode.rawValue)
            hasher.combine(model.directions?.transit)
            hasher.combine(model.directions != nil)
            hasher.combine(model.settings.defaultMode.rawValue)
            let settings = model.settings
            hasher.combine(settings.satellite)
            hasher.combine(settings.traffic)
            hasher.combine(settings.terrain)
            hasher.combine(settings.radarOn)
            hasher.combine(settings.transitLines)
            hasher.combine(settings.speedCameras)
            hasher.combine(settings.plateCameras)
            hasher.combine(settings.redLightCameras)
            hasher.combine(settings.averageSpeedCameras)
            hasher.combine(settings.dummyCameras)
            hasher.combine(settings.mobilePhoneCameras)
            hasher.combine(settings.busLaneCameras)
            hasher.combine(settings.seatBeltCameras)
            hasher.combine(settings.watchCameras)
            hasher.combine(settings.fuelOn)
            return hasher.finalize()
        }

        // MARK: Look

        func repaint(_ map: MKMapView) {
            map.overrideUserInterfaceStyle = dark ? .dark : .light
            lastResultsKey = ""; lastRouteKey = ""; lastMineKey = ""; lastCameraKey = ""; lastSignalsKey = ""; lastWazeKey = ""; lastRoadKey = ""; lastUserClosureKey = ""; lastFuelKey = ""
            lockedRouteId = ""
            for a in map.annotations {
                if let ka = a as? KiteAnnotation, let v = map.view(for: ka) as? KiteAnnotationView { v.configure(ka, dark: dark, zoomLevel: map.zoomLevel) }
            }
            rebuildRail()
        }

        /** One Apple map. Switching to walking or cycling must not rebuild it. */
        private func configure(_ map: MKMapView, navigating: Bool) {
            let s = model.settings
            let routePreview = model.directions != nil
            let key = "\(s.satellite)\(navigating)\(routePreview)\(s.traffic)"
            guard key != lastConfigKey else { return }
            lastConfigKey = key
            map.selectableMapFeatures = [.pointsOfInterest]
            // Native POI labels can collide with route ETA and selected-place labels.
            // Hide them while a route or place/result sheet is active; restore them on the idle map.
            let hasOverlay = routePreview || model.selected != nil || !model.results.isEmpty
                || model.fuelInfo != nil || model.wazeInfo != nil || model.roadInfo != nil
            let poi: MKPointOfInterestFilter = (navigating || hasOverlay) ? .excludingAll : .includingAll
            if s.satellite {
                let c = MKHybridMapConfiguration(elevationStyle: .realistic)
                c.showsTraffic = s.traffic && !navigating
                c.pointOfInterestFilter = poi
                map.preferredConfiguration = c
            } else {
                let c = MKStandardMapConfiguration(elevationStyle: .realistic, emphasisStyle: .default)
                c.showsTraffic = s.traffic && !navigating
                c.pointOfInterestFilter = poi
                map.preferredConfiguration = c
            }
        }

        static func surfaceMode(_ model: AppModel) -> TravelMode {
            if let n = model.nav { return n.route.mode }
            if let d = model.directions, !d.transit { return d.mode }
            return model.settings.defaultMode
        }

        // MARK: Render

        func render(_ map: MKMapView) {
            let s = model.settings
            let navigating = model.nav != nil
            // The navigation arrow replaces the blue dot.
            if map.showsUserLocation == navigating { map.showsUserLocation = !navigating }
            configure(map, navigating: navigating)

            let wantTerrain = s.terrain && !s.satellite && Self.surfaceMode(model) == .drive
            if wantTerrain != (terrainOverlay != nil) {
                if wantTerrain {
                    let t = MKTileOverlay(urlTemplate: "https://services.arcgisonline.com/ArcGIS/rest/services/Elevation/World_Hillshade/MapServer/tile/{z}/{y}/{x}")
                    t.canReplaceMapContent = false
                    t.maximumZ = 16
                    terrainOverlay = t
                } else {
                    terrainOverlay = nil
                }
                overlaysDirty = true
            }

            if s.radarOn != (radarOverlay != nil) {
                radarOverlay = s.radarOn ? DWDRadarOverlay() : nil
                overlaysDirty = true
            }

            let atlas = CityAtlas.shared
            if atlas.revision != atlasRev {
                atlasRev = atlas.revision
                cityOverlay = atlas.cityDrawing
                zoneOverlay = atlas.zoneDrawing
                overlaysDirty = true
            }

            let z = map.zoomLevel
            gates = [z >= 7, z >= 14, z >= 10, z >= 9]
            renderResults(map)
            renderRoutes(map)
            renderRoadName(map)
            renderCameras(map)
            renderSignals(map)
            renderWaze(map)
            renderRoadEvents(map)
            renderUserClosures(map)
            renderFuel(map)
            renderMine(map)
            let railWanted = s.transitLines && !navigating
            if railWanted == railLines.isEmpty && !railShapes.isEmpty { rebuildRail() }
            if s.transitLines { loadRail(map) }
            // MapKit can detach overlays while the representable changes state at navigation start.
            // Re-attach the active route ribbon if it ever disappears from the map.
            let activeRibbonMissing = ribbon.map { active in
                !map.overlays.contains { ObjectIdentifier($0 as AnyObject) == ObjectIdentifier(active) }
            } ?? false
            if overlaysDirty || activeRibbonMissing { syncOverlays(map) }
            ensureWave()
        }

        /** During a drive, update only viewport-dependent layers and never more than once per 5 seconds. */
        func refreshDataLayers(_ map: MKMapView) {
            guard model.nav != nil else {
                render(map)
                return
            }
            guard Date().timeIntervalSince(lastNavLayerRefreshAt) >= 5 else { return }
            lastNavLayerRefreshAt = Date()
            renderWaze(map)
            renderRoadEvents(map)
            renderUserClosures(map)
            renderFuel(map)
            let atlas = CityAtlas.shared
            if atlas.revision != atlasRev {
                atlasRev = atlas.revision
                cityOverlay = atlas.cityDrawing
                zoneOverlay = atlas.zoneDrawing
                overlaysDirty = true
            }
            if overlaysDirty { syncOverlays(map) }
        }

        private func replaceAnnotations(_ old: inout [KiteAnnotation], _ new: [KiteAnnotation], _ map: MKMapView) {
            if !old.isEmpty { map.removeAnnotations(old) }
            if !new.isEmpty { map.addAnnotations(new) }
            old = new
        }

        /** All lines and the glow, put on the map in the order they must be stacked. */
        private func syncOverlays(_ map: MKMapView) {
            overlaysDirty = false
            var ordered: [MKOverlay] = []
            var styles: [ObjectIdentifier: LineStyle] = [:]
            if let t = terrainOverlay { ordered.append(t) }
            if let r = radarOverlay { ordered.append(r) }
            if let h = heatOverlay { ordered.append(h) }
            if let c = cityOverlay { ordered.append(c) }
            if let z = zoneOverlay { ordered.append(z) }
            for item in railLines {
                styles[ObjectIdentifier(item.line)] = item.style
                ordered.append(item.line)
            }
            // Traffic-event strokes sit below the selected route.
            for item in trafficLines {
                styles[ObjectIdentifier(item.line)] = item.style
                ordered.append(item.line)
            }
            for item in routeLines {
                styles[ObjectIdentifier(item.line)] = item.style
                ordered.append(item.line)
            }
            // The animated ribbon is the sole selected-route overlay in preview and navigation.
            if let ribbon { ordered.append(ribbon) }
            if let roadNameOverlay { ordered.append(roadNameOverlay) }
            for item in arrowLines {
                styles[ObjectIdentifier(item.line)] = item.style
                ordered.append(item.line)
            }
            // Styles of lines that are still on the map for another moment must stay readable.
            for (k, v) in lineStyles where styles[k] == nil { styles[k] = v }
            lineStyles = styles

            let wanted = Set(ordered.map { ObjectIdentifier($0 as AnyObject) })
            let present = Set(map.overlays.map { ObjectIdentifier($0 as AnyObject) })
            // Bottom-up, so each new overlay lands just under the one that goes above it.
            var above: MKOverlay?
            for o in ordered.reversed() {
                if !present.contains(ObjectIdentifier(o as AnyObject)) {
                    if let a = above { map.insertOverlay(o, below: a) } else { map.addOverlay(o, level: .aboveRoads) }
                }
                above = o
            }
            wantedOverlays = wanted

            let stale = map.overlays.filter { !wanted.contains(ObjectIdentifier($0 as AnyObject)) }
            guard !stale.isEmpty else { return }
            // The new drawing needs a moment to appear; removing the old one at once left a gap.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self, weak map] in
                guard let self, let map else { return }
                let gone = stale.filter { !self.wantedOverlays.contains(ObjectIdentifier($0 as AnyObject)) }
                guard !gone.isEmpty else { return }
                map.removeOverlays(gone)
                for o in gone { self.lineStyles[ObjectIdentifier(o as AnyObject)] = nil }
            }
        }

        private func makeLine(_ pts: [LatLng], _ style: LineStyle) -> StyledLine? {
            guard pts.count >= 2 else { return nil }
            var coords = pts.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
            let line = MKPolyline(coordinates: &coords, count: coords.count)
            return (line, style)
        }

        private func coord(_ p: LatLng) -> CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: p.lat, longitude: p.lng) }

        /** Draw the current road name on the road geometry, following bends like Kite's RoadAhead. */
        private func renderRoadName(_ map: MKMapView) {
            guard let nav = model.nav, nav.following, !nav.arrived,
                  let road = nav.currentRoad,
                  let progress = nav.progress,
                  nav.route.polyline.count >= 2 else {
                lastRoadNameKey = ""
                if roadNameOverlay != nil {
                    roadNameOverlay = nil
                    overlaysDirty = true
                }
                return
            }

            // Refresh only after a meaningful movement; route geometry itself is immutable.
            let bucket = Int(progress.alongMeters / 25)
            let key = "\(nav.route.id.uuidString)|\(road)|\(bucket)"
            guard key != lastRoadNameKey else { return }
            lastRoadNameKey = key

            let line = nav.route.polyline
            let here = Geo.point(along: line, meters: progress.alongMeters)
            let back = Geo.point(along: line, meters: max(0, progress.alongMeters - 6))
            let ahead = Geo.point(along: line, meters: min(Geo.length(line), progress.alongMeters + 12))
            let heading = Geo.bearing(back, ahead)
            let available = max(0, progress.distanceToNext - 18)
            let path = KiteRoadAheadPath.path(lines: [line], here: here, heading: heading, from: 30, to: min(200, available))
            roadNameOverlay = path.map { RoadNameOverlay(name: road, path: $0) }
            overlaysDirty = true
        }

        private func renderMine(_ map: MKMapView) {
            let s = model.settings
            let hidden = model.nav != nil || model.directions != nil
            var items: [(Place, String, String)] = []
            if !hidden && gates[3] {
                if let h = s.home { items.append((h, "mine-home", "Home")) }
                if let w = s.work { items.append((w, "mine-work", "Work")) }
                if let p = s.parking { items.append((p, "mine-parking", "Parked car")) }
                for p in s.saved.prefix(200) where !items.contains(where: { $0.0.id == p.id }) { items.append((p, "mine-saved", p.name)) }
            }
            let sel = model.selected?.id
            let key = items.map { $0.0.id + $0.1 }.joined(separator: ",") + "|" + (sel ?? "")
            guard key != lastMineKey else { return }
            lastMineKey = key
            let anns: [KiteAnnotation] = items.compactMap { p, icon, label in
                guard p.id != sel else { return nil }
                let a = KiteAnnotation(layer: .mine, id: p.id, coordinate: coord(p.location))
                a.icon = icon
                a.label = label
                return a
            }
            replaceAnnotations(&mineAnns, anns, map)
        }

        private func renderCameras(_ map: MKMapView) {
            let s = model.settings
            let line = model.nav?.route.polyline ?? model.directions?.route?.polyline ?? []
            var all = cameras
            for camera in routePreviewCameras.values { all[camera.id] = camera }
            let cameraSignature = all.values.sorted { $0.id < $1.id }
                .map { "\($0.id):\($0.kind.rawValue)" }.joined(separator: ",")
            let key = "\(s.speedCameras)\(s.averageSpeedCameras)\(s.redLightCameras)\(s.dummyCameras)\(s.mobilePhoneCameras)\(s.busLaneCameras)\(s.seatBeltCameras)\(s.plateCameras)\(s.watchCameras)|\(cameraSignature)|\(line.count)|\(line.first?.lat ?? 0)|\(gates[0])"
            guard key != lastCameraKey else { return }
            lastCameraKey = key
            guard gates[0] else { replaceAnnotations(&cameraAnns, [], map); return }
            let shown = all.values.filter { s.cameraEnabled($0.kind) }
            let anns: [KiteAnnotation] = shown.map { c in
                let a = KiteAnnotation(layer: .camera, id: "cam\(c.id)", coordinate: coord(c.location))
                // Use the dedicated compact CCTV glyph for plate readers; other camera types keep the police marker.
                // Camera kind remains unchanged for filtering and details.
                a.icon = CameraTypeCatalog.definition(for: c.kind).iconResource
                a.clusterableCamera = true
                return a
            }
            replaceAnnotations(&cameraAnns, anns, map)
        }

        private func renderSignals(_ map: MKMapView) {
            let lights = (model.nav != nil || gates[1]) ? (model.nav?.routeSignals ?? []) : []
            let key = "\(lights.count)\(lights.first?.lat ?? 0)"
            guard key != lastSignalsKey else { return }
            lastSignalsKey = key
            let anns: [KiteAnnotation] = lights.enumerated().map { i, p in
                let a = KiteAnnotation(layer: .signal, id: "light\(i)", coordinate: coord(p))
                a.icon = "traffic-light"
                a.anchorBottom = true
                return a
            }
            replaceAnnotations(&signalAnns, anns, map)
        }

        private func renderWaze(_ map: MKMapView) {
            let s = model.settings
            let history = WazeHistory.shared.sightings
            let kinds = s.wazeKinds.map(\.rawValue).sorted().joined()
            // While navigating, drivers' reports from Waze's app servers too (the live map has only closures).
            let live = model.nav?.liveAlerts ?? []
            let b = map.visibleCoordinateBounds
            let q = { (v: Double) in Int((v * 20).rounded()) }
            let key = "\(s.wazeOn)\(s.wazeOnMap)\(s.wazeHeatmap)\(s.wazeMaxAge)\(kinds)\(wazeAt.timeIntervalSince1970)\(history.count)\(live.map(\.id).joined())\(gates[2])\(q(b.sw.latitude))\(q(b.ne.longitude))"
            guard key != lastWazeKey else { return }
            lastWazeKey = key
            let ids = Set(wazeAlerts.map(\.id))
            let all = wazeAlerts + live.filter { !ids.contains($0.id) }
            let shown = s.wazeOn && (s.wazeOnMap || s.wazeHeatmap) && gates[2] ? all.filter { s.shows($0) && ($0.kind == .police || s.wazeOnMap) } : []
            let anns: [KiteAnnotation] = shown.map { a in
                let m = KiteAnnotation(layer: .waze, id: a.id, coordinate: coord(a.location))
                m.icon = MapIcons.wazeIconName(a)
                m.clusterableCamera = a.cameraKind != nil
                // Static camera reports are not mobile police and should not pulse like patrols.
                m.big = a.kind == .police && !m.icon.hasPrefix("cam-")
                m.opacity = max(0.55, 1 - Date().timeIntervalSince(a.reportedAt) / 14_400)
                return m
            }
            // Ikony policji tylko live; WazeHistory służy wyłącznie do heatmapy i PoliceRisk.
            replaceAnnotations(&wazeAnns, anns, map)

            let heatOn = s.wazeOn && s.wazeHeatmap && s.wazePolice
            var newHeat: HeatOverlay?
            if heatOn {
                var seen = Set(history.map(\.id))
                var pts = history.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
                for a in all where a.kind == .police && seen.insert(a.id).inserted { pts.append(coord(a.location)) }
                if !pts.isEmpty { newHeat = HeatOverlay(pts) }
            }
            if newHeat != nil || heatOverlay != nil {
                heatOverlay = newHeat
                overlaysDirty = true
            }
        }

        /** Roadworks, closures and jams from the motorway authority, drawn as the stretch itself. */
        private func renderRoadEvents(_ map: MKMapView) {
            let layer = model.settings.traffic && RoadEvents.covers(map.centerCoordinate)
            let b = map.visibleCoordinateBounds
            let q = { (v: Double) in Int((v * 10).rounded()) }
            let line = model.nav?.route.polyline ?? model.directions?.route?.polyline ?? []
            let key = "\(layer)\(map.zoomLevel >= 8)\(map.zoomLevel >= 10)\(RoadEvents.shared.updatedAt.timeIntervalSince1970)\(q(b.sw.latitude)),\(q(b.sw.longitude)),\(q(b.ne.latitude)),\(q(b.ne.longitude))\(line.count)\(line.first?.lat ?? 0)"
            guard key != lastRoadKey else { return }
            lastRoadKey = key
            guard layer, map.zoomLevel >= 8 else {
                replaceAnnotations(&roadAnns, [], map)
                if !trafficLines.isEmpty { trafficLines = []; overlaysDirty = true }
                return
            }
            let dLat = (b.ne.latitude - b.sw.latitude) * 0.25, dLng = (b.ne.longitude - b.sw.longitude) * 0.25
            func inBox(_ p: LatLng) -> Bool {
                p.lat > b.sw.latitude - dLat && p.lat < b.ne.latitude + dLat
                    && p.lng > b.sw.longitude - dLng && p.lng < b.ne.longitude + dLng
            }
            let centre = LatLng(map.centerCoordinate.latitude, map.centerCoordinate.longitude)
            let inView = RoadEvents.shared.events.filter { e in
                inBox(e.location) || e.line.contains(where: inBox)
            }
            let nearest = inView.sorted { a, b in
                let da = (a.line + [a.location]).map { $0.distance(to: centre) }.min() ?? .infinity
                let db = (b.line + [b.location]).map { $0.distance(to: centre) }.min() ?? .infinity
                return da < db
            }.prefix(80)
            if map.zoomLevel >= 10 {
                let cum = line.count >= 2 ? Geo.cumulative(line) : []
                let anns: [KiteAnnotation] = nearest.map { e in
                    let a = KiteAnnotation(layer: .roadEvent, id: e.id, coordinate: coord(e.location))
                    a.icon = e.iconName
                    a.big = !cum.isEmpty && Geo.project(e.location, on: line, cumulative: cum).offset < 80
                    return a
                }
                replaceAnnotations(&roadAnns, anns, map)
            } else if !roadAnns.isEmpty {
                replaceAnnotations(&roadAnns, [], map)
            }
            var drawn: [StyledLine] = []
            for e in nearest where e.line.count >= 2 {
                let color: UIColor
                switch e.kind {
                case .closure: color = UIColor(hex: 0xB91C1C)
                case .warning: color = (e.delayMinutes ?? 0) >= 12 ? UIColor(hex: 0xB91C1C) : UIColor(hex: 0xEF4444)
                case .roadworks: color = UIColor(hex: 0xF59E0B)
                }
                if let l = makeLine(e.line, LineStyle(color: color, width: 8, alpha: 0.92, relative: 1.35)) {
                    drawn.append(l)
                }
            }
            trafficLines = drawn
            overlaysDirty = true
        }

        /** Closures reported in Apex, for cars or bikes. */
        private func renderUserClosures(_ map: MKMapView) {
            let board = ClosureBoard.shared
            let key = "\(board.revision)"
            guard key != lastUserClosureKey else { return }
            lastUserClosureKey = key
            let anns: [KiteAnnotation] = board.items.map { c in
                let a = KiteAnnotation(layer: .roadEvent, id: c.id, coordinate: coord(c.location))
                a.icon = "road-closure"
                a.big = true
                return a
            }
            replaceAnnotations(&userClosureAnns, anns, map)
        }

        /** Petrol stations with their price under the pin, the cheapest in green, for what's on screen. */
        private func renderFuel(_ map: MKMapView) {
            let s = model.settings
            let on = s.fuelOn && !s.fuelKey.isEmpty && map.zoomLevel >= 10 && RoadEvents.covers(map.centerCoordinate)
            let b = map.visibleCoordinateBounds
            let q = { (v: Double) in Int((v * 20).rounded()) }
            let fuel = FuelPrices.shared
            let key = "\(on)\(s.fuelType)\(s.fuelCount)\(fuel.updatedAt.timeIntervalSince1970)\(fuel.aheadAt.timeIntervalSince1970)\(q(b.sw.latitude)),\(q(b.sw.longitude)),\(q(b.ne.latitude)),\(q(b.ne.longitude))"
            guard key != lastFuelKey else { return }
            lastFuelKey = key
            guard on else {
                replaceAnnotations(&fuelAnns, [], map)
                setFuelBest(nil)
                return
            }
            var seen = Set<String>()
            let all = (fuel.stations + fuel.ahead).filter { $0.open && seen.insert($0.id).inserted }
            let dLat = (b.ne.latitude - b.sw.latitude) * 0.1, dLng = (b.ne.longitude - b.sw.longitude) * 0.1
            let shown = all.filter {
                $0.location.lat > b.sw.latitude - dLat && $0.location.lat < b.ne.latitude + dLat
                    && $0.location.lng > b.sw.longitude - dLng && $0.location.lng < b.ne.longitude + dLng
            }.sorted { $0.price < $1.price }.prefix(max(1, s.fuelCount))
            let best = shown.first
            let anns: [KiteAnnotation] = shown.map { st in
                let a = KiteAnnotation(layer: .fuel, id: st.id, coordinate: coord(st.location))
                a.icon = st.id == best?.id ? "fuel-best" : "fuel"
                a.label = st.priceText
                a.big = st.id == best?.id
                return a
            }
            replaceAnnotations(&fuelAnns, anns, map)
            // The chip on the map screen: the cheapest open station within 12 km of you.
            let me = model.userLatLng ?? LatLng(map.centerCoordinate.latitude, map.centerCoordinate.longitude)
            setFuelBest(all.filter { $0.location.distance(to: me) < 12_000 }.min { $0.price < $1.price })
        }

        private func setFuelBest(_ station: FuelStation?) {
            // Not while SwiftUI is still drawing: the chip is part of that drawing.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.model.fuelBest != station else { return }
                self.model.fuelBest = station
            }
        }

        func loadFuel(_ map: MKMapView) {
            guard model.settings.fuelOn, map.zoomLevel >= 9 else { return }
            FuelPrices.shared.refreshIfNeeded(center: map.centerCoordinate)
        }

        /** Asks for fresh motorway data when the layer is on and the map is over Germany. */
        func loadRoadEvents(_ map: MKMapView) {
            guard model.settings.traffic, map.zoomLevel >= 8 else { return }
            RoadEvents.shared.refreshIfNeeded(center: map.centerCoordinate)
        }

        private func renderResults(_ map: MKMapView) {
            let showList = model.directions == nil && model.nav == nil
            let list = showList ? model.visibleResults : []
            let previews = model.stopPreviews
            let target = model.nav?.destination ?? model.directions?.destination ?? model.selected
            let stops: [Place] = model.nav?.stops ?? model.directions?.stops ?? []
            let ids: String = list.map(\.id).joined(separator: ",")
            let previewIds: String = previews.map(\.id).joined(separator: ",")
            let stopIds: String = stops.map(\.id).joined(separator: ",")
            let key = "\(ids)|\(previewIds)|\(target?.id ?? "")|\(model.directions?.reversed ?? false)|\(model.nav == nil)|\(stopIds)|\(dark)"
            guard key != lastResultsKey else { return }
            lastResultsKey = key

            let pins: [KiteAnnotation] = (list + previews).enumerated().compactMap { i, p in
                guard p.id != target?.id else { return nil }
                let a = KiteAnnotation(layer: .result, id: p.id, coordinate: coord(p.location))
                a.icon = MapIcons.iconName(for: p)
                let rating = p.rating.map { String(format: "%.1f", $0) }
                a.label = [p.name, rating].compactMap { $0 }.joined(separator: "\n")
                a.rank = i
                return a
            }
            replaceAnnotations(&resultAnns, pins, map)

            var sel: [KiteAnnotation] = []
            if let t = target {
                let a = KiteAnnotation(layer: .selected, id: t.id, coordinate: coord(t.location))
                a.icon = "pin-selected"
                a.anchorBottom = true
                a.label = t.name
                sel.append(a)
                for (i, stop) in stops.enumerated() {
                    let s = KiteAnnotation(layer: .selected, id: "stop\(i)", coordinate: coord(stop.location))
                    s.icon = "pin-stop"
                    s.label = stop.name
                    sel.append(s)
                }
                if let d = model.directions, d.reversed == false, model.nav == nil, let me = model.userLatLng {
                    let o = KiteAnnotation(layer: .selected, id: "origin", coordinate: coord(me))
                    o.icon = "pin-origin"
                    sel.append(o)
                }
            }
            replaceAnnotations(&selectedAnns, sel, map)
        }

        private func renderRoutes(_ map: MKMapView) {
            var alts: [Route] = []
            var main: Route?
            var from = 0.0
            if let n = model.nav {
                main = n.route
                from = n.progress?.alongMeters ?? 0
            } else if let d = model.directions {
                main = d.route
                alts = d.current.filter { $0.id != main?.id }
            }
            let navigating = model.nav != nil
            let trip = navigating ? nil : model.directions?.pickedTrip
            func geometryKey(_ route: Route?) -> String {
                // Route geometry is immutable after creation; its UUID is the stable cache key.
                // Hashing every coordinate on each map update stalled long routes while driving.
                route?.id.uuidString ?? "-"
            }
            let geomId = (navigating ? "nav|" : "plan|") + (trip?.id.uuidString ?? "")
                + geometryKey(main) + alts.map(geometryKey).joined(separator: ",")
                + (dark ? "|d" : "|l")

            if geomId != lockedRouteId {
                lockedRouteId = geomId
                lockedLines = []
                func bake(_ pts: [LatLng], _ style: LineStyle) {
                    // Routing geometry is already detailed; interpolating every 40 m only
                    // multiplied the number of MapKit vertices without adding road detail.
                    if let l = makeLine(pts, style) { lockedLines.append(l) }
                }
                // Other routes stay put. The driven line is the ribbon, not a polyline rebuilt as you move.
                let pool = alts + (main.map { [$0] } ?? [])
                let best = pool.map(\.durationSeconds).min() ?? 0
                func quicker(_ r: Route) -> Bool { r.durationSeconds <= best + 45 }
                for r in alts {
                    let paint = UIColor(hex: 0x8793A1).withAlphaComponent(quicker(r) ? 0.72 : 0.42)
                    bake(r.polyline, LineStyle(color: paint, width: 3.6, alpha: 0.9, relative: 0.48))
                }
                if let t = trip {
                    let legs = t.legs.filter { $0.path.count >= 2 }
                    for leg in legs where leg.isWalk {
                        bake(leg.path, LineStyle(color: UIColor(hex: 0x5F6368), width: 5, dash: [0.1, 9]))
                    }
                    for leg in legs where !leg.isWalk {
                        bake(leg.path, LineStyle(color: UIColor(white: 0.1, alpha: 1), width: 10, alpha: 0.55))
                        bake(leg.path, LineStyle(color: UIColor(hex: UInt32(leg.color ?? 0x1F6FEB)), width: 7))
                    }
                }
                ribbon = main.map { route in
                    let drawn = RouteRibbon(route: route)
                    let best = (alts + [route]).map(\.durationSeconds).min() ?? route.durationSeconds
                    drawn.good = route.durationSeconds <= best + 45
                    return drawn
                }
                routeLines = lockedLines
                lastRouteKey = ""
                overlaysDirty = true
                replaceAnnotations(&chevronAnns, [], map)
            }

            guard main != nil || trip != nil || !alts.isEmpty else {
                if ribbon != nil || !routeLines.isEmpty || !arrowLines.isEmpty {
                    ribbon = nil
                    routeLines = []
                    arrowLines = []
                    overlaysDirty = true
                }
                lockedLines = []
                lastBubbleKey = ""
                replaceAnnotations(&bubbleAnns, [], map)
                replaceAnnotations(&headAnns, [], map)
                replaceAnnotations(&chevronAnns, [], map)
                return
            }

            if let ribbon, let r = main, ribbon.routeId == r.id {
                ribbon.traveled = navigating ? from : 0
                ribbon.live = navigating
                ribbon.spans = r.trafficSpans.map { s in
                    (max(0, s.startMeters), s.startMeters + max(0, s.lengthMeters), min(max(s.level, 1), 3))
                } + (model.nav?.jamSpans ?? []).map { s in
                    (max(0, s.startMeters), s.startMeters + max(0, s.lengthMeters), min(max(s.level, 1), 3))
                }
                (map.renderer(for: ribbon) as? RouteRibbonRenderer)?.setNeedsDisplay()
            }

            // The turn arrow is short and local. It may refresh. The ribbon above does not.
            let moveKey = geomId + "|arrow|\(Int(model.nav?.nextManeuver?.alongMeters ?? 0))|\(Int(from / 80))"
            if moveKey != lastRouteKey {
                lastRouteKey = moveKey
                overlaysDirty = true
                var moving: [StyledLine] = []
                func addMove(_ pts: [LatLng], _ style: LineStyle) {
                    if let l = makeLine(pts, style) { moving.append(l) }
                }
                var heads: [KiteAnnotation] = []
                if let r = main, navigating, let n = model.nav, let m = n.nextManeuver,
                   m.type != .arrive, m.type != .depart, m.type != .straight,
                   let p = n.progress {
                    let slip: Set<ManeuverType> = [.rampLeft, .rampRight, .forkLeft, .forkRight, .merge]
                    let window = slip.contains(m.type) ? 1_600.0 : 600.0
                    if m.alongMeters - p.alongMeters < window {
                    let line = r.polyline
                    let cum = Geo.cumulative(line)
                    let total = cum.last ?? 0
                    var end = m.alongMeters + 22
                    if m.type == .roundabout,
                       let out = n.route.maneuvers.first(where: { $0.leavesRoundabout && $0.alongMeters > m.alongMeters }),
                       out.alongMeters - m.alongMeters < 250 {
                        end = out.alongMeters + 22
                    }
                    let a = max(m.alongMeters - (slip.contains(m.type) ? 80 : 35), from), b = min(end, total)
                    let shaft = Geo.routeSlice(line, from: a, to: b, cumulative: cum)
                    if shaft.count >= 2 {
                        let tip = shaft[shaft.count - 1]
                        let prev = Geo.point(along: line, meters: max(a, b - 4), cumulative: cum)
                        let paint = slip.contains(m.type) ? UIColor(hex: 0xF59E0B) : UIColor(hex: 0xFFD166)
                        addMove(shaft, LineStyle(color: .black, width: 17, alpha: 0.35, relative: 0.85))
                        addMove(shaft, LineStyle(color: paint, width: 15, relative: 0.72))
                        addMove(shaft, LineStyle(color: .white, width: 9, relative: 0.42))
                        let head = KiteAnnotation(layer: .turnHead, id: "turn-head", coordinate: coord(tip))
                        head.icon = "turn-head"
                        head.bearing = Geo.bearing(prev, tip)
                        heads.append(head)
                    }
                    }
                }
                arrowLines = moving
                replaceAnnotations(&headAnns, heads, map)
                routeLines = lockedLines
            }

            guard model.nav == nil, let d = model.directions, let r = main else {
                if !bubbleAnns.isEmpty { replaceAnnotations(&bubbleAnns, [], map) }
                lastBubbleKey = ""
                return
            }
            guard geomId != lastBubbleKey else { return }
            lastBubbleKey = geomId
            var bubbles: [KiteAnnotation] = []
            // Avoid placing ETA badges on top of nearby map markers and labels.
            let occupied = map.annotations.compactMap { item -> CGPoint? in
                guard let annotation = item as? KiteAnnotation,
                      annotation.layer != .bubble,
                      annotation.layer != .puck,
                      annotation.layer != .turnHead,
                      annotation.layer != .chevron else { return nil }
                return map.convert(annotation.coordinate, toPointTo: map)
            }
            var placed: [CGPoint] = []
            for (i, route) in d.current.enumerated() {
                let others = d.current.enumerated().filter { $0.offset != i }.map(\.element.polyline)
                let c = Geo.cumulative(route.polyline)
                let len = c.last ?? 0
                let candidates = stride(from: 0.30, through: 0.85, by: 0.05).compactMap { fraction -> (LatLng, CGPoint)? in
                    let point = Geo.point(along: route.polyline, meters: len * fraction, cumulative: c)
                    let shared = others.contains { line in line.contains { $0.distance(to: point) < 120 } }
                    guard !shared else { return nil }
                    let coordinate = coord(point)
                    return (point, map.convert(coordinate, toPointTo: map))
                }
                let spot = candidates.max { lhs, rhs in
                    func clearance(_ point: CGPoint) -> CGFloat {
                        (occupied + placed).map { hypot($0.x - point.x, $0.y - point.y) }.min() ?? 500
                    }
                    return clearance(lhs.1) < clearance(rhs.1)
                }?.0 ?? Geo.point(along: route.polyline, meters: len * 0.5, cumulative: c)
                let coordinate = coord(spot)
                placed.append(map.convert(coordinate, toPointTo: map))
                let b = KiteAnnotation(layer: .bubble, id: "bubble\(i)", coordinate: coordinate)
                b.label = Fmt.duration(route.durationSeconds)
                b.routeSelected = route.id == r.id
                b.routeIndex = i
                bubbles.append(b)
            }
            replaceAnnotations(&bubbleAnns, bubbles, map)
        }

        private func refreshVisibleIconScale(_ map: MKMapView) {
            let bucket = Int(map.zoomLevel.rounded())
            guard bucket != lastIconZoomBucket else { return }
            lastIconZoomBucket = bucket
            for item in map.annotations(in: map.visibleMapRect) {
                guard let annotation = item.base as? KiteAnnotation,
                      let view = map.view(for: annotation) as? KiteAnnotationView else { continue }
                view.applyZoomScale(map.zoomLevel)
            }
        }

        /// Walks a light band along jams. The route overlay itself stays the same object.
        private func ensureWave() {
            let want = ribbon != nil && (model.nav != nil || model.directions?.route != nil)
            if want {
                if waveLink == nil {
                    let pump = WavePump()
                    pump.tick = { [weak self] in
                        guard let self, let ribbon = self.ribbon, let map = self.model.map else { return }
                        if let nav = self.model.nav, nav.route.id == ribbon.routeId {
                            ribbon.live = true
                            ribbon.traveled = min(max(nav.progress?.alongMeters ?? ribbon.traveled, 0), ribbon.total)
                        }
                        let configuredFPS = KiteMotion.waveFrameRate
                        let actualFPS = self.model.nav == nil ? configuredFPS : min(12, configuredFPS)
                        ribbon.phase += KiteMotion.waveStep * CGFloat(configuredFPS / max(actualFPS, 1))
                        if ribbon.phase > 1 { ribbon.phase -= 1 }
                        (map.renderer(for: ribbon) as? RouteRibbonRenderer)?.setNeedsDisplay()
                    }
                    wavePump = pump
                    let link = CADisplayLink(target: pump, selector: #selector(WavePump.fire))
                    let configuredFPS = KiteMotion.waveFrameRate
                    // During live navigation, drawing the long route every display frame competes
                    // with GPS and MapKit. Keep the same animation speed at a lighter 12 fps.
                    let fps = self.model.nav == nil ? configuredFPS : min(12, configuredFPS)
                    link.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: fps, preferred: fps)
                    link.add(to: .main, forMode: .common)
                    waveLink = link
                }
                // The ribbon can already be animating in route preview when navigation starts.
                // Re-apply the rate on every state transition, not only when creating the link.
                let configuredFPS = KiteMotion.waveFrameRate
                let fps = model.nav == nil ? configuredFPS : min(12, configuredFPS)
                waveLink?.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: fps, preferred: fps)
            } else {
                waveLink?.invalidate()
                waveLink = nil
                wavePump = nil
            }
        }

        // MARK: Loading things for the view

        /** Live Waze reports for the view and a margin, asked again after two minutes or when the map leaves the box. */
        func loadWaze(_ map: MKMapView) {
            let s = model.settings
            if s.wazeOn, s.wazeHeatmap || s.policeRisk, !DemoScript.active {
                var places: [LatLng] = []
                if let c = map.userLocation.location?.coordinate, CLLocationCoordinate2DIsValid(c) { places.append(LatLng(c.latitude, c.longitude)) }
                if let h = s.home { places.append(h.location) }
                if let w = s.work { places.append(w.location) }
                WazeHistory.shared.sweepIfDue(places)
            }
            guard s.wazeOn, s.wazeOnMap || s.wazeHeatmap, map.zoomLevel >= 10, wazeFetch == nil, !DemoScript.fakeWaze,
                  Date().timeIntervalSince(wazeFailedAt) > 60 else { return }
            let b = map.visibleCoordinateBounds
            if let r = wazeBox, b.sw.latitude >= r.s, b.sw.longitude >= r.w, b.ne.latitude <= r.n, b.ne.longitude <= r.e,
               Date().timeIntervalSince(wazeAt) < 120 { return }
            let dLat = (b.ne.latitude - b.sw.latitude) * 0.3, dLng = (b.ne.longitude - b.sw.longitude) * 0.3
            let box = (s: b.sw.latitude - dLat, w: b.sw.longitude - dLng, n: b.ne.latitude + dLat, e: b.ne.longitude + dLng)
            guard box.n - box.s < 1.5, box.e - box.w < 2.5 else { return }
            wazeFetch = Task { [weak self, weak map] in
                let centre = LatLng(map?.centerCoordinate.latitude ?? (box.s + box.n) / 2,
                                    map?.centerCoordinate.longitude ?? (box.w + box.e) / 2)
                // Waze's public live-map feed now mainly exposes closures. The app-server
                // feed carries police, mobile cameras, crashes and hazards, so ask both.
                async let closures = Waze.alerts(south: box.s, west: box.w, north: box.n, east: box.e)
                async let driverReports = WazeLive.shared.alerts(boxes: [box], near: centre)
                let (closureReports, liveReports) = await (closures, driverReports)
                guard let self else { return }
                self.wazeFetch = nil
                guard closureReports != nil || liveReports != nil else {
                    self.wazeFailedAt = Date()
                    return
                }
                var merged: [String: WazeAlert] = [:]
                for alert in (closureReports ?? []) + (liveReports ?? []) { merged[alert.id] = alert }
                let found = Array(merged.values)
                self.wazeAlerts = found
                self.wazeBox = box
                self.wazeAt = Date()
                self.wazeFailedAt = .distantPast
                WazeHistory.shared.record(found)
                self.model.wazeLiveCount = found.filter { self.model.settings.shows($0) }.count
                self.model.updateAreaRisk(live: found)
                if let map { self.render(map) }
            }
        }

        /** For the build's screenshots: made-up reports, so the badges and glow show without Waze. */
        func showDemoWaze(_ list: [WazeAlert], map: MKMapView) {
            wazeAlerts = list
            wazeAt = Date()
            model.wazeLiveCount = list.count
            model.updateAreaRisk(live: list)
            render(map)
        }

        /** Metro, tram and rail lines in their own colours, from the cached shapes. */
        private func rebuildRail() {
            var cases: [StyledLine] = [], colored: [StyledLine] = []
            if model.settings.transitLines && model.nav == nil {
                for shape in railShapes {
                    if let l = makeLine(shape.points, LineStyle(color: dark ? .black : .white, width: 5.5, alpha: 0.9)) { cases.append(l) }
                    if let l = makeLine(shape.points, LineStyle(color: UIColor(hex: shape.color), width: 3.2)) { colored.append(l) }
                }
            }
            railLines = cases + colored
            overlaysDirty = true
        }

        /** Transit lines for the view and a margin around it, when the layer is on. */
        func loadRail(_ map: MKMapView) {
            guard model.settings.transitLines, map.zoomLevel >= 10, railFetch == nil, model.nav == nil else { return }
            let b = map.visibleCoordinateBounds
            let z = Int(map.zoomLevel)
            if let r = railBox, b.sw.latitude >= r.s, b.sw.longitude >= r.w, b.ne.latitude <= r.n, b.ne.longitude <= r.e,
               abs(z - r.z) <= 2 { return }
            let dLat = (b.ne.latitude - b.sw.latitude) * 0.5, dLng = (b.ne.longitude - b.sw.longitude) * 0.5
            let box = (s: b.sw.latitude - dLat, w: b.sw.longitude - dLng, n: b.ne.latitude + dLat, e: b.ne.longitude + dLng, z: z)
            railFetch = Task { [weak self, weak map] in
                let lines = await Transitous.lines(south: box.s, west: box.w, north: box.n, east: box.e, zoom: min(z, 14))
                guard let self else { return }
                self.railFetch = nil
                if let lines {
                    self.railBox = box
                    self.railShapes = lines.map { (points: $0.points, color: UInt32($0.color)) }
                    self.rebuildRail()
                    if let map { self.syncOverlays(map) }
                }
                // The map may have moved on while this was loading.
                if lines != nil, let map { self.loadRail(map) }
            }
        }

        /** Fetch cameras along the selected preview route, not only inside the current map viewport. */
        func loadRouteCameras(_ map: MKMapView) {
            let settings = model.settings
            guard let route = model.nav?.route ?? model.directions?.route,
                  route.polyline.count >= 2 else {
                routeCameraRequestKey = ""
                routePreviewCameras = [:]
                return
            }
            guard settings.speedCameras || settings.plateCameras || settings.redLightCameras || settings.averageSpeedCameras || settings.dummyCameras || settings.mobilePhoneCameras || settings.busLaneCameras || settings.seatBeltCameras else {
                routeCameraRequestKey = "\(route.id)-off"
                routePreviewCameras = [:]
                renderCameras(map)
                return
            }
            let key = "\(route.id)-camera-types-v2"
            guard key != routeCameraRequestKey, routeCameraFetch == nil else { return }
            routeCameraRequestKey = key
            let line = route.polyline
            let speed = true, plate = true
            routeCameraFetch = Task { [weak self, weak map] in
                let found = await Overpass.alongRoute(line, speed: speed, plate: plate, limits: false)
                guard let self else { return }
                self.routeCameraFetch = nil
                guard self.routeCameraRequestKey == key else { return }
                self.routePreviewCameras = Dictionary((found?.cameras ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                guard let map else { return }
                self.lastCameraKey = ""
                self.renderCameras(map)
            }
        }

        /** Load Waze's fixed speed cameras for the visible viewport, not only along a route. */
        func loadWazeCameras(_ map: MKMapView) {
            let settings = model.settings
            guard settings.speedCameras, AppSettings.shared.waze,
                  map.zoomLevel >= 9, wazeCameraFetch == nil else { return }
            let bounds = map.visibleCoordinateBounds
            let south = bounds.sw.latitude, west = bounds.sw.longitude
            let north = bounds.ne.latitude, east = bounds.ne.longitude
            let key = [south, west, north, east].map { Int(floor($0 * 100)) }.map(String.init).joined(separator: ":")
            guard key != lastWazeCameraViewportKey else { return }
            lastWazeCameraViewportKey = key
            let center = LatLng((south + north) / 2, (west + east) / 2)
            wazeCameraFetch = Task { [weak self, weak map] in
                let found = await WazeCameras.shared.inViewport(
                    south: south, west: west, north: north, east: east, near: center
                )
                guard let self else { return }
                self.wazeCameraFetch = nil
                guard self.lastWazeCameraViewportKey == key, let map else { return }
                if let found {
                    let merged = WazeCameras.merge(base: Array(self.cameras.values), waze: found)
                    self.cameras = Dictionary(merged.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                    self.lastCameraKey = ""
                    self.renderCameras(map)
                }
            }
        }

        /** Ask Overpass for the cameras in view, a few 0.1° cells at a time, each cell once. */
        func loadCameras(_ map: MKMapView) {
            let s = model.settings
            guard s.speedCameras || s.plateCameras || s.watchCameras || s.redLightCameras || s.averageSpeedCameras || s.dummyCameras || s.mobilePhoneCameras || s.busLaneCameras || s.seatBeltCameras, map.zoomLevel >= 12, cameraFetch == nil else { return }
            let b = map.visibleCoordinateBounds
            let cell = 0.1
            let y0 = Int(floor(b.sw.latitude / cell)), y1 = Int(floor(b.ne.latitude / cell))
            let x0 = Int(floor(b.sw.longitude / cell)), x1 = Int(floor(b.ne.longitude / cell))
            guard (y1 - y0 + 1) * (x1 - x0 + 1) <= 12 else { return }
            let stamp = "camera-types-v2-\(s.watchCameras)"
            var missing: [(Int, Int)] = []
            for y in y0...y1 { for x in x0...x1 where !cameraCells.contains("\(y),\(x)\(stamp)") { missing.append((y, x)) } }
            guard !missing.isEmpty else { return }
            let ys = missing.map(\.0), xs = missing.map(\.1)
            let south = Double(ys.min()!) * cell, north = Double(ys.max()! + 1) * cell
            let west = Double(xs.min()!) * cell, east = Double(xs.max()! + 1) * cell
            let watch = s.watchCameras
            cameraFetch = Task { [weak self, weak map] in
                // Speed and plate every time, so turning one on later needs no new fetch. Monitoring only when asked.
                let found = await Overpass.cameras(south: south, west: west, north: north, east: east, speed: true, plate: true, watch: watch)
                guard let self else { return }
                self.cameraFetch = nil
                guard let found else { return }
                for (y, x) in missing { self.cameraCells.insert("\(y),\(x)\(stamp)") }
                for c in found { self.cameras[c.id] = c }
                guard let map else { return }
                self.render(map)
                // The map may have moved on while this one was loading.
                self.loadCameras(map)
            }
        }

        // MARK: Gestures

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        /** A tap on a pin or badge belongs to that pin, not to the empty map. */
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var v: UIView? = touch.view
            while let cur = v {
                if cur is MKAnnotationView { return false }
                v = cur.superview
            }
            return true
        }

        @objc func tapped(_ g: UITapGestureRecognizer) {
            guard let map = g.view as? MKMapView, Date().timeIntervalSince(pinDroppedAt) > 1 else { return }
            let pt = g.location(in: map)
            if let hit = annotation(at: pt, on: map) {
                openTapped(hit, map: map)
                return
            }
            // During navigation, an empty map tap only dismisses a report card; it must not
            // interfere with following or the route camera.
            if model.nav != nil {
                emptyTap(at: pt, map)
                return
            }
            // Apple's own places (a shop, a gym) often draw the big marker without delivering
            // didSelect. A moment later the selection is there, and that is the place.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self, weak map] in
                guard let self, let map, self.model.nav == nil, self.model.directions == nil else { return }
                if let selected = map.selectedAnnotations.first(where: { !($0 is MKUserLocation) }) {
                    let p = map.convert(selected.coordinate, toPointTo: map)
                    if hypot(p.x - pt.x, p.y - pt.y) < 90 {
                        self.openTapped(selected, map: map)
                        return
                    }
                }
                guard Date().timeIntervalSince(self.lastPickAt) > 0.6 else { return }
                self.emptyTap(at: pt, map)
            }
        }

        /** A pin we drew, under the finger. Apple's own places are not in this list until selected. */
        private func annotation(at pt: CGPoint, on map: MKMapView) -> MKAnnotation? {
            var best: (MKAnnotation, CGFloat)?
            for a in map.annotations {
                guard !(a is MKUserLocation), let v = map.view(for: a) else { continue }
                let p = v.convert(pt, from: map)
                let r = v.bounds.insetBy(dx: -16, dy: -16)
                guard r.contains(p) else { continue }
                let d = hypot(p.x - v.bounds.midX, p.y - v.bounds.midY)
                if best == nil || d < best!.1 { best = (a, d) }
            }
            return best?.0
        }

        /** Turn a tapped pin or a place on the basemap into a route. */
        private func openTapped(_ annotation: MKAnnotation, map: MKMapView) {
            guard Date().timeIntervalSince(pinDroppedAt) > 1 else { return }
            if annotation is MKUserLocation { return }
            if model.nav != nil {
                guard (annotation as? KiteAnnotation).map { $0.layer == .waze || $0.layer == .roadEvent || $0.layer == .camera } ?? false else { return }
            }
            if model.directions != nil, Date().timeIntervalSince(lastPickAt) < 0.5 { return }
            lastPickAt = Date()
            map.deselectAnnotation(annotation, animated: false)
            if model.nav == nil, let pin = annotation as? KiteAnnotation {
                switch pin.layer {
                case .waze, .camera, .fuel, .roadEvent:
                    let coordinate = CLLocationCoordinate2D(latitude: pin.coordinate.latitude, longitude: pin.coordinate.longitude)
                    map.show(MKMapView.rect(around: coordinate, meters: 760),
                             padding: UIEdgeInsets(top: 130, left: model.sideInset, bottom: 240, right: 24),
                             animated: true)
                default:
                    break
                }
            }
            if let a = annotation as? KiteAnnotation {
                switch a.layer {
                case .bubble:
                    if model.directions != nil, !a.routeSelected { model.selectRoute(a.routeIndex) }
                case .waze:
                    let live = model.nav?.liveAlerts ?? []
                    let ids = Set(wazeAlerts.map(\.id))
                    guard let alert = (wazeAlerts + live.filter { !ids.contains($0.id) }).first(where: { $0.id == a.id }) else { return }
                    Haptics.select()
                    model.roadInfo = nil
                    model.reportDirectionMatch = (model.nav?.route ?? model.directions?.route).flatMap {
                        RouteDirection.matches(heading: alert.heading, at: alert.location, on: $0.polyline)
                    }
                    model.wazeInfo = alert
                case .camera:
                    guard let numeric = Int64(a.id.dropFirst(3)), let camera = cameras[numeric] ?? routePreviewCameras[numeric] else { return }
                    let subtype: String
                    switch camera.kind {
                    case .speed: subtype = "SPEED_CAMERA"
                    case .average: subtype = "AVERAGE_SPEED_CAMERA"
                    case .redLight: subtype = "RED_LIGHT_CAMERA"
                    case .combined: subtype = "SPEED_RED_LIGHT_CAMERA"
                    case .dummy: subtype = "DUMMY_CAMERA"
                    case .mobilePhone: subtype = "MOBILE_PHONE_CAMERA"
                    case .busLane: subtype = "BUS_LANE_CAMERA"
                    case .seatBelt: subtype = "SEAT_BELT_CAMERA"
                    case .plate: subtype = "PLATE_READER"
                    case .watch: subtype = "ROAD_MONITORING"
                    }
                    var details: [String] = []
                    if let operatorName = camera.operatorName, !operatorName.isEmpty { details.append("Operator: \(operatorName)") }
                    if let limit = camera.maxspeedKmh { details.append("Limit: \(Int(limit.rounded())) km/h") }
                    Haptics.select()
                    model.roadInfo = nil
                    model.reportDirectionMatch = nil
                    model.wazeInfo = WazeAlert(id: a.id, kind: .police, subtype: subtype, location: camera.location,
                                               reportDescription: details.isEmpty ? nil : details.joined(separator: " · "))
                case .fuel:
                    let fuel = FuelPrices.shared
                    guard let station = (fuel.stations + fuel.ahead).first(where: { $0.id == a.id }) else { return }
                    Haptics.select()
                    model.fuelInfo = station
                case .roadEvent:
                    if let mine = ClosureBoard.shared.event(id: a.id) {
                        Haptics.select()
                        model.wazeInfo = nil
                        model.reportDirectionMatch = nil
                        model.roadInfo = mine
                        return
                    }
                    guard let event = RoadEvents.shared.events.first(where: { $0.id == a.id }) else { return }
                    Haptics.select()
                    model.wazeInfo = nil
                    let activeRoute = model.nav?.route ?? model.directions?.route
                    if let route = activeRoute, event.line.count >= 2 {
                        let eventHeading = Geo.bearing(event.line.first!, event.line.last!)
                        model.reportDirectionMatch = RouteDirection.matches(heading: eventHeading, at: event.location, on: route.polyline)
                    } else {
                        model.reportDirectionMatch = nil
                    }
                    model.roadInfo = event
                case .mine:
                    guard let place = model.myPlace(a.id) else { return }
                    model.openDirections(to: place)
                case .result:
                    guard let place = model.results.first(where: { $0.id == a.id }) else { return }
                    model.openDirections(to: place)
                default:
                    break
                }
                return
            }
            let raw = annotation.title ?? nil
            let name = (raw?.isEmpty == false) ? raw! : "Miejsce"
            model.resolveTapped(name: name, at: LatLng(annotation.coordinate.latitude, annotation.coordinate.longitude))
        }

        private func emptyTap(at pt: CGPoint, _ map: MKMapView) {
            if model.wazeInfo != nil || model.roadInfo != nil {
                withAnimation(KiteMotion.easeOut) {
                    model.wazeInfo = nil
                    model.roadInfo = nil
                    model.reportDirectionMatch = nil
                }
                return
            }
            if model.nav != nil {
                return
            }
            if let d = model.directions {
                // Tapping another route's line picks that route.
                let c = map.convert(pt, toCoordinateFrom: map)
                let tapped = LatLng(c.latitude, c.longitude)
                let metersPerPoint = map.visibleMapRect.width / Double(max(map.bounds.width, 1)) / MKMapPointsPerMeterAtLatitude(c.latitude)
                let tolerance = max(60, metersPerPoint * 36)
                if let i = d.current.firstIndex(where: { r in r.id != d.route?.id && r.polyline.contains { $0.distance(to: tapped) < tolerance } }) {
                    model.selectRoute(i)
                }
                return
            }
            if model.selected != nil {
                model.closePlace()
            } else if !model.results.isEmpty {
                model.detent = .peek
            }
        }

        @objc func userMoved(_ g: UIGestureRecognizer) {
            guard g.state == .began || g.state == .changed, let n = model.nav, n.following else { return }
            n.following = false
        }

        @objc func pressed(_ g: UILongPressGestureRecognizer) {
            guard g.state == .began, let map = g.view as? MKMapView else { return }
            pinDroppedAt = Date()
            let c = map.convert(g.location(in: map), toCoordinateFrom: map)
            guard model.nav == nil, model.directions == nil else { return }
            Haptics.impact(style: .medium)
            model.dropPin(at: LatLng(c.latitude, c.longitude))
        }

        // MARK: Map delegate

        func mapView(_ map: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let cluster = annotation as? MKClusterAnnotation {
                let id = "kite-camera-cluster"
                let view = map.dequeueReusableAnnotationView(withIdentifier: id) ?? MKAnnotationView(annotation: cluster, reuseIdentifier: id)
                view.annotation = cluster
                let count = cluster.memberAnnotations.count
                view.image = Self.cameraClusterBadge(count: count)
                view.bounds = CGRect(origin: .zero, size: view.image?.size ?? CGSize(width: 34, height: 34))
                view.centerOffset = .zero
                view.canShowCallout = false
                view.isEnabled = true
                view.displayPriority = .required
                view.collisionMode = .circle
                view.accessibilityLabel = "\(count) kamer drogowych"
                return view
            }
            guard let a = annotation as? KiteAnnotation else { return nil }
            let id = "kite-\(a.layer)"
            let v = (map.dequeueReusableAnnotationView(withIdentifier: id) as? KiteAnnotationView)
                ?? KiteAnnotationView(annotation: a, reuseIdentifier: id)
            v.annotation = a
            v.configure(a, dark: dark, zoomLevel: map.zoomLevel)
            v.applyRotation(in: map)
            // Signs pop up the first time they show: with a bounce while you drive, softly otherwise.
            if a.layer == .roadEvent || a.layer == .waze || a.layer == .camera {
                if poppedSigns.insert("\(a.layer)\(a.id)").inserted {
                    if poppedSigns.count > 800 { poppedSigns = ["\(a.layer)\(a.id)"] }
                    v.popIn(strong: model.nav != nil)
                }
            }
            return v
        }

        func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if overlay is RouteRibbon {
                return RouteRibbonRenderer(overlay: overlay)
            }
            if overlay is RoadNameOverlay {
                return RoadNameRenderer(overlay: overlay)
            }
            if let line = overlay as? MKPolyline {
                // A missing style entry must never make an active MKPolyline invisible.
                let st = lineStyles[ObjectIdentifier(line)] ??
                    LineStyle(color: UIColor(hex: 0x45DDF2), width: 4.8, alpha: 0.92, relative: 0.78)
                if let colors = st.gradient {
                    let r = RoadGradientRenderer(polyline: line)
                    r.setColors(colors, locations: [0, 1])
                    r.relative = st.relative ?? 1
                    r.lineWidth = st.width
                    r.lineCap = .round
                    r.lineJoin = .round
                    return r
                }
                if let rel = st.relative {
                    let r = RoadLineRenderer(polyline: line)
                    r.relative = rel
                    r.strokeColor = st.color.withAlphaComponent(st.alpha)
                    r.lineWidth = st.width
                    r.lineCap = .round
                    r.lineJoin = .round
                    r.lineDashPattern = st.dash
                    return r
                }
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = st.color.withAlphaComponent(st.alpha)
                r.lineWidth = st.width
                r.lineCap = .round
                r.lineJoin = .round
                r.lineDashPattern = st.dash
                return r
            }
            if let heat = overlay as? HeatOverlay {
                let r = HeatRenderer(overlay: heat)
                r.alpha = 0.85
                return r
            }
            if overlay is CityRingOverlay {
                return CityRingRenderer(overlay: overlay)
            }
            if let tiles = overlay as? MKTileOverlay {
                let r = MKTileOverlayRenderer(tileOverlay: tiles)
                r.alpha = tiles is DWDRadarOverlay ? 0.42 : (dark ? 0.22 : 0.32)
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ map: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation else { return }
            if let cluster = annotation as? MKClusterAnnotation {
                zoomIntoCameraCluster(cluster, on: map)
                return
            }
            openTapped(annotation, map: map)
        }

        func mapView(_ map: MKMapView, didSelect annotation: any MKAnnotation) {
            if let cluster = annotation as? MKClusterAnnotation {
                zoomIntoCameraCluster(cluster, on: map)
                return
            }
            openTapped(annotation, map: map)
        }

        private func zoomIntoCameraCluster(_ cluster: MKClusterAnnotation, on map: MKMapView) {
            let points = cluster.memberAnnotations.map { MKMapPoint($0.coordinate) }
            guard let first = points.first else { return }
            var rect = MKMapRect(x: first.x, y: first.y, width: 1, height: 1)
            for point in points.dropFirst() {
                rect = rect.union(MKMapRect(x: point.x, y: point.y, width: 1, height: 1))
            }
            map.setVisibleMapRect(rect,
                                  edgePadding: UIEdgeInsets(top: 90, left: 64, bottom: 90, right: 64),
                                  animated: true)
        }

        private static func cameraClusterBadge(count: Int) -> UIImage {
            let size = CGSize(width: 34, height: 34)
            return UIGraphicsImageRenderer(size: size).image { _ in
                let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1.5, dy: 1.5)
                let path = UIBezierPath(ovalIn: rect)
                UIColor(hex: 0x4FB3FF).setFill()
                UIColor.white.withAlphaComponent(0.95).setStroke()
                path.lineWidth = 2
                path.fill()
                path.stroke()
                let text = "\(count)" as NSString
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: count > 99 ? 10 : 12, weight: .heavy),
                    .foregroundColor: UIColor.white,
                    .strokeColor: UIColor(hex: 0x174A70),
                    .strokeWidth: -2
                ]
                let textSize = text.size(withAttributes: attrs)
                text.draw(at: CGPoint(x: (size.width - textSize.width) / 2,
                                      y: (size.height - textSize.height) / 2), withAttributes: attrs)
            }
        }

        func mapView(_ map: MKMapView, regionWillChangeAnimated animated: Bool) {
            // The person moving the map themselves stops it following the car.
            guard let n = model.nav, n.following else { return }
            let touching = (map.subviews.first?.gestureRecognizers ?? []).contains { r in
                (r is UIPanGestureRecognizer || r is UIPinchGestureRecognizer || r is UIRotationGestureRecognizer)
                    && (r.state == .began || r.state == .changed)
            }
            if touching { n.following = false }
        }

        func mapViewDidChangeVisibleRegion(_ map: MKMapView) {
            noteHeading(map)
            for a in headAnns {
                if let v = map.view(for: a) as? KiteAnnotationView { v.applyRotation(in: map) }
            }
        }

        func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
            noteHeading(map)
            refreshVisibleIconScale(map)

            if model.nav != nil {
                // MapKit reports camera-follow changes repeatedly while driving. Avoid sorting
                // road events, rebuilding heat overlays and querying viewport layers on every one.
                refreshDataLayers(map)
                guard Date().timeIntervalSince(lastNavViewportLoadAt) >= 12 else { return }
                lastNavViewportLoadAt = Date()
                loadWaze(map)
                loadRoadEvents(map)
                loadFuel(map)
                return
            }

            // Outside navigation, reconcile the viewport after the user's gesture settles.
            render(map)
            loadCameras(map)
            loadWazeCameras(map)
            loadWaze(map)
            loadRoadEvents(map)
            loadFuel(map)
            CityAtlas.shared.consider(map)
        }

        /** The compass button shows while the map isn't facing north. */
        private func noteHeading(_ map: MKMapView) {
            let h = map.camera.heading
            let shown = (h < 0.5 || h > 359.5) ? 0 : h
            if abs(shown - model.mapHeading) > 2 || (shown == 0) != (model.mapHeading == 0) { model.mapHeading = shown }
        }

        func mapView(_ map: MKMapView, didUpdate userLocation: MKUserLocation) {
            guard let loc = userLocation.location, !movedToUser else { return }
            movedToUser = true
            // A late first GPS fix must not pull the camera away from a destination or route
            // that the user has just selected.
            guard model.nav == nil, model.directions == nil,
                  model.results.isEmpty, model.selected == nil else { return }
            map.setCenter(loc.coordinate, zoomLevel: 15, animated: false)
        }
    }
}
