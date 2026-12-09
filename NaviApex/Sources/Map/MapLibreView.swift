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
            CLLocationCoordinate2D(latitude: 51.1657, longitude: 10.4515),
            zoomLevel: 5.2,
            animated: false
        )
        mapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        if followsUser != context.coordinator.wasFollowingUser {
            context.coordinator.wasFollowingUser = followsUser
            if followsUser {
                context.coordinator.lastCenteredLocation = nil
            }
        }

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
        var wasFollowingUser = true
    }
}
