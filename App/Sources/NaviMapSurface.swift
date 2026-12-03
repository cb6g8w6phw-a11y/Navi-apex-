import CoreLocation
import MapKit
import SwiftUI

/// The production map surface. MapLibre draws the visible basemap, route alternatives and live pins.
/// The transparent MapKit compatibility view remains mounted underneath for existing location,
/// camera, road-event and legacy selection services while those integrations are migrated.
struct NaviMapSurface: View {
    @ObservedObject var model: AppModel
    @ObservedObject var settings: AppSettings
    let dark: Bool

    @State private var highwayCameras: [HighwayCamera] = []
    @State private var pickedHighwayCamera: HighwayCamera?

    private var activeRoutes: [Route] {
        if let nav = model.nav { return [nav.route] }
        return model.directions?.current ?? []
    }

    private var selectedRouteIndex: Int {
        model.nav == nil ? (model.directions?.selected ?? 0) : 0
    }

    private var liveWaze: [WazeAlert] {
        guard settings.waze, settings.wazeOnMap else { return [] }
        let all = model.wazeLiveAlerts + (model.nav?.liveAlerts ?? []).filter { extra in
            !model.wazeLiveAlerts.contains(where: { $0.id == extra.id })
        }
        guard model.map?.zoomLevel ?? 0 >= 11 else { return [] }
        return all.filter { alert in
            settings.shows(alert) &&
            (settings.wazeMaxAge == 0 || Date().timeIntervalSince(alert.reportedAt) <= Double(settings.wazeMaxAge * 60))
        }
    }

    private var trafficSegments: [MapLibreTrafficSegment] {
        guard settings.traffic, let route = selectedRoute, route.polyline.count > 1 else { return [] }
        let spans = route.trafficSpans + (model.nav?.jamSpans ?? [])
        guard !spans.isEmpty else { return [] }
        let cumulative = Geo.cumulative(route.polyline)
        let total = cumulative.last ?? 0
        let progress = model.nav?.progress?.alongMeters ?? 0
        return spans.enumerated().compactMap { index, span in
            let start = max(span.startMeters, progress)
            guard span.level > 0, span.lengthMeters > 25, start < total,
                  span.startMeters + span.lengthMeters > progress else { return nil }
            let slice = Geo.routeSlice(
                route.polyline,
                from: start,
                to: min(total, span.startMeters + span.lengthMeters),
                cumulative: cumulative
            )
            guard slice.count > 1 else { return nil }
            return MapLibreTrafficSegment(
                id: "\(route.id.uuidString)-\(index)",
                coordinates: slice.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) },
                level: span.level
            )
        }
    }

    private var mapAreas: [MapLibrePolygonArea] {
        var areas: [MapLibrePolygonArea] = []
        if let city = CityAtlas.shared.cityDrawing, !city.rings.isEmpty {
            areas.append(MapLibrePolygonArea(id: "city-outlines", rings: city.rings, isZone: false))
        }
        if let zones = CityAtlas.shared.zoneDrawing, !zones.rings.isEmpty {
            areas.append(MapLibrePolygonArea(id: "low-emission-zones", rings: zones.rings, isZone: true))
        }
        return areas
    }

    private var visibleRoadEvents: [RoadEvent] {
        guard settings.traffic, (model.map?.zoomLevel ?? 0) >= 8 else { return [] }
        guard let bounds = model.map?.visibleCoordinateBounds else { return RoadEvents.shared.events }
        return RoadEvents.shared.events.filter { event in
            let p = event.location
            return (p.lat >= bounds.sw.latitude - 0.15 && p.lat <= bounds.ne.latitude + 0.15 &&
                    p.lng >= bounds.sw.longitude - 0.15 && p.lng <= bounds.ne.longitude + 0.15) ||
                event.line.contains { point in
                    point.lat >= bounds.sw.latitude - 0.15 && point.lat <= bounds.ne.latitude + 0.15 &&
                    point.lng >= bounds.sw.longitude - 0.15 && point.lng <= bounds.ne.longitude + 0.15
                }
        }
    }

    private var visibleRoadCameras: [RoadCamera] {
        guard (model.map?.zoomLevel ?? 0) >= 12 else { return [] }
        guard let bounds = model.map?.visibleCoordinateBounds else { return model.mapRoadCameras }
        return model.mapRoadCameras.filter { camera in
            camera.location.lat >= bounds.sw.latitude - 0.05 && camera.location.lat <= bounds.ne.latitude + 0.05 &&
            camera.location.lng >= bounds.sw.longitude - 0.05 && camera.location.lng <= bounds.ne.longitude + 0.05
        }
    }

    private var visibleFuel: [FuelStation] {
        guard settings.fuelOn, !settings.fuelKey.isEmpty,
              let map = model.map, map.zoomLevel >= 10, RoadEvents.covers(map.centerCoordinate) else { return [] }
        let bounds = map.visibleCoordinateBounds
        return (FuelPrices.shared.stations + FuelPrices.shared.ahead)
            .filter { $0.open && $0.location.lat >= bounds.sw.latitude - 0.02 &&
                $0.location.lat <= bounds.ne.latitude + 0.02 &&
                $0.location.lng >= bounds.sw.longitude - 0.02 &&
                $0.location.lng <= bounds.ne.longitude + 0.02 }
            .sorted { $0.price < $1.price }
            .prefix(max(1, settings.fuelCount))
            .map { $0 }
    }

    private var visibleHighwayCameras: [HighwayCamera] {
        guard (model.map?.zoomLevel ?? 0) >= 12 else { return [] }
        guard let bounds = model.map?.visibleCoordinateBounds else { return highwayCameras }
        return highwayCameras.filter { camera in
            camera.lat >= bounds.sw.latitude - 0.05 && camera.lat <= bounds.ne.latitude + 0.05 &&
            camera.lng >= bounds.sw.longitude - 0.05 && camera.lng <= bounds.ne.longitude + 0.05
        }
    }

    private var roadLines: [MapLibreRoadLine] {
        guard settings.traffic, let map = model.map,
              RoadEvents.covers(map.centerCoordinate), map.zoomLevel >= 8 else { return [] }
        let bounds = map.visibleCoordinateBounds
        func inView(_ point: LatLng) -> Bool {
            point.lat >= bounds.sw.latitude - 0.15 && point.lat <= bounds.ne.latitude + 0.15 &&
            point.lng >= bounds.sw.longitude - 0.15 && point.lng <= bounds.ne.longitude + 0.15
        }
        return RoadEvents.shared.events
            .filter { event in inView(event.location) || event.line.contains(where: inView) }
            .sorted { $0.location.distance(to: LatLng(map.centerCoordinate.latitude, map.centerCoordinate.longitude)) <
                      $1.location.distance(to: LatLng(map.centerCoordinate.latitude, map.centerCoordinate.longitude)) }
            .prefix(80)
            .compactMap { event in
                guard event.line.count > 1 else { return nil }
                let kind: MapLibreRoadLine.Kind
                switch event.kind {
                case .closure: kind = .closure
                case .warning: kind = .warning
                case .roadworks: kind = .works
                }
                return MapLibreRoadLine(
                    id: event.id,
                    coordinates: event.line.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) },
                    kind: kind
                )
            }
    }

    private var routeSignals: [LatLng] {
        guard let route = selectedRoute, route.polyline.count > 1 else { return [] }
        let signals = model.nav?.routeSignals ?? RoadCache.shared.along(route.polyline).signals
        guard let progress = model.nav?.progress?.alongMeters else { return signals }
        let cumulative = Geo.cumulative(route.polyline)
        return signals.filter { Geo.project($0, on: route.polyline, cumulative: cumulative).along >= progress - 20 }
    }

    private var pins: [MapLibrePin] {
        MapLibrePinAdapter.makePins(
            results: model.visibleResults + model.stopPreviews + model.parkingHits + (model.directions?.stops ?? []) + (model.nav?.stops ?? []),
            selected: model.selected ?? model.directions?.destination ?? model.nav?.destination,
            saved: model.nav == nil && model.directions == nil ? settings.saved : [],
            home: model.nav == nil && model.directions == nil ? settings.home : nil,
            work: model.nav == nil && model.directions == nil ? settings.work : nil,
            parking: model.nav == nil && model.directions == nil ? settings.parking : nil,
            waze: liveWaze,
            cameras: visibleHighwayCameras,
            roadCameras: visibleRoadCameras,
            speedCameras: settings.speedCameras,
            plateCameras: settings.plateCameras,
            watchCameras: settings.watchCameras,
            roadEvents: visibleRoadEvents,
            closures: ClosureBoard.shared.items,
            signals: routeSignals,
            user: model.nav == nil ? nil : model.userLatLng,
            userHeading: model.nav?.progress?.routeBearing ?? model.mapHeading,
            route: selectedRoute?.polyline ?? [],
            speedLimits: selectedRoute?.speedLimits.filter { $0.startMeters >= (model.nav?.progress?.alongMeters ?? 0) - 30 } ?? [],
            maneuver: model.nav?.nextManeuver,
            fuel: visibleFuel
        )
    }

    private var initialCenter: CLLocationCoordinate2D {
        model.map?.centerCoordinate ??
            model.location.last?.coordinate ??
            CLLocationCoordinate2D(latitude: 51.1657, longitude: 10.4515)
    }

    private var initialZoom: Double { model.map?.zoomLevel ?? 5.2 }

    /// Changes made by search, selecting a destination, explicit recentering or framing move the MapLibre camera.
    private var cameraRevision: Int {
        // mapTick also changes after every legacy MapKit region update. It must not
        // drive MapLibre's camera, or a pan gesture is immediately overwritten by
        // the compatibility map and can produce an apparent runaway zoom.
        let followStep = model.nav?.following == true
            ? Int((model.nav?.progress?.alongMeters ?? 0) / 8)
            : 0
        let followHeading = model.nav?.following == true
            ? Int(((model.nav?.progress?.routeBearing ?? 0) / 5).rounded())
            : 0
        return (model.selected?.id.hashValue ?? 0)
            &+ (model.directions?.destination.id.hashValue ?? 0)
            &+ (model.nav?.destination.id.hashValue ?? 0)
            &+ (model.directions?.selected ?? 0)
            &+ model.cameraCommandRevision
            &+ followStep
            &+ followHeading
    }

    var body: some View {
        ZStack {
            // Keep the mature location and data-loading pipeline alive during the staged renderer migration.
            VelaMapView(model: model, settings: settings, dark: dark)
                .ignoresSafeArea()
                .opacity(0.001)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            MapLibreBaseMap(
                // Keep the road network readable even when the app chrome is in dark mode.
                style: .liberty,
                initialCenter: initialCenter,
                initialZoom: initialZoom,
                showsUserLocation: model.nav == nil,
                routeCoordinates: remainingRouteCoordinates,
                alternativeRoutes: alternativeRoutes.map { route in
                    route.polyline.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
                },
                trafficSegments: trafficSegments,
                roadLines: roadLines + (settings.transitLines && model.nav == nil ? model.mapRailLines : []),
                areas: mapAreas,
                satelliteEnabled: settings.satellite,
                terrainEnabled: settings.terrain,
                radarEnabled: settings.radarOn,
                radarCacheKey: Int(Date().timeIntervalSince1970 / 300),
                pins: pins,
                followsUser: model.nav?.following ?? false,
                userCoordinate: model.userLatLng.map {
                    CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng)
                },
                cameraCenter: model.nav?.following == true ? nil : initialCenter,
                cameraZoom: initialZoom,
                cameraDirection: model.nav?.progress?.routeBearing ?? model.map?.camera.heading ?? 0,
                cameraRevision: cameraRevision,
                userRecenterCoordinate: model.userRecenterCoordinate.map {
                    CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng)
                },
                userRecenterRevision: model.userRecenterRevision,
                onMapTap: { coordinate in
                    guard model.nav == nil, model.directions == nil else { return }
                    if model.selected != nil {
                        model.closePlace()
                    } else {
                        model.dropPin(at: LatLng(coordinate.latitude, coordinate.longitude))
                    }
                },
                onPinTap: { id in
                    if id.hasPrefix("waze:"),
                       let alert = (model.wazeLiveAlerts + (model.nav?.liveAlerts ?? []))
                        .first(where: { "waze:\($0.id)" == id }) {
                        model.wazeInfo = alert
                    } else if id.hasPrefix("road-event:"),
                              let event = RoadEvents.shared.events.first(where: { "road-event:\($0.id)" == id }) {
                        model.roadInfo = event
                    } else if id.hasPrefix("user-closure:"),
                              let event = ClosureBoard.shared.event(id: String(id.dropFirst("user-closure:".count))) {
                        model.roadInfo = event
                    } else if id.hasPrefix("fuel:"),
                              let station = FuelPrices.shared.stations.first(where: { "fuel:\($0.id)" == id }) {
                        model.fuelInfo = station
                    } else if id.hasPrefix("highway-camera:"),
                              let camera = highwayCameras.first(where: { "highway-camera:\($0.id)" == id }) {
                        pickedHighwayCamera = camera
                    } else if id.hasPrefix("road-camera:"),
                              let camera = model.mapRoadCameras.first(where: { "road-camera:\($0.id)" == id }) {
                        let detail = camera.kind == .speed
                            ? "Fotoradar" + (camera.maxspeedKmh.map { " · \(Int($0)) km/h" } ?? "")
                            : (camera.kind == .plate ? "Czytnik tablic" : "Monitoring")
                        model.notice = detail + (camera.operatorName.map { " · \($0)" } ?? "")
                    } else if id.hasPrefix("signal:") || id.hasPrefix("speed-limit:") || id.hasPrefix("maneuver:") {
                        model.notice = pins.first(where: { $0.id == id })?.title
                    } else if id.hasPrefix("result:") {
                        let placeID = String(id.dropFirst("result:".count))
                        let places = model.visibleResults + model.stopPreviews + model.parkingHits
                            + (model.directions?.stops ?? []) + (model.nav?.stops ?? [])
                        if let place = places.first(where: { $0.id == placeID }) {
                            model.openDirections(to: place)
                        }
                    } else if id.hasPrefix("saved:") {
                        let placeID = String(id.dropFirst("saved:".count))
                        if let place = model.myPlace(placeID) {
                            model.openDirections(to: place)
                        }
                    } else if id.hasPrefix("selected:") {
                        let placeID = String(id.dropFirst("selected:".count))
                        let places = [model.selected, model.directions?.destination, model.nav?.destination].compactMap { $0 }
                        if let place = places.first(where: { $0.id == placeID }) {
                            model.select(place)
                        }
                    }
                },
                onRouteTap: { displayedIndex in
                    guard model.nav == nil, model.directions != nil else { return }
                    let alternatives = alternativeRoutes
                    guard alternatives.indices.contains(displayedIndex),
                          let routeIndex = activeRoutes.firstIndex(where: { $0.id == alternatives[displayedIndex].id }) else { return }
                    model.selectRoute(routeIndex)
                },
                onMapLongPress: { coordinate in
                    guard model.nav == nil, model.directions == nil else { return }
                    model.dropPin(at: LatLng(coordinate.latitude, coordinate.longitude))
                },
                onCameraChange: { center, zoom, direction in
                    syncLegacyViewport(center: center, zoom: zoom, direction: direction)
                },
                onUserGesture: {
                    if let nav = model.nav { nav.following = false }
                }
            )
            .ignoresSafeArea()
        }
        .task {
            highwayCameras = await HighwayCameras.load(near: model.userLatLng)
        }
        .sheet(item: $pickedHighwayCamera) { camera in
            LiveCameraShot(camera: camera)
        }
    }

    private var selectedRoute: Route? {
        guard activeRoutes.indices.contains(selectedRouteIndex) else { return activeRoutes.first }
        return activeRoutes[selectedRouteIndex]
    }

    private var remainingRouteCoordinates: [CLLocationCoordinate2D] {
        guard let route = selectedRoute else { return [] }
        let line = model.nav?.progress.map {
            Geo.routeSlice(route.polyline, from: $0.alongMeters, to: Geo.length(route.polyline))
        } ?? route.polyline
        return line.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
    }

    private var alternativeRoutes: [Route] {
        guard let selectedRoute else { return activeRoutes.filter { $0.polyline.count > 1 } }
        return activeRoutes.filter { $0.id != selectedRoute.id && $0.polyline.count > 1 }
    }

    /// Keeps the existing AppModel viewport, Waze refresh and route framing logic aligned with MapLibre.
    private func syncLegacyViewport(center: CLLocationCoordinate2D, zoom: Double, direction: CLLocationDirection) {
        guard let map = model.map, map.bounds.width > 0 else { return }
        let latitude = min(max(center.latitude, -85), 85)
        let worldMeters = 40_075_016.686 * cos(latitude * .pi / 180)
        let spanMeters = max(250, worldMeters * Double(map.bounds.width) / (512 * pow(2, min(max(zoom, 2), 20))))
        let region = MKCoordinateRegion(
            center: center,
            latitudinalMeters: spanMeters,
            longitudinalMeters: spanMeters
        )
        let current = map.region
        let moved = CLLocation(latitude: current.center.latitude, longitude: current.center.longitude)
            .distance(from: CLLocation(latitude: center.latitude, longitude: center.longitude)) > 8
        if moved || abs(map.zoomLevel - zoom) > 0.08 {
            map.setRegion(region, animated: false)
        }
        if abs(map.camera.heading - direction) > 1 {
            map.setDirection(direction, animated: false)
        }
    }
}
