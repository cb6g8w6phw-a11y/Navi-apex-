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

/// MapLibre map surface with a high-contrast route layer.
/// This is the rendering component for the MapKit migration; app interactions and
/// annotations are ported into it in the following integration step.
struct MapLibreBaseMap: UIViewRepresentable {
    var style: NaviMapStyle = .liberty
    var initialCenter = CLLocationCoordinate2D(latitude: 51.1657, longitude: 10.4515)
    var initialZoom: Double = 5.2
    var showsUserLocation = true
    var routeCoordinates: [CLLocationCoordinate2D] = []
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
        context.coordinator.setRoute(routeCoordinates)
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
        coordinator.setRoute(routeCoordinates)
        if followsUser, let userCoordinate {
            map.setCenter(userCoordinate, zoomLevel: max(map.zoomLevel, 15), direction: map.direction, animated: true)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        weak var map: MLNMapView?
        private var routeCoordinates: [CLLocationCoordinate2D] = []
        private let casingID = "navi-route-casing"
        private let routeID = "navi-route"
        private var styleLoaded = false

        func beginStyleReload() {
            styleLoaded = false
        }

        func setRoute(_ coordinates: [CLLocationCoordinate2D]) {
            guard !sameRoute(routeCoordinates, coordinates) else { return }
            routeCoordinates = coordinates
            guard styleLoaded, let map, let style = map.style else { return }
            installRoute(in: style)
        }

        private func sameRoute(_ lhs: [CLLocationCoordinate2D], _ rhs: [CLLocationCoordinate2D]) -> Bool {
            guard lhs.count == rhs.count else { return false }
            return zip(lhs, rhs).allSatisfy {
                abs($0.latitude - $1.latitude) < 0.0000001 &&
                abs($0.longitude - $1.longitude) < 0.0000001
            }
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            styleLoaded = true
            installRoute(in: style)
        }

        private func installRoute(in style: MLNStyle) {
            if let layer = style.layer(withIdentifier: routeID) { style.removeLayer(layer) }
            if let layer = style.layer(withIdentifier: casingID) { style.removeLayer(layer) }
            if let old = style.source(withIdentifier: "navi-route-source") {
                style.removeSource(old)
            }
            guard routeCoordinates.count > 1 else { return }

            var coordinates = routeCoordinates
            let feature = MLNPolylineFeature(coordinates: &coordinates, count: UInt(coordinates.count))
            let source = MLNShapeSource(identifier: "navi-route-source", features: [feature], options: nil)
            style.addSource(source)

            let casing = MLNLineStyleLayer(identifier: casingID, source: source)
            casing.lineColor = NSExpression(forConstantValue: UIColor(red: 0.02, green: 0.20, blue: 0.15, alpha: 1))
            casing.lineWidth = NSExpression(forConstantValue: 12)
            casing.lineCap = NSExpression(forConstantValue: "round")
            casing.lineJoin = NSExpression(forConstantValue: "round")
            style.addLayer(casing)

            let route = MLNLineStyleLayer(identifier: routeID, source: source)
            route.lineColor = NSExpression(forConstantValue: UIColor(red: 0.0, green: 0.90, blue: 0.46, alpha: 1))
            route.lineWidth = NSExpression(forConstantValue: 7)
            route.lineCap = NSExpression(forConstantValue: "round")
            route.lineJoin = NSExpression(forConstantValue: "round")
            style.addLayer(route)
        }
    }
}
