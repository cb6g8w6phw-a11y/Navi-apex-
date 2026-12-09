import XCTest
@testable import Navapp

final class NavigationLogicTests: XCTestCase {
    func testOfflineOSMRouterFindsRouteOnSmallGraph() async {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <osm version="0.6">
          <node id="1" lat="52.0000000" lon="11.0000000"/>
          <node id="2" lat="52.0000000" lon="11.0010000"/>
          <node id="3" lat="52.0000000" lon="11.0020000"/>
          <way id="10">
            <nd ref="1"/><nd ref="2"/><nd ref="3"/>
            <tag k="highway" v="residential"/>
            <tag k="name" v="Teststraße"/>
          </way>
        </osm>
        """
        let router = OfflineOSMRouter(
            testOSMXML: Data(xml.utf8),
            bounds: (51.99, 10.99, 52.01, 11.01),
            mode: .drive
        )
        let route = await router.testRoute(
            from: LatLng(52.0000000, 11.0000000),
            to: LatLng(52.0000000, 11.0020000),
            mode: .drive
        )

        XCTAssertNotNil(route)
        XCTAssertEqual(route?.source, "offline-osm")
        XCTAssertGreaterThan(route?.distanceMeters ?? 0, 100)
        XCTAssertGreaterThanOrEqual(route?.polyline.count ?? 0, 2)
    }

    func testRoadAheadFollowsTheCurrentRoadAndKeepsTheRequestedDistance() {
        let line = [
            LatLng(52.0000, 13.0000), LatLng(52.0000, 13.0010),
            LatLng(52.0000, 13.0020), LatLng(52.0005, 13.0030)
        ]
        let here = Geo.point(along: line, meters: 20)
        let path = KiteRoadAheadPath.path(lines: [line], here: here,
                                  heading: Geo.bearing(line[0], line[1]), from: 30, to: 150)
        XCTAssertNotNil(path)
        XCTAssertEqual(Geo.length(path ?? []), 120, accuracy: 3)
    }

    func testRoadAheadReversesGeometryWhenDrivingAgainstItsStoredDirection() {
        let line = [LatLng(52.0000, 13.0000), LatLng(52.0000, 13.0010), LatLng(52.0000, 13.0020)]
        let here = Geo.point(along: line, meters: 120)
        let path = KiteRoadAheadPath.path(lines: [line], here: here,
                                  heading: Geo.bearing(line[2], line[1]), from: 20, to: 100)
        XCTAssertNotNil(path)
        XCTAssertLessThan(path?.last?.lng ?? 99, path?.first?.lng ?? 0)
    }

    func testRoadAheadRejectsRoadsThatAreTooFarAway() {
        let line = [LatLng(52.0000, 13.0000), LatLng(52.0000, 13.0020)]
        let path = KiteRoadAheadPath.path(lines: [line], here: LatLng(52.0010, 13.0010),
                                  heading: 90, from: 30, to: 150)
        XCTAssertNil(path)
    }

    func testPolishRouteSummaryReplacesEnglishConjunction() {
        XCTAssertEqual(polishRouteSummary("Przez A2 and A10"), "Przez A2 i A10")
        XCTAssertEqual(polishRouteSummary("Przez A2 AND A10"), "Przez A2 i A10")
    }

    func testCameraCatalogClassifiesEnforcementTypes() {
        XCTAssertEqual(CameraTypeCatalog.kind(enforcement: "traffic_signals"), .redLight)
        XCTAssertEqual(CameraTypeCatalog.kind(enforcement: "traffic_signals", speed: true), .combined)
        XCTAssertEqual(CameraTypeCatalog.kind(enforcement: "average_speed", speed: true), .average)
        XCTAssertEqual(CameraTypeCatalog.kind(enforcement: "bus_lane"), .busLane)
        XCTAssertEqual(CameraTypeCatalog.kind(enforcement: "mobile_phone"), .mobilePhone)
        XCTAssertEqual(CameraTypeCatalog.kind(enforcement: "seat_belt"), .seatBelt)
        XCTAssertEqual(CameraTypeCatalog.kind(enforcement: "dummy"), .dummy)
        XCTAssertEqual(CameraTypeCatalog.definition(for: .redLight).iconResource, "cam-redlight")
        XCTAssertEqual(CameraTypeCatalog.definition(for: .combined).iconResource, "camera-speed-red-light")
        XCTAssertEqual(MapIcons.wazeIconName(WazeAlert(id: "red", kind: .police, subtype: "RED_LIGHT_CAMERA", location: LatLng(52, 13))), "cam-redlight")
        XCTAssertEqual(MapIcons.wazeIconName(WazeAlert(id: "both", kind: .police, subtype: "SPEED_RED_LIGHT_CAMERA", location: LatLng(52, 13))), "camera-speed-red-light")
    }

    func testCameraAlertLeadDistanceScalesWithSpeedAndIsBounded() {
        XCTAssertEqual(CameraAlerts.leadDistance(speedMps: 5), 150, accuracy: 0.001)
        XCTAssertEqual(CameraAlerts.leadDistance(speedMps: 20), 240, accuracy: 0.001)
        XCTAssertEqual(CameraAlerts.leadDistance(speedMps: 100), 600, accuracy: 0.001)
        XCTAssertNil(CameraAlerts.due(cameraMeters: [200], traveled: 0, speedMps: 1, spoken: []))
        XCTAssertEqual(CameraAlerts.due(cameraMeters: [200], traveled: 0, speedMps: 20, spoken: []), 0)
    }

    func testRerouteIgnoresDuplicateOrStaleGPSFixes() {
        var gate = RerouteHysteresis()
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 80, thresholdMeters: 40, timestamp: 10))
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 90, thresholdMeters: 40, timestamp: 10))
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 90, thresholdMeters: 40, timestamp: 9))
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 90, thresholdMeters: 40, timestamp: 11))
        XCTAssertTrue(gate.record(isOffRoute: true, offsetMeters: 90, thresholdMeters: 40, timestamp: 12))
    }

    func testRerouteStreakResetsAfterExplicitReset() {
        var gate = RerouteHysteresis()
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 80, thresholdMeters: 40, timestamp: 1))
        gate.resetStreak()
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 80, thresholdMeters: 40, timestamp: 2))
    }

    func testRerouteRequiresTwoConsecutiveFreshOffRouteFixes() {
        var gate = RerouteHysteresis()
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 80, thresholdMeters: 40, timestamp: 1))
        XCTAssertTrue(gate.record(isOffRoute: true, offsetMeters: 85, thresholdMeters: 40, timestamp: 2))

        // One trusted fix on the road breaks the streak.
        XCTAssertFalse(gate.record(isOffRoute: false, offsetMeters: 5, thresholdMeters: 40, timestamp: 4))
        XCTAssertFalse(gate.record(isOffRoute: true, offsetMeters: 80, thresholdMeters: 40, timestamp: 5))
    }
}
