# Navi-Apex map and routing provider architecture

## Decisions

- Map renderer target: MapLibre Native for iOS (Swift Package Manager, package product `MapLibre`, version floor 7.1.0). `App/Sources/MapLibreBaseMap.swift` contains the isolated MapLibre host and keyless OpenFreeMap style registry. The current production `VelaMapView` is still an `MKMapView` implementation; migration must be incremental because annotations, overlays, camera control, gestures, and `AppModel.map` currently depend on MapKit.
- Primary vector basemap: OpenFreeMap Liberty style (`https://tiles.openfreemap.org/styles/liberty`). It is based on OpenStreetMap/OpenMapTiles, requires no API key, and provides a public instance without per-view charges. It has no SLA, so the app must support a second style/tile provider and graceful map-error handling.
- Optional visual styles: OpenFreeMap Bright for daytime/high-contrast roads and Dark for night mode. Keep style URLs in one provider registry rather than scattering them through views.
- Routing: retain the existing FOSSGIS OSRM car router as the first open-data provider and Valhalla as an alternate/fallback. Keep the existing route parser and `Route` model as the stable boundary.
- Speed limits: retain the existing Valhalla trace-attributes matcher and cached OSM road tags.
- Road events: Germany uses the Autobahn API for motorway warnings, roadworks, and closures. No GDDKiA integration is planned. Do not present an unavailable Polish feed or an empty feed as proof that a road is clear.

## Provider boundaries

1. `MapStyleProvider`: returns a style URL, attribution, supported styles, and whether offline packs are permitted.
2. `RouteProvider`: accepts origin, destination, via points, travel mode, and optional heading; returns the existing `[Route]` model.
3. `TrafficProvider`: returns timestamped closures, works, and warnings in a common event model, tagged with source and country.
4. `SpeedLimitProvider`: returns limits positioned along the selected route; preserve the current route-distance indexing.
5. `GeocodingProvider`: returns the existing `Place` model and must keep provider attribution and rate limits.

Provider selection belongs in services, not SwiftUI views. Each adapter needs a timeout, cancellation, source timestamp, and a fallback policy. Cache only data whose source and freshness are known.

## MapLibre migration sequence

1. [Done in this branch] Add MapLibre Native as an XcodeGen package dependency and build an isolated `MLNMapView` host using the OpenFreeMap Liberty/Bright/Dark style registry. This is SDK integration groundwork, not yet the production map switch.
2. Introduce a map-engine interface for camera, visible bounds, gestures, and user location. Keep the current MapKit implementation behind the same boundary during migration.
3. Port the route ribbon and route alternatives first; validate contrast in light and dark styles.
4. Port annotations (search results, cameras, closures, fuel, user reports) and hit testing.
5. Port navigation camera follow, heading, pitch, recentering, and map gestures.
6. Switch the app's default map engine only after parity checks on Germany and Poland routes. Keep a temporary MapKit fallback until the MapLibre implementation passes those checks.

## Operational safeguards

- OpenFreeMap public tiles are free to use but do not come with an availability SLA. Do not treat a public community endpoint as guaranteed production infrastructure.
- Respect provider usage policies and identify the app with a stable User-Agent where supported.
- Display OpenStreetMap/OpenMapTiles attribution on the map.
- Do not silently route users to a different provider when route geometry or turn instructions materially differ; mark the source and compare alternatives.
- Traffic and closure data must show its last-updated time. Missing or stale data is “unknown”, not “no traffic”.

## Current repository status

- Existing routing already uses FOSSGIS OSRM and Valhalla, and the route model already carries traffic spans and speed limits.
- Germany has live motorway events through Autobahn API. This is not a Polish nationwide traffic feed.
- Existing map rendering is still MapKit. This document records the target architecture; the MapLibre engine switch is not complete in this commit.
