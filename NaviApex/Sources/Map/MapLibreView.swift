import CoreLocation
import MapLibre
import SwiftUI

struct MapLibreView: UIViewRepresentable {
    let location: CLLocation?
    let followsUser: Bool
    let recenterToken: Int
    let reports: [RoadReport]
    let onSelectReport: (RoadReport) -> Void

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
        context.coordinator.onSelectReport = onSelectReport
        updateReportAnnotations(on: mapView, coordinator: context.coordinator)
        let requestedRecenter = recenterToken != context.coordinator.lastRecenterToken
        if requestedRecenter {
            context.coordinator.lastRecenterToken = recenterToken
            context.coordinator.lastCenteredLocation = nil
        }

        if followsUser != context.coordinator.wasFollowingUser {
            context.coordinator.wasFollowingUser = followsUser
            if followsUser {
                context.coordinator.lastCenteredLocation = nil
            }
        }

        guard followsUser, let location else { return }

        let shouldCenter: Bool
        if requestedRecenter {
            shouldCenter = true
        } else if let previous = context.coordinator.lastCenteredLocation {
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

    private func updateReportAnnotations(on mapView: MLNMapView, coordinator: Coordinator) {
        let incoming = Dictionary(uniqueKeysWithValues: reports.map { ($0.id, $0) })
        let removedIDs = coordinator.reportAnnotations.keys.filter { id in
            guard let existing = coordinator.reportAnnotations[id],
                  let updated = incoming[id] else { return true }
            return existing.report != updated
        }
        for id in removedIDs {
            if let annotation = coordinator.reportAnnotations.removeValue(forKey: id) {
                mapView.removeAnnotation(annotation)
            }
        }

        let additions = reports
            .filter { coordinator.reportAnnotations[$0.id] == nil }
            .map(RoadReportAnnotation.init(report:))
        for annotation in additions {
            coordinator.reportAnnotations[annotation.report.id] = annotation
        }
        if !additions.isEmpty {
            mapView.addAnnotations(additions)
        }
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var lastCenteredLocation: CLLocation?
        var wasFollowingUser = true
        var lastRecenterToken = 0
        var reportAnnotations: [UUID: RoadReportAnnotation] = [:]
        var onSelectReport: ((RoadReport) -> Void)?

        func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
            guard let report = annotation as? RoadReportAnnotation else { return nil }
            let view = RoadReportAnnotationView(annotation: report, reuseIdentifier: "road-report-\(report.report.type.rawValue)")
            view.configure(for: report.report)
            return view
        }

        func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
            guard let report = annotation as? RoadReportAnnotation else { return }
            onSelectReport?(report.report)
            mapView.deselectAnnotation(annotation, animated: true)
        }
    }
}
