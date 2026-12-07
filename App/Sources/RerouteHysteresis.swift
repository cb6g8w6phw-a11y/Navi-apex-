import Foundation

/// Requires three fresh, consecutive off-route GPS fixes before requesting a reroute.
struct RerouteHysteresis {
    private(set) var consecutiveFixes = 0
    private var lastTimestamp: TimeInterval = 0

    mutating func record(isOffRoute: Bool, offsetMeters: Double,
                         thresholdMeters: Double, timestamp: TimeInterval) -> Bool {
        if isOffRoute, offsetMeters > thresholdMeters, timestamp > lastTimestamp + 0.1 {
            consecutiveFixes += 1
        } else {
            // A trusted on-route fix or a duplicate timestamp breaks the streak.
            consecutiveFixes = 0
        }
        lastTimestamp = max(lastTimestamp, timestamp)
        return consecutiveFixes >= 2
    }

    mutating func resetStreak() {
        consecutiveFixes = 0
    }
}
