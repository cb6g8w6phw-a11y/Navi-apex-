import Foundation

/**
 * Follows the driver along a route: snaps each GPS fix to the line, says how far the next
 * maneuver is, how much trip is left, and when the driver has left the route.
 */
public final class RouteTracker {
    public struct Progress: Sendable {
        public var snapped: LatLng
        public var alongMeters: Double
        /** How far the fix is from the line. */
        public var offsetMeters: Double
        /** Bearing of the route at the snapped point. */
        public var routeBearing: Double
        public var nextIndex: Int?
        public var distanceToNext: Double
        public var remainingMeters: Double
        public var remainingSeconds: Double
        public var offRoute: Bool
        public var arrived: Bool
    }

    public let route: Route
    private let cum: [Double]
    private let total: Double
    private var segment = 0
    private var offCount = 0
    private var wrongWayCount = 0
    private var lastAlong: Double?
    private var smoothAlong: Double?
    private var lastUpdateAt: Date?
    private var hasAcceptedFix = false

    public init(route: Route) {
        self.route = route
        cum = Geo.cumulative(route.polyline)
        total = cum.last ?? 0
    }

    /// Re-anchor progress to a fresh GPS fix after the app has been suspended.
    /// Unlike normal updates this deliberately allows progress to jump forward to the
    /// segment actually beneath the vehicle, instead of replaying the old route history.
    public func rebase(to fix: LatLng, timestamp: Date = Date()) {
        let line = route.polyline
        guard line.count >= 2 else { return }
        let best = nearest(fix, from: 0, to: line.count - 2)
        let along = min(total, max(0, cum[best.seg] + best.t * (cum[best.seg + 1] - cum[best.seg])))
        segment = best.seg
        lastAlong = along
        smoothAlong = along
        lastUpdateAt = timestamp
        hasAcceptedFix = true
        offCount = 0
        wrongWayCount = 0
    }

    /**
     * [heading] is the way the car is moving (degrees from north), only when it's moving fast enough
     * for the phone's compass course to mean something.
     */
    public var totalMeters: Double { total }

    public func update(_ fix: LatLng, accuracy: Double = 10, heading: Double? = nil,
                       speed: Double = 0, timestamp: Date = Date()) -> Progress {
        let line = route.polyline
        let safeAccuracy = accuracy.isFinite && accuracy > 0 ? accuracy : 25
        let safeSpeed = speed.isFinite ? max(0, speed) : 0

        // At the start of a route, the first GPS sample must never be allowed to
        // snap to a distant later segment just because a noisy course points there.
        let local = nearest(fix, from: max(0, segment - 4), to: min(line.count - 2, segment + 100))
        var best = local

        // Only use a global recovery match when course is trustworthy and the match
        // is physically reachable from the already accepted route progress.
        let localHeadingError = heading.map {
            angleDifference($0, Geo.bearing(line[local.seg], line[local.seg + 1]))
        } ?? 0
        if heading != nil && (local.dist > 40 || localHeadingError > 65) {
            let all = nearest(fix, from: 0, to: line.count - 2)
            let allHeadingError = heading.map {
                angleDifference($0, Geo.bearing(line[all.seg], line[all.seg + 1]))
            } ?? 0
            let allAlong = cum[all.seg] + all.t * (cum[all.seg + 1] - cum[all.seg])
            let plausible: Bool
            if let previous = lastAlong {
                let elapsed = max(0.1, min(5, timestamp.timeIntervalSince(lastUpdateAt ?? timestamp)))
                let reach = max(3, safeSpeed * elapsed * 2.0 + min(safeAccuracy * 0.25, 8))
                plausible = allAlong >= previous - 8 && allAlong <= previous + reach + 35
            } else {
                plausible = allAlong <= max(80, safeAccuracy * 2.5)
            }
            if plausible && all.dist < local.dist - 8 &&
                (allHeadingError + 20 < localHeadingError || local.dist > 55) {
                best = all
            }
        }

        let projected = cum[best.seg] + best.t * (cum[best.seg + 1] - cum[best.seg])
        let accepted: Double
        if let previous = lastAlong {
            let elapsed = max(0.1, min(5, timestamp.timeIntervalSince(lastUpdateAt ?? timestamp)))
            // At walking-pace/parking-lot speeds GPS wander is larger than real movement.
            // Ignore small apparent forward jumps and make route progress strictly monotonic.
            let maxAdvance: Double
            if safeSpeed < 0.4 {
                maxAdvance = min(0.25, 0.04 * elapsed + 0.02)
            } else {
                maxAdvance = max(0.6, safeSpeed * elapsed * 1.65 + min(safeAccuracy * 0.12, 2.0))
            }
            let candidate = max(previous, projected)
            accepted = min(candidate, previous + maxAdvance)
        } else {
            accepted = min(max(0, projected), max(80, safeAccuracy * 2.5))
        }

        let alpha = safeSpeed < 2.8 ? 0.32 : 0.62
        if let smoothed = smoothAlong {
            smoothAlong = max(lastAlong ?? 0, smoothed + (accepted - smoothed) * alpha)
        } else {
            smoothAlong = accepted
        }
        let along = min(total, max(0, smoothAlong ?? accepted))
        let hadPreviousFix = hasAcceptedFix
        hasAcceptedFix = true
        lastAlong = along
        lastUpdateAt = timestamp

        // Keep the search window anchored to the accepted progress, not to a noisy
        // nearest-segment result that might have jumped to the end of the route.
        segment = segmentIndex(at: along)
        let snapped = Geo.point(along: line, meters: along, cumulative: cum)
        let offset = fix.distance(to: snapped)
        let limit = max(18, min(safeAccuracy, 35) + 12)
        offCount = offset > limit * 2 ? offCount + 2 : (offset > limit ? offCount + 1 : 0)

        let before = Geo.point(along: line, meters: max(0, along - 10), cumulative: cum)
        let after = Geo.point(along: line, meters: min(total, along + 20), cumulative: cum)
        let routeBearing = before.distance(to: after) > 2 ? Geo.bearing(before, after)
                                                          : Geo.bearing(line[segment], line[min(segment + 1, line.count - 1)])
        if let heading, offset <= limit {
            let diff = angleDifference(heading, routeBearing)
            wrongWayCount = diff > 120 ? wrongWayCount + 1 : 0
        } else {
            wrongWayCount = 0
        }

        let next = route.maneuvers.firstIndex { !$0.silent && $0.alongMeters > along + 8 }
        let toNext = next.map { route.maneuvers[$0].alongMeters - along } ?? (total - along)
        let remaining = max(0, total - along)
        return Progress(
            snapped: snapped,
            alongMeters: along,
            offsetMeters: offset,
            routeBearing: routeBearing,
            nextIndex: next,
            distanceToNext: max(0, toNext),
            remainingMeters: remaining,
            remainingSeconds: total > 0 ? route.durationSeconds * remaining / total : 0,
            offRoute: offCount >= 3 || wrongWayCount >= 4,
            arrived: hadPreviousFix && along >= min(35, max(8, total * 0.35)) && remaining < 20 && offset < limit
        )
    }

    private func segmentIndex(at meters: Double) -> Int {
        var low = 0
        var high = max(0, cum.count - 1)
        while low < high {
            let mid = (low + high) / 2
            if cum[mid] < meters { low = mid + 1 } else { high = mid }
        }
        return max(0, min(cum.count - 2, low - 1))
    }

    private func angleDifference(_ a: Double, _ b: Double) -> Double {
        abs((a - b + 540).truncatingRemainder(dividingBy: 360) - 180)
    }

    private func nearest(_ p: LatLng, from: Int, to: Int) -> (seg: Int, t: Double, dist: Double) {
        let line = route.polyline
        guard line.count >= 2, from <= to else { return (0, 0, .greatestFiniteMagnitude) }
        let k = cos(p.lat * .pi / 180) * 111_320.0
        var best = (seg: from, t: 0.0, dist: Double.greatestFiniteMagnitude)
        for i in from...to {
            let a = line[i], b = line[i + 1]
            let ax = (a.lng - p.lng) * k, ay = (a.lat - p.lat) * 110_540
            let bx = (b.lng - p.lng) * k, by = (b.lat - p.lat) * 110_540
            let dx = bx - ax, dy = by - ay
            let len2 = dx * dx + dy * dy
            let t = len2 > 0 ? min(max(-(ax * dx + ay * dy) / len2, 0), 1) : 0
            let x = ax + t * dx, y = ay + t * dy
            let d = (x * x + y * y).squareRoot()
            if d < best.dist { best = (i, t, d) }
        }
        return best
    }
}
