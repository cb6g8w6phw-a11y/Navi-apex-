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
    /// The picked route is highlighted in warm gold; slower alternatives stay muted.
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

    func mapPoint(at meters: Double) -> MKMapPoint {
        guard mapPoints.count >= 2, cum.count == mapPoints.count else { return mapPoints.first ?? MKMapPoint() }
        let m = min(max(0, meters), total)
        var i = 1
        while i < cum.count - 1 && cum[i] < m { i += 1 }
        let a = cum[i - 1], b = cum[i]
        let f = b > a + 0.01 ? (m - a) / (b - a) : 0
        let p = mapPoints[i - 1], q = mapPoints[i]
        return MKMapPoint(x: p.x + (q.x - p.x) * f, y: p.y + (q.y - p.y) * f)
    }

    /// Vertex range covering meters a...b, including both ends.
    func indices(from a: Double, to b: Double) -> (Int, Int)? {
        guard cum.count >= 2, b > a + 0.5 else { return nil }
        var i0 = 0
        while i0 < cum.count - 1 && cum[i0 + 1] < a { i0 += 1 }
        var i1 = i0 + 1
        while i1 < cum.count - 1 && cum[i1] < b { i1 += 1 }
        return (i0, i1)
    }
}

final class RouteRibbonRenderer: MKOverlayRenderer {
    private let nineFlowSlices = 9
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let ribbon = overlay as? RouteRibbon, ribbon.mapPoints.count >= 2 else { return }
        let total = ribbon.total
        guard total > 1 else { return }

        // Slim cyan route with a dark casing; the driven section fades to slate grey.
        let routeCyan = UIColor(hex: 0x45DDF2)
        let progress = ribbon.live ? min(max(ribbon.traveled, 0), total) : 0
        stroke(ribbon, 0, total, UIColor(hex: 0x062B3A), 8.0, 0.88, zoomScale, context)
        if ribbon.live && progress > 1 {
            stroke(ribbon, 0, progress, UIColor(hex: 0x64748B), 4.0, 0.86, zoomScale, context)
        }
        let remainingStart = ribbon.live ? progress : 0
        let remaining = max(0, total - remainingStart)
        if remaining > 1 {
            context.saveGState()
            context.setShadow(offset: .zero, blur: 3.0 / zoomScale, color: routeCyan.withAlphaComponent(0.32).cgColor)
            stroke(ribbon, remainingStart, total, routeCyan, 5.0, 1.0, zoomScale, context)
            context.restoreGState()
        }

        // Traffic colours remain local to the affected road sections.
        let step = 12.0
        var start = remainingStart
        while start < total {
            let end = min(total, start + step)
            let middle = (start + end) * 0.5
            let color = trafficColor(at: middle, spans: ribbon.spans, base: routeCyan)
            stroke(ribbon, max(remainingStart, start - 3), min(total, end + 3), color, 4.3, 1, zoomScale, context)
            start = end
        }

        // A narrow cyan-to-white light band travels along the entire remaining route.
        // It runs in preview as well as navigation; the route geometry itself never rebuilds.
        if remaining > 1 {
            let band = min(remaining, min(760.0, max(180.0, remaining * 0.10)))
            let pulseStart = remainingStart + max(0, remaining - band) * Double(ribbon.phase)
            let slices =  nineFlowSlices
            for index in 0..<slices {
                let a = pulseStart + band * Double(index) / Double(slices)
                let b = pulseStart + band * Double(index + 1) / Double(slices)
                let position = (Double(index) + 0.5) / Double(slices)
                let glow = 1 - abs(position - 0.5) * 2
                let color = mix(routeCyan, UIColor.white, CGFloat(0.16 + glow * 0.72))
                stroke(ribbon, a, b, color, 3.2, 0.92, zoomScale, context)
            }
        }

        // Direction chevrons belong to live guidance only; route preview stays clean.
        if ribbon.live { drawChevrons(ribbon, zoomScale: zoomScale, in: mapRect, context: context) }
    }

    private func trafficColor(at meters: Double, spans: [(a: Double, b: Double, level: Int)], base: UIColor) -> UIColor {
        let amber = UIColor(hex: 0x36BFA1)
        let red = UIColor(hex: 0xFF514D)
        let deepRed = UIColor(hex: 0xE52B36)
        var result = base
        for span in spans {
            let length = max(0, span.b - span.a)
            guard length > 0 else { continue }
            let fade = min(42.0, max(10.0, length * 0.32))
            let entering = smoothstep((meters - (span.a - fade)) / (2 * fade))
            let leaving = 1 - smoothstep((meters - (span.b - fade)) / (2 * fade))
            let amount = min(entering, leaving)
            guard amount > 0.001 else { continue }
            let target = span.level >= 3 ? deepRed : (span.level == 2 ? red : amber)
            result = mix(result, target, amount)
        }
        return result
    }

    private func smoothstep(_ value: Double) -> CGFloat {
        let x = CGFloat(min(max(value, 0), 1))
        return x * x * (3 - 2 * x)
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

    private func stroke(_ ribbon: RouteRibbon, _ a: Double, _ b: Double, _ color: UIColor, _ width: CGFloat, _ alpha: CGFloat, _ zoom: MKZoomScale, _ context: CGContext) {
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

    /// White direction marks. Drawn with the line, so they are not annotations that get deleted and reborn.
    private func drawChevrons(_ ribbon: RouteRibbon, zoomScale: MKZoomScale, in mapRect: MKMapRect, context: CGContext) {
        let total = ribbon.total
        let start = ribbon.traveled + 180
        let end = min(total, ribbon.traveled + 7_000)
        guard end > start else { return }
        let len = 8 / zoomScale
        let wing = 5.2 / zoomScale
        let pad = mapRect.insetBy(dx: -2_000, dy: -2_000)
        var m = ceil(start / 220) * 220
        context.saveGState()
        context.setLineCap(.round)
        context.setLineJoin(.round)
        while m < end {
            let mp = ribbon.mapPoint(at: m)
            if pad.contains(mp) {
                let br = Geo.bearing(
                    Geo.point(along: ribbon.line, meters: max(0, m - 16), cumulative: ribbon.cum),
                    Geo.point(along: ribbon.line, meters: min(total, m + 16), cumulative: ribbon.cum)
                ) * .pi / 180
                let dx = CGFloat(sin(br)), dy = CGFloat(-cos(br))
                let px = CGFloat(cos(br)), py = CGFloat(sin(br))
                let c = point(for: mp)
                let tip = CGPoint(x: c.x + dx * len, y: c.y + dy * len)
                let left = CGPoint(x: c.x - dx * len * 0.15 + px * wing, y: c.y - dy * len * 0.15 + py * wing)
                let right = CGPoint(x: c.x - dx * len * 0.15 - px * wing, y: c.y - dy * len * 0.15 - py * wing)
                let v = CGMutablePath()
                v.move(to: left)
                v.addLine(to: tip)
                v.addLine(to: right)
                context.setStrokeColor(UIColor(hex: 0x042F2C).cgColor)
                context.setLineWidth(5.2 / zoomScale)
                context.addPath(v)
                context.strokePath()
                context.setStrokeColor(UIColor.white.cgColor)
                context.setLineWidth(2.6 / zoomScale)
                context.addPath(v)
                context.strokePath()
            }
            m += 220
        }
        context.restoreGState()
    }
}
