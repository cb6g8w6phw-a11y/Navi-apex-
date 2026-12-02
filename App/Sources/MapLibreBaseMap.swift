import CoreLocation
import MapLibre
import SwiftUI
import UIKit

/// Public, keyless vector styles used by the MapLibre renderer.
/// Keep providers centralized so a regional fallback can be selected without changing views.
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

/// A small MapLibre host used by the staged migration. The existing MapKit coordinator
/// remains the production map until its annotations, overlays, camera and gesture handling
/// have been ported; this view is deliberately isolated so the new SDK can be built and tested.
struct MapLibreBaseMap: UIViewRepresentable {
    var style: NaviMapStyle = .liberty
    var initialCenter: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: 51.1657, longitude: 10.4515)
    var initialZoom: Double = 5.2
    var showsUserLocation = true

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: style.styleURL)
        map.delegate = context.coordinator
        map.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        map.logoView.isHidden = false
        map.attributionButton.isHidden = false
        map.showsUserLocation = showsUserLocation
        map.compassView.isHidden = false
        map.setCenter(initialCenter, zoomLevel: initialZoom, animated: false)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        if map.styleURL != style.styleURL {
            map.styleURL = style.styleURL
        }
        map.showsUserLocation = showsUserLocation
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MLNMapViewDelegate {}
}
