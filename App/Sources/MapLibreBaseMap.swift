import CoreLocation
import MapLibre
import SwiftUI
import UIKit

/// Public, keyless vector styles used by the MapLibre renderer.
enum NaviMapStyle: String, CaseIterable, Identifiable {
    case liberty
    case bright
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .liberty: return "OpenFreeMap Liberty"
        case .bright: return "OpenFreeMap Bright"
        case .dark: return "OpenFreeMap Dark"
        }
    }

    var styleURL: URL {
        let name: String
        switch self {
        case .liberty: name = "liberty"
        case .bright: name = "bright"
        case .dark: name = "dark"
        }
        return URL(string: "https://tiles.openfreemap.org/styles/\(name)")!
    }
}

/// A map marker rendered in a native MapLibre style layer.
struct MapLibrePin: Identifiable, Hashable {
    enum Kind: String {
        case result, selected, saved, wazePolice, wazeAccident, wazeHazard, wazeWeather, wazeVehicle, wazeTraffic, wazeHeavyTraffic
        case camera, speedCamera, plateCamera, watchCamera, roadwork, closure, fuel, signal, vehicle, speedLimit, maneuver
    }

    let id: String
    let coordinate: CLLocationCoordinate2D
    let kind: Kind
    var title: String = ""
    var heading: Double = 0
    var glyphText: String? = nil

    static func == (lhs: MapLibrePin, rhs: MapLibrePin) -> Bool {
        lhs.id == rhs.id && lhs.coordinate.latitude == rhs.coordinate.latitude &&
        lhs.coordinate.longitude == rhs.coordinate.longitude && lhs.kind == rhs.kind && lhs.title == rhs.title
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(coordinate.latitude)
        hasher.combine(coordinate.longitude)
        hasher.combine(kind.rawValue)
        hasher.combine(title)
        hasher.combine(heading)
        hasher.combine(glyphText)
    }

    var symbolName: String {
        switch kind {
        case .result: return "mappin"
        case .selected: return "mappin.and.ellipse"
        case .saved: return "star.fill"
        case .wazePolice: return "policecar.fill"
        case .wazeAccident: return "car.side.fill"
        case .wazeHazard: return "exclamationmark.triangle.fill"
        case .wazeWeather: return "cloud.snow.fill"
        case .wazeVehicle: return "car.side.fill"
        case .wazeTraffic, .wazeHeavyTraffic: return "car.2.fill"
        case .camera: return "video.fill"
        // Match the recognisable police marker used by Waze. The previous
        // camera-metering symbol is unavailable on some iOS versions and
        // therefore fell through to the generic exclamation mark.
        case .speedCamera: return "policecar.fill"
        case .plateCamera: return "rectangle.and.text.magnifyingglass"
        case .watchCamera: return "video.fill"
        case .signal: return "trafficlight.fill"
        case .vehicle: return "location.north.fill"
        case .speedLimit: return "speedometer"
        case .maneuver: return "arrow.turn.up.right"
        case .roadwork: return "cone.fill"
        case .closure: return "road.barrier"
        case .fuel: return "fuelpump.fill"
        }
    }

    var imageName: String {
        let glyphID = glyphText.map { text in
            text.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: "-")
        }
        return "navi-pin-" + kind.rawValue + (glyphID.map { "-custom-" + $0 } ?? "")
    }

    var color: UIColor {
        switch kind {
        case .result: return UIColor(red: 0.12, green: 0.43, blue: 0.88, alpha: 1)
        case .selected: return UIColor(red: 0.04, green: 0.67, blue: 0.48, alpha: 1)
        case .saved: return UIColor(red: 0.50, green: 0.28, blue: 0.78, alpha: 1)
        case .wazePolice: return UIColor(red: 0.15, green: 0.38, blue: 0.86, alpha: 1)
        case .wazeAccident, .closure: return UIColor(red: 0.82, green: 0.12, blue: 0.16, alpha: 1)
        case .wazeHazard, .wazeWeather, .roadwork: return UIColor(red: 0.95, green: 0.55, blue: 0.06, alpha: 1)
        case .wazeVehicle: return UIColor(red: 0.16, green: 0.48, blue: 0.78, alpha: 1)
        case .wazeTraffic: return UIColor(red: 0.94, green: 0.48, blue: 0.08, alpha: 1)
        case .wazeHeavyTraffic: return UIColor(red: 0.82, green: 0.08, blue: 0.12, alpha: 1)
        case .camera: return UIColor(red: 0.45, green: 0.24, blue: 0.68, alpha: 1)
        case .speedCamera: return UIColor(red: 0.15, green: 0.38, blue: 0.86, alpha: 1)
        case .plateCamera: return UIColor(red: 0.38, green: 0.28, blue: 0.62, alpha: 1)
        case .watchCamera: return UIColor(red: 0.28, green: 0.40, blue: 0.52, alpha: 1)
        case .signal: return UIColor(red: 0.12, green: 0.45, blue: 0.38, alpha: 1)
        case .vehicle: return UIColor(red: 0.06, green: 0.38, blue: 0.92, alpha: 1)
        case .speedLimit: return UIColor(red: 0.90, green: 0.12, blue: 0.14, alpha: 1)
        case .maneuver: return UIColor(red: 0.02, green: 0.43, blue: 0.40, alpha: 1)
        case .fuel: return UIColor(red: 0.05, green: 0.57, blue: 0.37, alpha: 1)
        }
    }
}

/// A traffic-coloured section of the selected route, in route order.
struct MapLibreTrafficSegment: Identifiable, Hashable {
    let id: String
    let coordinates: [CLLocationCoordinate2D]
    let level: Int

    static func == (lhs: MapLibreTrafficSegment, rhs: MapLibreTrafficSegment) -> Bool {
        lhs.id == rhs.id && lhs.level == rhs.level && lhs.coordinates.count == rhs.coordinates.count &&
        zip(lhs.coordinates, rhs.coordinates).allSatisfy {
            abs($0.latitude - $1.latitude) < 0.0000001 && abs($0.longitude - $1.longitude) < 0.0000001
        }
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(level)
        for point in coordinates {
            hasher.combine(point.latitude)
            hasher.combine(point.longitude)
        }
    }
}

/// A motorway event line from the live Autobahn feed.
struct MapLibreRoadLine: Identifiable, Hashable {
    enum Kind: String { case works, warning, closure, rail }
    let id: String
    let coordinates: [CLLocationCoordinate2D]
    let kind: Kind
    var colorHex: UInt32? = nil

    static func == (lhs: MapLibreRoadLine, rhs: MapLibreRoadLine) -> Bool {
        lhs.id == rhs.id && lhs.kind == rhs.kind && lhs.colorHex == rhs.colorHex && lhs.coordinates.count == rhs.coordinates.count &&
        zip(lhs.coordinates, rhs.coordinates).allSatisfy {
            abs($0.latitude - $1.latitude) < 0.0000001 && abs($0.longitude - $1.longitude) < 0.0000001
        }
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(kind.rawValue)
        hasher.combine(colorHex)
        for point in coordinates {
            hasher.combine(point.latitude)
            hasher.combine(point.longitude)
        }
    }
}

/// A polygon boundary (city outline or low-emission zone) drawn over the vector map.
struct MapLibrePolygonArea: Identifiable, Hashable {
    let id: String
    let rings: [[CLLocationCoordinate2D]]
    let isZone: Bool

    static func == (lhs: MapLibrePolygonArea, rhs: MapLibrePolygonArea) -> Bool {
        lhs.id == rhs.id && lhs.isZone == rhs.isZone && lhs.rings.count == rhs.rings.count &&
        zip(lhs.rings, rhs.rings).allSatisfy { a, b in
            a.count == b.count && zip(a, b).allSatisfy {
                abs($0.latitude - $1.latitude) < 0.0000001 && abs($0.longitude - $1.longitude) < 0.0000001
            }
        }
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(isZone)
        for ring in rings {
            for point in ring {
                hasher.combine(point.latitude)
                hasher.combine(point.longitude)
            }
        }
    }
}

/// MapLibre map surface. Route alternatives are drawn first and the selected route is
/// drawn last, so its higher-contrast casing and green stroke remain visible above them.
struct MapLibreBaseMap: UIViewRepresentable {
    var style: NaviMapStyle = .liberty
    var initialCenter = CLLocationCoordinate2D(latitude: 51.1657, longitude: 10.4515)
    var initialZoom: Double = 5.2
    var showsUserLocation = true
    var routeCoordinates: [CLLocationCoordinate2D] = []
    var alternativeRoutes: [[CLLocationCoordinate2D]] = []
    var trafficSegments: [MapLibreTrafficSegment] = []
    var roadLines: [MapLibreRoadLine] = []
    var areas: [MapLibrePolygonArea] = []
    var satelliteEnabled = false
    var terrainEnabled = false
    var radarEnabled = false
    var radarCacheKey = 0
    var pins: [MapLibrePin] = []
    var followsUser = false
    var userCoordinate: CLLocationCoordinate2D?
    /// Explicit camera target from the navigation model; change cameraRevision to request a move.
    var cameraCenter: CLLocationCoordinate2D?
    var cameraZoom: Double = 15
    var cameraDirection: CLLocationDirection = 0
    var cameraRevision: Int = 0
    /// Independent command for the location button; bypasses the legacy MapKit camera.
    var userRecenterCoordinate: CLLocationCoordinate2D?
    var userRecenterRevision: Int = 0
    /// Explicit place/pin focus, independent of the legacy MapKit compatibility viewport.
    var focusCoordinate: CLLocationCoordinate2D?
    var focusRevision: Int = 0
    /// Map interaction callbacks; the app can route these into its existing place/report flows.
    var onMapTap: ((CLLocationCoordinate2D) -> Void)?
    var onPinTap: ((String) -> Void)?
    var onRouteTap: ((Int) -> Void)?
    var onMapLongPress: ((CLLocationCoordinate2D) -> Void)?
    var onCameraChange: ((CLLocationCoordinate2D, Double, CLLocationDirection) -> Void)?
    var onUserGesture: (() -> Void)?

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: style.styleURL)
        map.delegate = context.coordinator
        map.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        map.logoView.isHidden = false
        map.attributionButton.isHidden = false
        map.showsUserLocation = showsUserLocation
        map.compassView.isHidden = false
        map.setCenter(initialCenter, zoomLevel: initialZoom, animated: false)
        context.coordinator.map = map
        context.coordinator.onMapTap = onMapTap
        context.coordinator.onPinTap = onPinTap
        context.coordinator.onRouteTap = onRouteTap
        context.coordinator.onMapLongPress = onMapLongPress
        context.coordinator.onCameraChange = onCameraChange
        context.coordinator.onUserGesture = onUserGesture
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleUserGesture(_:)))
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleUserGesture(_:)))
        let rotation = UIRotationGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleUserGesture(_:)))
        for recognizer in [pan, pinch, rotation] {
            recognizer.delegate = context.coordinator
            recognizer.cancelsTouchesInView = false
            map.addGestureRecognizer(recognizer)
        }
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        tap.require(toFail: press)
        map.addGestureRecognizer(press)
        map.addGestureRecognizer(tap)
        context.coordinator.setRoutes(selected: routeCoordinates, alternatives: alternativeRoutes)
        context.coordinator.setTrafficSegments(trafficSegments)
        context.coordinator.setRoadLines(roadLines)
        context.coordinator.setAreas(areas)
        context.coordinator.setRasterOverlays(satellite: satelliteEnabled, terrain: terrainEnabled, radar: radarEnabled, radarKey: radarCacheKey)
        context.coordinator.setPins(pins)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.map = map
        coordinator.onMapTap = onMapTap
        coordinator.onPinTap = onPinTap
        coordinator.onRouteTap = onRouteTap
        coordinator.onMapLongPress = onMapLongPress
        coordinator.onCameraChange = onCameraChange
        coordinator.onUserGesture = onUserGesture
        map.showsUserLocation = showsUserLocation
        if map.styleURL != style.styleURL {
            coordinator.beginStyleReload()
            map.styleURL = style.styleURL
        }
        coordinator.setRoutes(selected: routeCoordinates, alternatives: alternativeRoutes)
        coordinator.setTrafficSegments(trafficSegments)
        coordinator.setRoadLines(roadLines)
        coordinator.setAreas(areas)
        coordinator.setRasterOverlays(satellite: satelliteEnabled, terrain: terrainEnabled, radar: radarEnabled, radarKey: radarCacheKey)
        coordinator.setPins(pins)
        if coordinator.lastCameraRevision != cameraRevision {
            coordinator.lastCameraRevision = cameraRevision
            // A newly calculated route should be framed from origin to destination.
            // Use screen padding for the top maneuver/search area and bottom route sheet.
            if !followsUser, routeCoordinates.count > 1 {
                map.setVisibleCoordinates(
                    routeCoordinates,
                    count: UInt(routeCoordinates.count),
                    edgePadding: UIEdgeInsets(top: 145, left: 42, bottom: 285, right: 42),
                    animated: true
                )
            } else if let cameraCenter {
                let moved = CLLocation(latitude: map.centerCoordinate.latitude, longitude: map.centerCoordinate.longitude)
                    .distance(from: CLLocation(latitude: cameraCenter.latitude, longitude: cameraCenter.longitude)) > 10
                let zoomChanged = abs(map.zoomLevel - cameraZoom) > 0.12
                let directionChanged = abs(map.direction - cameraDirection) > 1.5
                if moved || zoomChanged || directionChanged {
                    map.setCenter(cameraCenter, zoomLevel: min(max(cameraZoom, 2), 20),
                                  direction: cameraDirection, animated: true)
                }
            } else if followsUser, let userCoordinate {
                map.setCenter(userCoordinate, zoomLevel: 17.2,
                              direction: cameraDirection, animated: true)
            }
        } else if followsUser, let userCoordinate, cameraCenter == nil {
            // A close, forward-looking driving view instead of the flat bird's-eye camera.
            let moved = CLLocation(latitude: map.centerCoordinate.latitude, longitude: map.centerCoordinate.longitude)
                .distance(from: CLLocation(latitude: userCoordinate.latitude, longitude: userCoordinate.longitude)) > 3
            if moved || !coordinator.lastFollowingUser {
                setDrivingCamera(map, center: userCoordinate, zoom: 18.0,
                                 direction: cameraDirection, animated: !coordinator.lastFollowingUser)
            } else if abs(map.zoomLevel - 18.0) > 0.35 || map.camera.pitch < 44 {
                setDrivingCamera(map, center: userCoordinate, zoom: 18.0,
                                 direction: cameraDirection, animated: true)
            }
        }
        coordinator.lastFollowingUser = followsUser
        if coordinator.lastUserRecenterRevision != userRecenterRevision {
            coordinator.lastUserRecenterRevision = userRecenterRevision
            if let target = userRecenterCoordinate {
                map.setCenter(target, zoomLevel: 16.2, direction: 0, animated: true)
            }
        }
        if coordinator.lastFocusRevision != focusRevision {
            coordinator.lastFocusRevision = focusRevision
            if let target = focusCoordinate {
                map.setCenter(target, zoomLevel: 16.8, direction: map.direction, animated: true)
            }
        }
    }

    private func setDrivingCamera(_ map: MLNMapView, center: CLLocationCoordinate2D,
                                  zoom: Double, direction: CLLocationDirection, animated: Bool) {
        map.setCenter(center, zoomLevel: zoom, direction: direction, animated: animated)
        var camera = map.camera
        camera.pitch = 48
        camera.heading = direction
        map.setCamera(camera, animated: animated)
    }

    /// Builds the MapLibre route surface directly from the app's existing route model.
    /// The chosen route is passed separately so the renderer can keep it above alternatives.
    static func routeSurface(
        routes: [Route],
        selectedIndex: Int,
        style: NaviMapStyle = .liberty,
        initialCenter: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: 51.1657, longitude: 10.4515),
        initialZoom: Double = 5.2,
        showsUserLocation: Bool = true,
        followsUser: Bool = false,
        userCoordinate: CLLocationCoordinate2D? = nil,
        pins: [MapLibrePin] = []
    ) -> MapLibreBaseMap {
        let validRoutes = routes.filter { $0.polyline.count > 1 }
        let selected = validRoutes.indices.contains(selectedIndex) ? validRoutes[selectedIndex] : validRoutes.first
        let alternatives = validRoutes.filter { $0.id != selected?.id }
        return MapLibreBaseMap(
            style: style,
            initialCenter: initialCenter,
            initialZoom: initialZoom,
            showsUserLocation: showsUserLocation,
            routeCoordinates: selected.map(coordinates(for:)) ?? [],
            alternativeRoutes: alternatives.map(coordinates(for:)),
            pins: pins,
            followsUser: followsUser,
            userCoordinate: userCoordinate
        )
    }

    private static func coordinates(for route: Route) -> [CLLocationCoordinate2D] {
        route.polyline.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MLNMapViewDelegate, UIGestureRecognizerDelegate {
        weak var map: MLNMapView?
        private var routes: [[CLLocationCoordinate2D]] = []
        private var hasSelectedRoute = false
        private let routePrefix = "navi-route"
        private let pinSourceID = "navi-pins-source"
        private var trafficSegments: [MapLibreTrafficSegment] = []
        private var roadLines: [MapLibreRoadLine] = []
        private var areas: [MapLibrePolygonArea] = []
        private var rasterState = ""
        private var rasterSatellite = false
        private var rasterTerrain = false
        private var rasterRadar = false
        private var rasterKey = 0
        private var pins: [MapLibrePin] = []
        private var installedPinImages = Set<String>()
        private var styleLoaded = false
        var lastCameraRevision = -1
        var lastFollowingUser = false
        var lastUserRecenterRevision = 0
        var lastFocusRevision = 0
        var onMapTap: ((CLLocationCoordinate2D) -> Void)?
        var onPinTap: ((String) -> Void)?
        var onRouteTap: ((Int) -> Void)?
        var onMapLongPress: ((CLLocationCoordinate2D) -> Void)?
        var onCameraChange: ((CLLocationCoordinate2D, Double, CLLocationDirection) -> Void)?
        var onUserGesture: (() -> Void)?

        @objc func handleUserGesture(_ gesture: UIGestureRecognizer) {
            if gesture.state == .began { onUserGesture?() }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
            onCameraChange?(mapView.centerCoordinate, mapView.zoomLevel, mapView.direction)
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let map else { return }
            let point = gesture.location(in: map)
            let hits = map.visibleFeatures(at: point, styleLayerIdentifiers: Set(["navi-pins-icons"]))
            if let pin = hits.first, let id = pin.attribute(forKey: "id") as? String {
                onPinTap?(id)
                return
            }
            let routeLayers = Set((0..<8).map { "\(routePrefix)-\($0)" })
            let routeHits = map.visibleFeatures(at: point, styleLayerIdentifiers: routeLayers)
            if let route = routeHits.first,
               let index = (route.attribute(forKey: "routeIndex") as? NSNumber)?.intValue {
                onRouteTap?(index)
                return
            }
            onMapTap?(map.convert(point, toCoordinateFrom: map))
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let map else { return }
            onMapLongPress?(map.convert(gesture.location(in: map), toCoordinateFrom: map))
        }

        func beginStyleReload() {
            styleLoaded = false
            installedPinImages.removeAll()
        }

        func setRoutes(selected: [CLLocationCoordinate2D], alternatives: [[CLLocationCoordinate2D]]) {
            // Keep the selected route last so it is rendered above alternatives.
            let validAlternatives = Array(alternatives.filter { $0.count > 1 }.prefix(7))
            let next = validAlternatives + (selected.count > 1 ? [selected] : [])
            guard !sameRoutes(routes, next) || hasSelectedRoute != (selected.count > 1) else { return }
            routes = next
            hasSelectedRoute = selected.count > 1
            guard styleLoaded, let map, let style = map.style else { return }
            installRoutes(in: style)
        }

        private func sameRoutes(_ lhs: [[CLLocationCoordinate2D]], _ rhs: [[CLLocationCoordinate2D]]) -> Bool {
            guard lhs.count == rhs.count else { return false }
            return zip(lhs, rhs).allSatisfy { a, b in
                guard a.count == b.count else { return false }
                return zip(a, b).allSatisfy {
                    abs($0.latitude - $1.latitude) < 0.0000001 &&
                    abs($0.longitude - $1.longitude) < 0.0000001
                }
            }
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            styleLoaded = true
            installRasterOverlays(in: style, satellite: rasterSatellite, terrain: rasterTerrain, radar: rasterRadar, radarKey: rasterKey)
            installAreas(in: style)
            installRoutes(in: style)
            installTraffic(in: style)
            installRoadLines(in: style)
            installPins(in: style)
        }

        func setTrafficSegments(_ next: [MapLibreTrafficSegment]) {
            guard trafficSegments != next else { return }
            trafficSegments = next
            guard styleLoaded, let map, let style = map.style else { return }
            installTraffic(in: style)
        }

        private func installTraffic(in style: MLNStyle) {
            let active = Array(trafficSegments.prefix(24))
            // Reuse MapLibre sources/layers between feed refreshes. Removing and recreating
            // two dozen layers on every traffic tick caused visible stutter while panning.
            for index in active.count..<24 {
                let suffix = String(index)
                if let layer = style.layer(withIdentifier: "navi-traffic-\(suffix)") { style.removeLayer(layer) }
                if let source = style.source(withIdentifier: "navi-traffic-source-\(suffix)") { style.removeSource(source) }
            }
            for (index, segment) in active.enumerated() where segment.coordinates.count > 1 {
                var coordinates = segment.coordinates
                let feature = MLNPolylineFeature(coordinates: &coordinates, count: UInt(coordinates.count))
                let sourceID = "navi-traffic-source-\(index)"
                let layerID = "navi-traffic-\(index)"
                let source: MLNShapeSource
                if let existing = style.source(withIdentifier: sourceID) as? MLNShapeSource {
                    existing.shape = feature
                    source = existing
                } else {
                    source = MLNShapeSource(identifier: sourceID, features: [feature], options: nil)
                    style.addSource(source)
                }
                let layer: MLNLineStyleLayer
                if let existing = style.layer(withIdentifier: layerID) as? MLNLineStyleLayer {
                    layer = existing
                } else {
                    layer = MLNLineStyleLayer(identifier: layerID, source: source)
                    style.addLayer(layer)
                }
                let color: UIColor = segment.level >= 3
                    ? UIColor(red: 0.86, green: 0.10, blue: 0.12, alpha: 1)
                    : (segment.level == 2
                        ? UIColor(red: 1.0, green: 0.43, blue: 0.04, alpha: 1)
                        : UIColor(red: 1.0, green: 0.78, blue: 0.08, alpha: 1))
                layer.lineColor = NSExpression(forConstantValue: color)
                layer.lineWidth = NSExpression(forConstantValue: 4.5)
                layer.lineOpacity = NSExpression(forConstantValue: 0.78)
                layer.lineCap = NSExpression(forConstantValue: "round")
                layer.lineJoin = NSExpression(forConstantValue: "round")
            }
        }

        func setAreas(_ next: [MapLibrePolygonArea]) {
            guard areas != next else { return }
            areas = next
            guard styleLoaded, let map, let style = map.style else { return }
            installAreas(in: style)
        }

        private func installAreas(in style: MLNStyle) {
            let active = Array(areas.prefix(4))
            // Polygon overlays change rarely; update their source geometry in place instead
            // of tearing down style objects during every viewport refresh.
            for index in active.count..<4 {
                let suffix = String(index)
                if let layer = style.layer(withIdentifier: "navi-area-fill-\(suffix)") { style.removeLayer(layer) }
                if let source = style.source(withIdentifier: "navi-area-source-\(suffix)") { style.removeSource(source) }
            }
            for (index, area) in active.enumerated() {
                let features: [MLNPolygonFeature] = area.rings.compactMap { ring in
                    guard ring.count >= 4 else { return nil }
                    var coordinates = ring
                    return MLNPolygonFeature(coordinates: &coordinates, count: UInt(coordinates.count))
                }
                let sourceID = "navi-area-source-\(index)"
                let layerID = "navi-area-fill-\(index)"
                guard !features.isEmpty else {
                    if let layer = style.layer(withIdentifier: layerID) { style.removeLayer(layer) }
                    if let source = style.source(withIdentifier: sourceID) { style.removeSource(source) }
                    continue
                }
                let source: MLNShapeSource
                if let existing = style.source(withIdentifier: sourceID) as? MLNShapeSource {
                    existing.shape = MLNShapeCollectionFeature(shapes: features)
                    source = existing
                } else {
                    source = MLNShapeSource(identifier: sourceID, features: features, options: nil)
                    style.addSource(source)
                }
                let fill: MLNFillStyleLayer
                if let existing = style.layer(withIdentifier: layerID) as? MLNFillStyleLayer {
                    fill = existing
                } else {
                    fill = MLNFillStyleLayer(identifier: layerID, source: source)
                    style.addLayer(fill)
                }
                fill.fillColor = NSExpression(forConstantValue: area.isZone
                    ? UIColor(red: 0.12, green: 0.82, blue: 0.38, alpha: 1)
                    : UIColor(red: 0.42, green: 0.68, blue: 0.96, alpha: 1))
                fill.fillOpacity = NSExpression(forConstantValue: area.isZone ? 0.10 : 0.035)
                fill.fillOutlineColor = NSExpression(forConstantValue: area.isZone
                    ? UIColor(red: 0.18, green: 0.88, blue: 0.42, alpha: 0.95)
                    : UIColor(red: 0.72, green: 0.88, blue: 1, alpha: 0.9))
            }
        }

        func setRasterOverlays(satellite: Bool, terrain: Bool, radar: Bool, radarKey: Int) {
            let next = "\(satellite)|\(terrain)|\(radar)|\(radarKey)"
            guard next != rasterState else { return }
            rasterState = next
            rasterSatellite = satellite
            rasterTerrain = terrain
            rasterRadar = radar
            self.rasterKey = radarKey
            guard styleLoaded, let map, let style = map.style else { return }
            installRasterOverlays(in: style, satellite: satellite, terrain: terrain, radar: radar, radarKey: radarKey)
            installAreas(in: style)
            installRoutes(in: style)
            installTraffic(in: style)
            installRoadLines(in: style)
            installPins(in: style)
        }

        private func installRasterOverlays(in style: MLNStyle, satellite: Bool, terrain: Bool, radar: Bool, radarKey: Int) {
            let ids = ["navi-raster-satellite", "navi-raster-terrain", "navi-raster-radar"]
            let sourceIDs = ["navi-source-satellite", "navi-source-terrain", "navi-source-radar"]
            for id in ids { if let layer = style.layer(withIdentifier: id) { style.removeLayer(layer) } }
            for id in sourceIDs { if let source = style.source(withIdentifier: id) { style.removeSource(source) } }

            func add(_ id: String, _ sourceID: String, _ template: String, _ opacity: Double) {
                let source = MLNRasterTileSource(identifier: sourceID, tileURLTemplates: [template], options: nil)
                style.addSource(source)
                let layer = MLNRasterStyleLayer(identifier: id, source: source)
                layer.rasterOpacity = NSExpression(forConstantValue: opacity)
                style.addLayer(layer)
            }

            if satellite {
                add("navi-raster-satellite", "navi-source-satellite",
                    "https://services.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}", 1)
            }
            if terrain {
                add("navi-raster-terrain", "navi-source-terrain",
                    "https://services.arcgisonline.com/ArcGIS/rest/services/Elevation/World_Hillshade/MapServer/tile/{z}/{y}/{x}", 0.28)
            }
            if radar {
                let template = "https://maps.dwd.de/geoserver/dwd/wms?service=WMS&version=1.3.0&request=GetMap&layers=dwd:Niederschlagsradar&styles=&format=image/png&transparent=true&crs=EPSG:3857&width=256&height=256&bbox={bbox-epsg-3857}&t=\(radarKey)"
                add("navi-raster-radar", "navi-source-radar", template, 0.62)
            }
        }

        func setRoadLines(_ next: [MapLibreRoadLine]) {
            guard roadLines != next else { return }
            roadLines = next
            guard styleLoaded, let map, let style = map.style else { return }
            installRoadLines(in: style)
        }

        private func installRoadLines(in style: MLNStyle) {
            let active = Array(roadLines.prefix(100))
            // Keep event geometry attached to existing sources. This avoids a burst of
            // MapLibre style mutations whenever the live road feed refreshes.
            for index in active.count..<100 {
                let suffix = String(index)
                if let layer = style.layer(withIdentifier: "navi-road-event-\(suffix)") { style.removeLayer(layer) }
                if let source = style.source(withIdentifier: "navi-road-event-source-\(suffix)") { style.removeSource(source) }
            }
            for (index, event) in active.enumerated() where event.coordinates.count > 1 {
                var coordinates = event.coordinates
                let feature = MLNPolylineFeature(coordinates: &coordinates, count: UInt(coordinates.count))
                let sourceID = "navi-road-event-source-\(index)"
                let layerID = "navi-road-event-\(index)"
                let source: MLNShapeSource
                if let existing = style.source(withIdentifier: sourceID) as? MLNShapeSource {
                    existing.shape = feature
                    source = existing
                } else {
                    source = MLNShapeSource(identifier: sourceID, features: [feature], options: nil)
                    style.addSource(source)
                }
                let layer: MLNLineStyleLayer
                if let existing = style.layer(withIdentifier: layerID) as? MLNLineStyleLayer {
                    layer = existing
                } else {
                    layer = MLNLineStyleLayer(identifier: layerID, source: source)
                    style.addLayer(layer)
                }
                let color: UIColor
                switch event.kind {
                case .closure: color = UIColor(red: 0.78, green: 0.08, blue: 0.12, alpha: 1)
                case .warning: color = UIColor(red: 0.92, green: 0.22, blue: 0.10, alpha: 1)
                case .works: color = UIColor(red: 0.98, green: 0.58, blue: 0.04, alpha: 1)
                case .rail: color = UIColor(hex: event.colorHex ?? 0x2563EB)
                }
                layer.lineColor = NSExpression(forConstantValue: color)
                layer.lineWidth = NSExpression(forConstantValue: 7)
                layer.lineOpacity = NSExpression(forConstantValue: 0.94)
                layer.lineCap = NSExpression(forConstantValue: "round")
                layer.lineJoin = NSExpression(forConstantValue: "round")
            }
        }

        func setPins(_ next: [MapLibrePin]) {
            guard pins != next else { return }
            pins = next
            guard styleLoaded, let map, let style = map.style else { return }
            installPins(in: style)
        }

        private func markerImage(for pin: MapLibrePin) -> UIImage {
            let compact = pin.kind == .signal || pin.kind == .plateCamera
            let isWazeReport = pin.id.hasPrefix("waze:")
            // Waze reports use a round, white-rimmed map pin with a small pointer.
            // Keep the pointer tip at the image centre because MapLibre anchors icons centrally.
            let side: CGFloat = isWazeReport ? 48 : (compact ? 26 : 34)
            let inset: CGFloat = 2
            let badgeSide: CGFloat = isWazeReport ? 40 : (compact ? 22 : 30)
            let size = CGSize(width: side, height: side)
            let renderer = UIGraphicsImageRenderer(size: size)
            return renderer.image { _ in
                if isWazeReport {
                    let center = CGPoint(x: side / 2, y: 20)
                    let diameter: CGFloat = 39
                    let circleRect = CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2,
                                            width: diameter, height: diameter)
                    let pointer = UIBezierPath()
                    pointer.move(to: CGPoint(x: center.x - 9, y: 32))
                    pointer.addLine(to: CGPoint(x: center.x, y: 47))
                    pointer.addLine(to: CGPoint(x: center.x + 9, y: 32))
                    pointer.close()
                    UIColor.white.setFill()
                    pointer.fill()
                    UIBezierPath(ovalIn: circleRect).fill()
                    pin.color.setFill()
                    UIBezierPath(ovalIn: circleRect.insetBy(dx: 3, dy: 3)).fill()
                    UIColor.white.setStroke()
                    let rim = UIBezierPath(ovalIn: circleRect.insetBy(dx: 1.5, dy: 1.5))
                    rim.lineWidth = 3
                    rim.stroke()
                } else {
                    let badge = UIBezierPath(roundedRect: CGRect(x: inset, y: inset, width: badgeSide, height: badgeSide),
                                             cornerRadius: compact ? 7 : 10)
                    UIColor.white.setFill()
                    badge.fill()
                    UIColor.black.withAlphaComponent(0.10).setStroke()
                    badge.lineWidth = 1
                    badge.stroke()
                }

                if pin.kind == .speedCamera {
                    // Use the dedicated camera artwork. A missing SF Symbol must never
                    // turn a speed camera into the generic blue exclamation mark.
                    MapIcons.speedCamera().draw(in: CGRect(x: 6, y: 6, width: 22, height: 22))
                } else if pin.kind == .speedLimit, let value = pin.glyphText {
                    let signRect = CGRect(x: 6, y: 6, width: 22, height: 22)
                    UIColor.white.setFill()
                    UIBezierPath(ovalIn: signRect).fill()
                    UIColor(red: 0.86, green: 0.10, blue: 0.14, alpha: 1).setStroke()
                    let ring = UIBezierPath(ovalIn: signRect.insetBy(dx: 1, dy: 1))
                    ring.lineWidth = 2.5
                    ring.stroke()
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: value.count > 2 ? 9 : 11, weight: .heavy),
                        .foregroundColor: UIColor.black
                    ]
                    let text = value as NSString
                    let rect = text.boundingRect(with: CGSize(width: 22, height: 14), options: .usesLineFragmentOrigin,
                                                 attributes: attrs, context: nil)
                    text.draw(at: CGPoint(x: (size.width - rect.width) / 2, y: (size.height - rect.height) / 2), withAttributes: attrs)
                } else if let text = pin.glyphText {
                    // Waze report pictograms use Apple's full-colour emoji font; this avoids
                    // missing SF Symbols silently becoming the same generic warning icon.
                    let glyphFont = isWazeReport
                        ? (UIFont(name: "AppleColorEmoji", size: 22) ?? UIFont.systemFont(ofSize: 20))
                        : UIFont.systemFont(ofSize: 16, weight: .bold)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: glyphFont,
                        .foregroundColor: pin.color
                    ]
                    let value = text as NSString
                    let rect = value.boundingRect(with: size, options: .usesLineFragmentOrigin, attributes: attrs, context: nil)
                    let origin = isWazeReport
                        ? CGPoint(x: (size.width - rect.width) / 2, y: 20 - rect.height / 2)
                        : CGPoint(x: (size.width - rect.width) / 2, y: (size.height - rect.height) / 2)
                    value.draw(at: origin, withAttributes: attrs)
                } else {
                    let symbolSize: CGFloat = compact ? 13 : 16
                    let symbolSide: CGFloat = compact ? 16 : 20
                    let symbolOrigin: CGFloat = compact ? 5 : 7
                    let configuration = UIImage.SymbolConfiguration(pointSize: symbolSize, weight: .semibold)
                    // Unknown symbols get a neutral location glyph, never a false hazard marker.
                    let symbol = UIImage(systemName: pin.symbolName, withConfiguration: configuration)
                        ?? UIImage(systemName: "mappin.circle.fill", withConfiguration: configuration)
                    symbol?.withTintColor(pin.color, renderingMode: .alwaysOriginal)
                        .draw(in: CGRect(x: symbolOrigin, y: symbolOrigin, width: symbolSide, height: symbolSide))
                }
            }
        }

        private func installPins(in style: MLNStyle) {
            guard !pins.isEmpty else {
                if let layer = style.layer(withIdentifier: "navi-pins-icons") { style.removeLayer(layer) }
                if let source = style.source(withIdentifier: pinSourceID) { style.removeSource(source) }
                return
            }

            // Marker artwork is immutable between style reloads. Register each image once,
            // rather than redrawing every icon whenever the vehicle GPS coordinate changes.
            for pin in pins where !installedPinImages.contains(pin.imageName) {
                style.setImage(markerImage(for: pin), forName: pin.imageName)
                installedPinImages.insert(pin.imageName)
            }

            let features: [MLNPointFeature] = pins.map { pin in
                let feature = MLNPointFeature()
                feature.coordinate = pin.coordinate
                feature.attributes = ["id": pin.id, "kind": pin.kind.rawValue,
                                      "icon": pin.imageName, "title": pin.title,
                                      "heading": pin.heading]
                return feature
            }

            if let source = style.source(withIdentifier: pinSourceID) as? MLNShapeSource {
                // Update feature data in place; keep the symbol layer alive across GPS ticks.
                source.shape = MLNShapeCollectionFeature(shapes: features)
            } else {
                let source = MLNShapeSource(identifier: pinSourceID, features: features, options: nil)
                style.addSource(source)
                let icons = MLNSymbolStyleLayer(identifier: "navi-pins-icons", source: source)
                icons.iconImageName = NSExpression(forKeyPath: "icon")
                icons.iconRotation = NSExpression(forKeyPath: "heading")
                icons.iconAllowsOverlap = NSExpression(forConstantValue: true)
                icons.iconIgnoresPlacement = NSExpression(forConstantValue: true)
                icons.iconAnchor = NSExpression(forConstantValue: "center")
                icons.iconScale = NSExpression(forConstantValue: 1)
                style.addLayer(icons)
            }
        }

        private func installRoutes(in style: MLNStyle) {
            // Keep style layers alive while GPS progress advances. Updating a source shape
            // is far cheaper than removing and recreating the entire route every location fix.
            let activeCount = min(routes.count, 8)
            if activeCount < 8 {
                for index in activeCount..<8 {
                    let suffix = String(index)
                    if let layer = style.layer(withIdentifier: "\(routePrefix)-\(suffix)") { style.removeLayer(layer) }
                    if let source = style.source(withIdentifier: "\(routePrefix)-source-\(suffix)") { style.removeSource(source) }
                }
            }
            for (index, line) in routes.prefix(8).enumerated() where line.count > 1 {
                var coordinates = line
                let feature = MLNPolylineFeature(coordinates: &coordinates, count: UInt(coordinates.count))
                feature.attributes = ["routeIndex": index]
                let sourceID = "\(routePrefix)-source-\(index)"
                let layerID = "\(routePrefix)-\(index)"
                if let source = style.source(withIdentifier: sourceID) as? MLNShapeSource {
                    source.shape = feature
                } else {
                    let source = MLNShapeSource(identifier: sourceID, features: [feature], options: nil)
                    style.addSource(source)
                    style.addLayer(MLNLineStyleLayer(identifier: layerID, source: source))
                }
                let selected = hasSelectedRoute && index == routes.count - 1
                if let layer = style.layer(withIdentifier: layerID) as? MLNLineStyleLayer {
                    layer.lineColor = NSExpression(forConstantValue: selected
                        ? UIColor(red: 0.12, green: 0.72, blue: 0.48, alpha: 0.96)
                        : UIColor(red: 0.28, green: 0.58, blue: 0.82, alpha: 0.62))
                    layer.lineWidth = NSExpression(forConstantValue: selected ? 4.8 : 2.6)
                    layer.lineCap = NSExpression(forConstantValue: "round")
                    layer.lineJoin = NSExpression(forConstantValue: "round")
                }
            }
        }
    }
}
