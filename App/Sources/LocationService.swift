import CoreLocation
import Foundation
import UIKit

/** GPS for search bias and navigation. The map draws its own blue dot; this feeds the app. */
@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var last: CLLocation?
    @Published private(set) var heading: CLHeading?
    @Published private(set) var authorized = false
    /** Location is off for Apex (or for the whole phone): only Settings can turn it back on. */
    @Published private(set) var denied = false
    var onUpdate: (@MainActor (CLLocation) -> Void)?
    private let manager = CLLocationManager()
    private var navigating = false
    private var navigationMode = 0

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .automotiveNavigation
    }

    func start() {
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
            manager.requestLocation()
        case .denied, .restricted:
            break
        @unknown default:
            manager.requestWhenInUseAuthorization()
        }
    }

    /// Reacquire a genuinely fresh GPS fix when navigation returns to the foreground.
    /// Restarting the continuous service also recovers cleanly if iOS paused delivery.
    func refreshAfterForeground() {
        guard navigating,
              (manager.authorizationStatus == .authorizedWhenInUse ||
               manager.authorizationStatus == .authorizedAlways) else { return }
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = navigationMode == 0 ? .automotiveNavigation : .fitness
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.stopUpdatingLocation()
        manager.startUpdatingLocation()
        manager.requestLocation()
    }

    /// Compass updates for the calibrate sheet. The system figure-eight dialog stays off; ours is the one.
    func setHeading(_ on: Bool) {
        if on {
            manager.headingFilter = 2
            if CLLocationManager.headingAvailable() { manager.startUpdatingHeading() }
        } else {
            manager.stopUpdatingHeading()
        }
    }

    /** Full-rate GPS that keeps running with the screen off, for a drive. */
    func setNavigating(_ on: Bool, mode: Int = 0) {
        navigating = on
        navigationMode = mode
        manager.activityType = mode == 0 ? .automotiveNavigation : .fitness
        manager.distanceFilter = kCLDistanceFilterNone
        manager.desiredAccuracy = on ? kCLLocationAccuracyBestForNavigation : kCLLocationAccuracyBest
        manager.allowsBackgroundLocationUpdates = on
        manager.pausesLocationUpdatesAutomatically = !on
        manager.showsBackgroundLocationIndicator = on
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
            // Ask for an immediate fresh fix as navigation starts; continuous updates then
            // keep the puck, route progress and camera moving together.
            manager.requestLocation()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Core Location can deliver a batch containing an older cached fix followed by a
        // fresh one. Never let a stale/invalid coordinate pull the navigation backwards.
        guard let loc = locations
            .filter({ $0.horizontalAccuracy >= 0 && $0.timestamp.timeIntervalSinceNow > -20
                && $0.timestamp.timeIntervalSinceNow < 5
                && CLLocationCoordinate2DIsValid($0.coordinate) })
            .max(by: { $0.timestamp < $1.timestamp }) else { return }
        Task { @MainActor in
            guard self.last == nil || loc.timestamp >= self.last!.timestamp else { return }
            // During navigation, stale batched fixes make the puck and turn distance trail
            // behind the real car. Ignore fixes older than five seconds; tunnel dead-reckoning
            // continues independently until a fresh GPS measurement arrives.
            let age = Date().timeIntervalSince(loc.timestamp)
            guard !self.navigating || (age >= -2 && age <= 5) else { return }
            self.last = loc
            self.onUpdate?(loc)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        Task { @MainActor in self.heading = newHeading }
    }

    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { false }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let s = manager.authorizationStatus
        Task { @MainActor in
            self.authorized = s == .authorizedWhenInUse || s == .authorizedAlways
            self.denied = s == .denied || s == .restricted
            if self.authorized {
                self.manager.activityType = self.navigating
                    ? (self.navigationMode == 0 ? .automotiveNavigation : .fitness)
                    : .other
                self.manager.desiredAccuracy = self.navigating
                    ? kCLLocationAccuracyBestForNavigation : kCLLocationAccuracyBest
                self.manager.distanceFilter = kCLDistanceFilterNone
                self.manager.pausesLocationUpdatesAutomatically = !self.navigating
                self.manager.allowsBackgroundLocationUpdates = self.navigating
                self.manager.showsBackgroundLocationIndicator = self.navigating
                self.manager.startUpdatingLocation()
                self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    /** Kite's page in the Settings app, where location can be turned back on. */
    static func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }
}
