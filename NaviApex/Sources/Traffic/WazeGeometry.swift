import Foundation

public struct LatLng: Hashable, Sendable {
    public let lat: Double
    public let lng: Double
    public init(_ lat: Double, _ lng: Double) { self.lat = lat; self.lng = lng }
}

enum Overpass {
    /// Split a route into overlapping pieces no longer than the requested approximate distance.
    static func pieces(_ line: [LatLng], meters: Double) -> [[LatLng]] {
        guard line.count > 1, meters > 0 else { return [] }
        func distance(_ a: LatLng, _ b: LatLng) -> Double {
            let r = 6_371_000.0
            let p1 = a.lat * .pi / 180, p2 = b.lat * .pi / 180
            let dp = (b.lat - a.lat) * .pi / 180, dl = (b.lng - a.lng) * .pi / 180
            let h = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
            return 2 * r * asin(min(1, sqrt(h)))
        }
        var result: [[LatLng]] = []
        var current = [line[0]]
        var length = 0.0
        for index in 1..<line.count {
            let previous = line[index - 1], point = line[index]
            let segment = distance(previous, point)
            if length + segment > meters, current.count > 1 {
                result.append(current)
                current = [previous, point]
                length = segment
            } else {
                current.append(point)
                length += segment
            }
        }
        if current.count > 1 { result.append(current) }
        return result
    }
}
