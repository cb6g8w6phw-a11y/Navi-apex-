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

/// MapLibre map surface. Route alternatives are drawn first and the selected route is
/// drawn last, so its higher-contrast casing and green stroke remain visible above them.
struct MapLibreBaseMap: UIViewRepresentable {
    var style: NaviMapStyle = .liberty
    var initialCenter = CLLocationCoordinate2D(latitude: 51.1657, longitude: 10.4515)
    var initialZoom: Double = 5.2
    var showsUserLocation = true
    var routeCoordinates: [CLLocationCoordinate2D] = []
    var alternativeRoutes: [[CLLocationCoordinate2D]] = []
    var followsUser = false
    var userCoordinate: CLLocationCoordinate2D?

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
        context.coordinator.setRoutes(selected: routeCoordinates, alternatives: alternativeRoutes)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.map = map
        map.showsUserLocation = showsUserLocation
        if map.styleURL != style.styleURL {
            coordinator.beginStyleReload()
            map.styleURL = style.styleURL
        }
        coordinator.setRoutes(selected: routeCoordinates, alternatives: alternativeRoutes)
        if followsUser, let userCoordinate {
            map.setCenter(userCoordinate, zoomLevel: max(map.zoomLevel, 15), direction: map.direction, animated: true)
        }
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
        userCoordinate: CLLocationCoordinate2D? = nil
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
            followsUser: followsUser,
            userCoordinate: userCoordinate
        )
    }

    private static func coordinates(for route: Route) -> [CLLocationCoordinate2D] {
        route.polyline.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        weak var map: MLNMapView?
        private var routes: [[CLLocationCoordinate2D]] = []
        private var hasSelectedRoute = false
        private let routePrefix = "navi-route"
        private var styleLoaded = false

        func beginStyleReload() {
            styleLoaded = false
        }

        func setRoutes(selected: [CLLocationCoordinate2D], alternatives: [[CLLocationCoordinate2D]]) {
            // Keep the selected route last so it is rendered above alternatives.
            let validAlternatives = Array(alternatives.filter { $0.count > 1 }.prefix(7))
            let next = validAlternatives + (selected.count > 1 ? [selected] : [])
            guard !sameRoutes(routes, next), hasSelectedRoute != (selected.count > 1) else { return }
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
            installRoutes(in: style)
        }

        private func installRoutes(in style: MLNStyle) {
            // Remove the previous generation completely, including its shape sources.
            for index in 0..<8 {
                let suffix = String(index)
                if let layer = style.layer(withIdentifier: "\(routePrefix)-\(suffix)") {
                    style.removeLayer(layer)
                }
                if let casing = style.layer(withIdentifier: "\(routePrefix)-casing-\(suffix)") {
                    style.removeLayer(casing)
                }
                if let source = style.source(withIdentifier: "\(routePrefix)-source-\(suffix)") {
                    style.removeSource(source)
                }
            }

            for (index, line) in routes.prefix(8).enumerated() where line.count > 1 {
                var coordinates = line
                let feature = MLNPolylineFeature(coordinates: &coordinates, count: UInt(coordinates.count))
                let source = MLNShapeSource(
                    identifier: "\(routePrefix)-source-\(index)",
                    features: [feature],
                    options: nil
                )
                style.addSource(source)

                let selected = hasSelectedRoute && index == routes.count - 1
                let casing = MLNLineStyleLayer(
                    identifier: "\(routePrefix)-casing-\(index)",
                    source: source
                )
                casing.lineColor = NSExpression(forConstantValue: UIColor(
                    red: selected ? 0.02 : 0.08,
                    green: selected ? 0.20 : 0.25,
                    blue: selected ? 0.15 : 0.48,
                    alpha: selected ? 1 : 0.82
                ))
                casing.lineWidth = NSExpression(forConstantValue: selected ? 12 : 8)
                casing.lineCap = NSExpression(forConstantValue: "round")
                casing.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(casing)

                let route = MLNLineStyleLayer(
                    identifier: "\(routePrefix)-\(index)",
                    source: source
                )
                route.lineColor = NSExpression(forConstantValue: selected
                    ? UIColor(red: 0.0, green: 0.90, blue: 0.46, alpha: 1)
                    : UIColor(red: 0.24, green: 0.62, blue: 0.96, alpha: 0.88))
                route.lineWidth = NSExpression(forConstantValue: selected ? 7 : 4)
                route.lineCap = NSExpression(forConstantValue: "round")
                route.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(route)
            }
        }
    }
}
