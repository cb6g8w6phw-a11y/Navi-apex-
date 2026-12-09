import MapKit
import UIKit

/** Faithful Swift port of Kite's KiteRoadAheadPath geometry selection and direction logic. */
enum KiteRoadAheadPath {
    static func path(lines: [[LatLng]], here: LatLng, heading: Double,
                     from: Double = 40, to: Double = 200) -> [LatLng]? {
        guard from >= 0, to > from else { return nil }
        var bestIndex = -1
        var bestAlong = 0.0
        var bestOffset = Double.greatestFiniteMagnitude
        for (index, line) in lines.enumerated() where line.count >= 2 {
            let projection = Geo.project(here, on: line)
            if projection.offset <= 30, projection.offset < bestOffset {
                bestIndex = index
                bestAlong = projection.along
                bestOffset = projection.offset
            }
        }
        guard bestIndex >= 0 else { return nil }
        var line = lines[bestIndex]
        var along = bestAlong
        let length = Geo.length(line)
        let direction = Geo.bearing(
            Geo.point(along: line, meters: max(0, along - 5)),
            Geo.point(along: line, meters: min(length, along + 5))
        )
        if turn(direction, heading) > 90 {
            line.reverse()
            along = length - along
        }
        var result = Geo.slice(line, from: along, to: length)
        guard result.count >= 2 else { return nil }
        var used: Set<Int> = [bestIndex]
        while Geo.length(result) < to, used.count < 8, result.count >= 2 {
            let end = result[result.count - 1]
            let direction = Geo.bearing(result[result.count - 2], end)
            var nextIndex: Int?
            var nextLine: [LatLng] = []
            var smallestTurn = Double.greatestFiniteMagnitude
            for (index, candidate) in lines.enumerated()
            where !used.contains(index) && candidate.count >= 2 {
                let oriented: [LatLng]
                if candidate[candidate.count - 1].distance(to: end) < 5 {
                    oriented = Array(candidate.reversed())
                } else if candidate[0].distance(to: end) < 5 {
                    oriented = candidate
                } else {
                    continue
                }
                let candidateTurn = turn(Geo.bearing(oriented[0], oriented[1]), direction)
                if candidateTurn < 100, candidateTurn < smallestTurn {
                    nextIndex = index
                    nextLine = oriented
                    smallestTurn = candidateTurn
                }
            }
            guard let nextIndex else { break }
            used.insert(nextIndex)
            result.append(contentsOf: nextLine.dropFirst())
        }
        let total = Geo.length(result)
        guard total >= from + 60 else { return nil }
        return Geo.slice(result, from: from, to: min(to, total))
    }

    private static func turn(_ a: Double, _ b: Double) -> Double {
        let difference = abs(a - b).truncatingRemainder(dividingBy: 360)
        return difference > 180 ? 360 - difference : difference
    }
}

/** Short-lived map overlay containing the road name and the curve to draw it on. */
final class RoadNameOverlay: NSObject, MKOverlay {
    let name: String
    let path: [LatLng]
    let coordinate: CLLocationCoordinate2D
    let boundingMapRect: MKMapRect

    init(name: String, path: [LatLng]) {
        self.name = name
        self.path = path
        let points = path.map { MKMapPoint(CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng)) }
        let minX = points.map(\.x).min() ?? 0
        let maxX = points.map(\.x).max() ?? 0
        let minY = points.map(\.y).min() ?? 0
        let maxY = points.map(\.y).max() ?? 0
        let center = CLLocationCoordinate2D(
            latitude: path.reduce(0) { $0 + $1.lat } / Double(path.count),
            longitude: path.reduce(0) { $0 + $1.lng } / Double(path.count)
        )
        coordinate = center
        let padding = 90 * MKMapPointsPerMeterAtLatitude(center.latitude)
        boundingMapRect = MKMapRect(x: minX - padding, y: minY - padding,
                                    width: max(1, maxX - minX + padding * 2),
                                    height: max(1, maxY - minY + padding * 2))
    }
}

/** Writes the road name letter-by-letter along the screen-space curve, keeping it upright. */
final class RoadNameRenderer: MKOverlayRenderer {
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let road = overlay as? RoadNameOverlay, road.path.count >= 2 else { return }
        var points = road.path.map { coordinate in
            let mapPoint = MKMapPoint(CLLocationCoordinate2D(latitude: coordinate.lat, longitude: coordinate.lng))
            return self.point(for: mapPoint)
        }
        guard points.count >= 2 else { return }
        if points.count >= 2 {
            let first = points[0], second = points[1]
            let angle = atan2(second.y - first.y, second.x - first.x)
            if angle > .pi / 2 || angle < -.pi / 2 { points.reverse() }
        }
        var distances = [CGFloat](repeating: 0, count: points.count)
        for i in 1..<points.count {
            distances[i] = distances[i - 1] + hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
        }
        guard let total = distances.last, total > 20 else { return }

        let font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: UIColor.white,
            .strokeColor: UIColor.black.withAlphaComponent(0.9), .strokeWidth: -3.2
        ]
        let letters = Array(road.name).map { String($0) }
        let widths = letters.map { CGFloat(($0 as NSString).size(withAttributes: [.font: font]).width) }
        let textWidth = widths.reduce(0, +)
        guard textWidth + 18 <= total else { return }

        func point(at distance: CGFloat) -> CGPoint {
            let d = min(max(distance, 0), total)
            var i = 1
            while i < distances.count - 1 && distances[i] < d { i += 1 }
            let start = points[i - 1]
            let end = points[i]
            let span = max(CGFloat(0.001), distances[i] - distances[i - 1])
            let fraction = (d - distances[i - 1]) / span
            let x = start.x + (end.x - start.x) * fraction
            let y = start.y + (end.y - start.y) * fraction
            return CGPoint(x: x, y: y)
        }

        var cursor = (total - textWidth) / 2
        for (letter, width) in zip(letters, widths) {
            let d = cursor + width / 2
            let before = point(at: max(0, d - 3))
            let after = point(at: min(total, d + 3))
            let center = point(at: d)
            context.saveGState()
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: atan2(after.y - before.y, after.x - before.x))
            let rect = CGRect(x: -width / 2 - 1, y: -font.lineHeight / 2,
                              width: width + 2, height: font.lineHeight)
            (letter as NSString).draw(in: rect, withAttributes: attributes)
            context.restoreGState()
            cursor += width
        }
    }
}
