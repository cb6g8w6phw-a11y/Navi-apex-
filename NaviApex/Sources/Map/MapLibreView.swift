import CoreLocation
import MapLibre
import SwiftUI

struct MapLibreView: UIViewRepresentable {
    let location: CLLocation?
    let followsUser: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView(
            frame: .zero,
            styleURL: MapStyleProvider.developmentStyleURL
        )
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.userTrackingMode = .none
        mapView.setCenter(
            CLLocationCoordinate2D(latitude: 52.13, longitude: 11.62),
            zoomLevel: 5.5,
            animated: false
        )
        mapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        guard followsUser, let location else { return }

        let shouldCenter: Bool
        if let previous = context.coordinator.lastCenteredLocation {
            shouldCenter = location.distance(from: previous) > 15
        } else {
            shouldCenter = true
        }

        guard shouldCenter else { return }
        context.coordinator.lastCenteredLocation = location
        mapView.setCenter(
            location.coordinate,
            zoomLevel: max(mapView.zoomLevel, 15.5),
            animated: true
        )
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var lastCenteredLocation: CLLocation?
    }
}
