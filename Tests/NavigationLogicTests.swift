import XCTest
@testable import Navapp

final class NavigationLogicTests: XCTestCase {
    private func appendLE(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8((value >> 16) & 0xFF))
        data.append(UInt8((value >> 24) & 0xFF))
    }

    private func wazeCameraTables(tile: UInt32, records: Data) -> Data {
        var tables = Array(repeating: Data(), count: 46)
        tables[25] = records
        var header = Data()
        appendLE(tile, to: &header)
        appendLE(0, to: &header)
        appendLE(1_793_783_731, to: &header)
        tables[26] = header

        var body = Data()
        var ends = Data()
        for table in tables {
            if !table.isEmpty {
                while body.count % 4 != 0 { body.append(0) }
                body.append(table)
            }
            appendLE(UInt32(body.count), to: &ends)
        }
        var plain = Data()
        appendLE(UInt32(tables.count), to: &plain)
        appendLE(2, to: &plain)
        plain.append(ends)
        plain.append(body)
        return plain
    }

    private func wazeCameraRecord(lng: Int32, lat: Int32, kind: UInt8, limit: UInt8, number: UInt16) -> Data {
        var data = Data()
        appendLE(UInt32(bitPattern: lng), to: &data)
        appendLE(UInt32(bitPattern: lat), to: &data)
        data.append(contentsOf: [0, 0, kind, limit])
        data.append(UInt8(number & 0xFF))
        data.append(UInt8((number >> 8) & 0xFF))
        data.append(contentsOf: [0, 0])
        return data
    }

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

    func testWazeTilesImportRedLightCamerasFromWazeData() {
        let speed = wazeCameraRecord(lng: -1_380_306, lat: 50_949_469, kind: 2, limit: 112, number: 10)
        let redLight = wazeCameraRecord(lng: -1_380_304, lat: 50_949_472, kind: 3, limit: 0, number: 11)
        var records = speed
        records.append(redLight)
        let tables = wazeCameraTables(tile: 321_512_094, records: records)

        let cameras = WazeCameras.parseTables(tables)
        XCTAssertEqual(cameras?.count, 2)
        XCTAssertEqual(cameras?.map(\.kind), [.speed, .redLight])
        XCTAssertEqual(cameras?[0].location.lng ?? 0, -1.380306, accuracy: 0.000001)
        XCTAssertEqual(cameras?[1].location.lng ?? 0, -1.380304, accuracy: 0.000001)
        XCTAssertEqual(cameras?[1].location.lat ?? 0, 50.949472, accuracy: 0.000001)
        XCTAssertEqual(cameras?[1].maxspeedKmh, nil)
        XCTAssertTrue(cameras?.allSatisfy { WazeCameras.isWaze($0) } ?? false)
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
