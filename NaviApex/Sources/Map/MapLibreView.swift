import CoreLocation
import MapLibre
import SwiftUI

struct MapLibreView: UIViewRepresentable {
    let location: CLLocation?
    let followsUser: Bool
    let recenterToken: Int
    let reports: [RoadReport]
    let fuelStations: [FuelStation]
    let preferredFuelKind: FuelKind
    let maxFuelStationsToShow: Int
    let destination: PlaceSearchResult?
    let route: RouteOption?
    let onSelectReport: (RoadReport) -> Void
    let onLongPressMap: (CLLocationCoordinate2D) -> Void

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
        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.55
        longPress.allowableMovement = 14
        longPress.cancelsTouchesInView = false
        longPress.delegate = context.coordinator
        mapView.addGestureRecognizer(longPress)
        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        context.coordinator.onSelectReport = onSelectReport
        context.coordinator.onLongPressMap = onLongPressMap
        context.coordinator.updateTrafficFlowLayer(on: mapView, apiKey: try? TomTomAPIKeyStore().load())
        updateRouteAnnotation(route, on: mapView, coordinator: context.coordinator)
        updateReportAnnotations(on: mapView, coordinator: context.coordinator)
        updateFuelAnnotations(on: mapView, coordinator: context.coordinator)
        updateDestinationAnnotation(destination, on: mapView, coordinator: context.coordinator)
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

    private func updateRouteAnnotation(_ route: RouteOption?, on mapView: MLNMapView, coordinator: Coordinator) {
        guard coordinator.lastRouteID != route?.id else { return }
        if let previous = coordinator.routePolyline {
            mapView.removeAnnotation(previous)
            coordinator.routePolyline = nil
        }
        coordinator.lastRouteID = route?.id
        guard let route, route.coordinates.count > 1 else { return }
        var coordinates = route.coordinates
        let line = MLNPolyline(coordinates: &coordinates, count: UInt(coordinates.count))
        coordinator.routePolyline = line
        mapView.addAnnotation(line)

        let latitudes = coordinates.map(\.latitude)
        let longitudes = coordinates.map(\.longitude)
        guard let south = latitudes.min(),
              let north = latitudes.max(),
              let west = longitudes.min(),
              let east = longitudes.max() else { return }
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: south, longitude: west),
            ne: CLLocationCoordinate2D(latitude: north, longitude: east)
        )
        mapView.setVisibleCoordinateBounds(
            bounds,
            edgePadding: UIEdgeInsets(top: 115, left: 42, bottom: 340, right: 42),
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

    private func updateDestinationAnnotation(
        _ destination: PlaceSearchResult?,
        on mapView: MLNMapView,
        coordinator: Coordinator
    ) {
        guard let destination else {
            if let annotation = coordinator.destinationAnnotation {
                mapView.removeAnnotation(annotation)
                coordinator.destinationAnnotation = nil
            }
            coordinator.lastDestinationID = nil
            return
        }

        guard coordinator.lastDestinationID != destination.id else { return }

        if let previous = coordinator.destinationAnnotation {
            mapView.removeAnnotation(previous)
        }

        let annotation = MLNPointAnnotation()
        annotation.coordinate = CLLocationCoordinate2D(
            latitude: destination.latitude,
            longitude: destination.longitude
        )
        annotation.title = destination.title
        annotation.subtitle = destination.subtitle
        coordinator.destinationAnnotation = annotation
        coordinator.lastDestinationID = destination.id
        mapView.addAnnotation(annotation)
        mapView.setCenter(annotation.coordinate, zoomLevel: 15.5, animated: true)
    }

    private func updateFuelAnnotations(on mapView: MLNMapView, coordinator: Coordinator) {
        let visibleStations = fuelStations
            .compactMap { station -> (FuelStation, FuelPrice)? in
                guard let price = station.price(for: preferredFuelKind) else { return nil }
                return (station, price)
            }
            .sorted { $0.1.pricePerLiter < $1.1.pricePerLiter }
            .prefix(max(0, maxFuelStationsToShow))
            .map { $0.0 }
        let incoming = Dictionary(uniqueKeysWithValues: visibleStations.map { ($0.id, $0) })
        let removedIDs = coordinator.fuelAnnotations.keys.filter { id in
            guard let existing = coordinator.fuelAnnotations[id], let updated = incoming[id],
                  let updatedPrice = updated.price(for: preferredFuelKind) else { return true }
            return existing.station != updated || existing.fuelKind != preferredFuelKind || existing.price != updatedPrice
        }
        for id in removedIDs {
            if let annotation = coordinator.fuelAnnotations.removeValue(forKey: id) {
                mapView.removeAnnotation(annotation)
            }
        }
        let additions = visibleStations.compactMap { station -> FuelStationAnnotation? in
            guard coordinator.fuelAnnotations[station.id] == nil,
                  station.price(for: preferredFuelKind) != nil else { return nil }
            return FuelStationAnnotation(station: station, fuelKind: preferredFuelKind)
        }
        for annotation in additions { coordinator.fuelAnnotations[annotation.station.id] = annotation }
        if !additions.isEmpty { mapView.addAnnotations(additions) }
    }

    final class Coordinator: NSObject, MLNMapViewDelegate, UIGestureRecognizerDelegate {
        var lastCenteredLocation: CLLocation?
        var wasFollowingUser = true
        var lastRecenterToken = 0
        var reportAnnotations: [UUID: RoadReportAnnotation] = [:]
        var fuelAnnotations: [String: FuelStationAnnotation] = [:]
        var destinationAnnotation: MLNPointAnnotation?
        var lastDestinationID: String?
        var routePolyline: MLNPolyline?
        var lastRouteID: String?
        var onSelectReport: ((RoadReport) -> Void)?
        var onLongPressMap: ((CLLocationCoordinate2D) -> Void)?
        private var trafficFlowAPIKey: String?
        private var pendingTrafficFlowAPIKey: String?
        private weak var trafficFlowStyle: MLNStyle?
        private var trafficFlowSource: MLNRasterTileSource?
        private var trafficFlowLayer: MLNRasterStyleLayer?

        func updateTrafficFlowLayer(on mapView: MLNMapView, apiKey: String?) {
            pendingTrafficFlowAPIKey = apiKey
            guard let style = mapView.style else { return }
            if trafficFlowStyle !== style {
                trafficFlowStyle = style
                trafficFlowSource = nil
                trafficFlowLayer = nil
                trafficFlowAPIKey = nil
            }
            guard trafficFlowAPIKey != apiKey else { return }
            if let layer = trafficFlowLayer { style.removeLayer(layer) }
            if let source = trafficFlowSource { style.removeSource(source) }
            trafficFlowLayer = nil
            trafficFlowSource = nil
            trafficFlowAPIKey = apiKey
            guard let apiKey, !apiKey.isEmpty,
                  let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return }

            let template = "https://api.tomtom.com/maps/orbis/traffic/flow/raster/tile/{z}/{x}/{y}?apiVersion=1&key=\(encodedKey)&style=dark&tileSize=256"
            let source = MLNRasterTileSource(
                identifier: "navi-apex-tomtom-flow-source",
                tileURLTemplates: [template],
                options: nil
            )
            style.addSource(source)
            let layer = MLNRasterStyleLayer(
                identifier: "navi-apex-tomtom-flow-layer",
                source: source
            )
            layer.rasterOpacity = NSExpression(forConstantValue: 0.88)
            if let firstSymbolLayer = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
                style.insertLayer(layer, below: firstSymbolLayer)
            } else {
                style.addLayer(layer)
            }
            trafficFlowSource = source
            trafficFlowLayer = layer
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            updateTrafficFlowLayer(on: mapView, apiKey: pendingTrafficFlowAPIKey)
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let mapView = gesture.view as? MLNMapView else { return }
            let point = gesture.location(in: mapView)
            onLongPressMap?(mapView.convert(point, toCoordinateFrom: mapView))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }

        func mapView(_ mapView: MLNMapView, strokeColorForShapeAnnotation annotation: MLNShape) -> UIColor {
            UIColor(red: 0.22, green: 0.78, blue: 1.0, alpha: 0.96)
        }

        func mapView(_ mapView: MLNMapView, lineWidthForShapeAnnotation annotation: MLNShape) -> CGFloat { 6 }

        func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
            if let fuel = annotation as? FuelStationAnnotation {
                let view = FuelStationAnnotationView(annotation: fuel, reuseIdentifier: "fuel-station-price")
                view.configure(for: fuel)
                return view
            }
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
