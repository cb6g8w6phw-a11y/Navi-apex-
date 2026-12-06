import MapKit
import UIKit

/** Display link target that is not isolated, so the wave can tick without rebuilding the route. */
final class WavePump: NSObject {
    var tick: (() -> Void)?
    @objc func fire() { tick?() }
}

/**
 * The whole navigation line, from the first point to the pin.
 * One overlay for the life of the route. Progress, the grey tail and the traffic wave
 * are painted again in place. The overlay is not removed and not rebuilt, so the stroke
 * cannot vanish for a frame and start over.
 */
final class RouteRibbon: NSObject, MKOverlay {
    let routeId: UUID
    let line: [LatLng]
    let cum: [Double]
    let mapPoints: [MKMapPoint]
    var traveled: Double = 0
    var live = false
    var spans: [(a: Double, b: Double, level: Int)] = []
    var phase: CGFloat = 0
    /// The picked route is highlighted in cyan; slower alternatives stay muted.
    var good = true
    let boundingMapRect: MKMapRect
    let coordinate: CLLocationCoordinate2D

    init(route: Route) {
        routeId = route.id
        line = route.polyline
        cum = Geo.cumulative(route.polyline)
        mapPoints = route.polyline.map { MKMapPoint(CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng)) }
        spans = route.trafficSpans.map { s in
            (max(0, s.startMeters), s.startMeters + max(0, s.lengthMeters), min(max(s.level, 1), 3))
        }
        var rect = MKMapRect.null
        for p in mapPoints {
            let bit = MKMapRect(origin: p, size: MKMapSize(width: 1, height: 1))
            rect = rect.isNull ? bit : rect.union(bit)
        }
        boundingMapRect = rect.isNull ? .world : rect.insetBy(dx: -4_000, dy: -4_000)
        let mid = line.isEmpty ? LatLng(0, 0) : Geo.point(along: line, meters: (cum.last ?? 0) * 0.5, cumulative: cum)
        coordinate = CLLocationCoordinate2D(latitude: mid.lat, longitude: mid.lng)
        super.init()
    }

    var total: Double { cum.last ?? 0 }

    /// First cumulative-distance index at or after the requested distance, in O(log n).
    private func upperIndex(for meters: Double) -> Int {
        guard cum.count >= 2 else { return 0 }
        let target = min(max(0, meters), total)
        var low = 1
        var high = cum.count - 1
        while low < high {
            let mid = (low + high) / 2
            if cum[mid] < target { low = mid + 1 } else { high = mid }
        }
        return low
    }

    func mapPoint(at meters: Double) -> MKMapPoint {
        guard mapPoints.count >= 2, cum.count == mapPoints.count else { return mapPoints.first ?? MKMapPoint() }
        let i = upperIndex(for: meters)
        let a = cum[i - 1], b = cum[i]
        let f = b > a + 0.01 ? (min(max(0, meters), total) - a) / (b - a) : 0
        let p = mapPoints[i - 1], q = mapPoints[i]
        return MKMapPoint(x: p.x + (q.x - p.x) * f, y: p.y + (q.y - p.y) * f)
    }

    func point(at meters: Double) -> LatLng {
        guard line.count >= 2, cum.count == line.count else { return line.first ?? LatLng(0, 0) }
        let i = upperIndex(for: meters)
        let a = cum[i - 1], b = cum[i]
        let f = b > a + 0.01 ? (min(max(0, meters), total) - a) / (b - a) : 0
        let p = line[i - 1]
        let q = line[i]
        let latitudeDelta: Double = q.lat - p.lat
        let longitudeDelta: Double = q.lng - p.lng
        let latitude: Double = p.lat + latitudeDelta * f
        let longitude: Double = p.lng + longitudeDelta * f
        return LatLng(latitude, longitude)
    }

    /// Vertex range covering meters a...b, including both ends, found without rescanning the route.
    func indices(from a: Double, to b: Double) -> (Int, Int)? {
        guard cum.count >= 2, b > a + 0.5 else { return nil }
        let first = max(0, upperIndex(for: a) - 1)
        let last = max(first + 1, upperIndex(for: b))
        return (first, min(last, cum.count - 1))
    }
}

final class RouteRibbonRenderer: MKOverlayRenderer {
    private let nineFlowSlices = 9

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let ribbon = overlay as? RouteRibbon, ribbon.mapPoints.count >= 2 else { return }
        let total = ribbon.total
        guard total > 1 else { return }

        let routeYellow = UIColor(hex: 0xFFD166)
        let routeWidth: CGFloat = 4.0
        let progress = ribbon.live ? min(max(ribbon.traveled, 0), total) : 0
        if progress > 1 {
            stroke(ribbon, 0, progress, UIColor(hex: 0x64748B), routeWidth, 0.92, zoomScale, context)
        }

        let remainingStart = ribbon.live ? progress : 0
        let remaining = max(0, total - remainingStart)
        if remaining > 1 {
            stroke(ribbon, remainingStart, total, routeYellow, routeWidth, 1, zoomScale, context)
        }

        // Paint only real traffic spans. The previous 12-metre loop repeatedly searched
        // the route from its first vertex, producing quadratic work on long journeys.
        if remaining > 1 {
            for span in ribbon.spans {
                let a = max(remainingStart, max(0, span.a))
                let b = min(total, span.b)
                guard b > a + 1 else { continue }
                let target: UIColor
                switch span.level {
                case 3: target = UIColor(hex: 0xE52B36)
                case 2: target = UIColor(hex: 0xFF514D)
                default: target = UIColor(hex: 0x36BFA1)
                }
                let fade = min(42.0, max(10.0, (b - a) * 0.32))
                let fadeInEnd = min(b, a + fade)
                let fadeOutStart = max(fadeInEnd, b - fade)
                if fadeInEnd > a + 0.5 {
                    stroke(ribbon, a, fadeInEnd, mix(routeYellow, target, 0.55), routeWidth, 1, zoomScale, context)
                }
                if fadeOutStart > fadeInEnd + 0.5 {
                    stroke(ribbon, fadeInEnd, fadeOutStart, target, routeWidth, 1, zoomScale, context)
                }
                if b > fadeOutStart + 0.5 {
                    stroke(ribbon, fadeOutStart, b, mix(routeYellow, target, 0.55), routeWidth, 1, zoomScale, context)
                }
            }
        }

        // A narrow cyan-to-white light band travels along the remaining route.
        if remaining > 1 {
            let band = min(remaining, min(760.0, max(180.0, remaining * 0.10)))
            let pulseStart = remainingStart + max(0, remaining - band) * Double(ribbon.phase)
            for index in 0..<nineFlowSlices {
                let a = pulseStart + band * Double(index) / Double(nineFlowSlices)
                let b = pulseStart + band * Double(index + 1) / Double(nineFlowSlices)
                let position = (Double(index) + 0.5) / Double(nineFlowSlices)
                let glow = 1 - abs(position - 0.5) * 2
                let color = mix(routeYellow, UIColor.white, CGFloat(0.16 + glow * 0.72))
                stroke(ribbon, a, b, color, routeWidth, 0.92, zoomScale, context)
            }
        }

        if ribbon.live { drawChevrons(ribbon, zoomScale: zoomScale, in: mapRect, context: context) }
    }

    private func mix(_ first: UIColor, _ second: UIColor, _ amount: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        first.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        second.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * amount,
                       green: g1 + (g2 - g1) * amount,
                       blue: b1 + (b2 - b1) * amount,
                       alpha: a1 + (a2 - a1) * amount)
    }

    private func stroke(_ ribbon: RouteRibbon, _ a: Double, _ b: Double, _ color: UIColor,
                        _ width: CGFloat, _ alpha: CGFloat, _ zoom: MKZoomScale, _ context: CGContext) {
        guard let (i0, i1) = ribbon.indices(from: a, to: b), i1 > i0 else { return }
        let path = CGMutablePath()
        path.move(to: point(for: ribbon.mapPoint(at: a)))
        var i = i0 + 1
        while i < i1 {
            path.addLine(to: point(for: ribbon.mapPoints[i]))
            i += 1
        }
        path.addLine(to: point(for: ribbon.mapPoint(at: b)))
        context.saveGState()
        context.setStrokeColor(color.withAlphaComponent(alpha).cgColor)
        context.setLineWidth(width / zoom)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addPath(path)
        context.strokePath()
        context.restoreGState()
    }

    /// White direction marks are part of the route drawing, not annotations that get replaced.
    private func drawChevrons(_ ribbon: RouteRibbon, zoomScale: MKZoomScale, in mapRect: MKMapRect, context: CGContext) {
        let start = ribbon.traveled + 180
        let end = min(ribbon.total, ribbon.traveled + 7_000)
        guard end > start else { return }
        let len = 8 / zoomScale
        let wing = 5.2 / zoomScale
        let pad = mapRect.insetBy(dx: -2_000, dy: -2_000)
        var meters = ceil(start / 220) * 220
        context.saveGState()
        context.setLineCap(.round)
        context.setLineJoin(.round)
        while meters < end {
            let mapPoint = ribbon.mapPoint(at: meters)
            if pad.contains(mapPoint) {
                let before = ribbon.point(at: max(0, meters - 16))
                let after = ribbon.point(at: min(ribbon.total, meters + 16))
                let bearing = Geo.bearing(before, after) * .pi / 180
                let dx = CGFloat(sin(bearing)), dy = CGFloat(-cos(bearing))
                let px = CGFloat(cos(bearing)), py = CGFloat(sin(bearing))
                let center = point(for: mapPoint)
                let tip = CGPoint(x: center.x + dx * len, y: center.y + dy * len)
                let left = CGPoint(x: center.x - dx * len * 0.15 + px * wing, y: center.y - dy * len * 0.15 + py * wing)
                let right = CGPoint(x: center.x - dx * len * 0.15 - px * wing, y: center.y - dy * len * 0.15 - py * wing)
                let chevron = CGMutablePath()
                chevron.move(to: left)
                chevron.addLine(to: tip)
                chevron.addLine(to: right)
                context.setStrokeColor(UIColor(hex: 0x042F2C).cgColor)
                context.setLineWidth(5.2 / zoomScale)
                context.addPath(chevron)
                context.strokePath()
                context.setStrokeColor(UIColor.white.cgColor)
                context.setLineWidth(2.6 / zoomScale)
                context.addPath(chevron)
                context.strokePath()
            }
            meters += 220
        }
        context.restoreGState()
    }
}
