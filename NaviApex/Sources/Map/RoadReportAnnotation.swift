import CoreLocation
import MapLibre
import UIKit

private enum WazeMapIconFactory {
    private struct Style { let symbol: String; let color: UIColor }

    static func image(for report: RoadReport) -> UIImage {
        let style = style(for: report)
        let size = CGSize(width: 36, height: 36)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let outer = UIBezierPath(ovalIn: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1))
            UIColor.black.withAlphaComponent(0.30).setFill()
            let shadowPath = outer.copy() as! UIBezierPath
            shadowPath.apply(CGAffineTransform(translationX: 0, y: 1))
            shadowPath.fill()
            UIColor.white.setFill()
            outer.fill()
            style.color.setFill()
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size).insetBy(dx: 3.2, dy: 3.2)).fill()
            let cfg = UIImage.SymbolConfiguration(pointSize: 17, weight: .black)
            let glyph = UIImage(systemName: style.symbol, withConfiguration: cfg)?
                .withTintColor(.white, renderingMode: .alwaysOriginal)
                ?? UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: cfg)?
                .withTintColor(.white, renderingMode: .alwaysOriginal)
            glyph?.draw(in: CGRect(x: 8.5, y: 8.5, width: 19, height: 19))
        }
    }

    private static func style(for report: RoadReport) -> Style {
        let metadata = report.details?.components(separatedBy: " • ").first ?? ""
        let fields = metadata.split(separator: "|", omittingEmptySubsequences: false)
        let kind = fields.count > 1 ? String(fields[1]).uppercased() : ""
        let subtype = fields.count > 2 ? String(fields[2]).uppercased() : ""
        let title = report.mapDisplayTitle.lowercased()

        if subtype.contains("POLICE_WITH_MOBILE_CAMERA") || subtype.contains("POLICE_MOBILE_CAMERA") ||
            (kind == "POLICE" && !subtype.contains("SPEED_CAMERA")) ||
            title.contains("polic") || title.contains("kontrol") || title.contains("patrol") {
            return Style(symbol: "person.crop.circle.fill", color: UIColor(red: 0.08, green: 0.48, blue: 0.91, alpha: 1))
        }
        if subtype.contains("SPEED_CAMERA") || subtype.contains("RED_LIGHT_CAMERA") ||
            subtype.contains("AVERAGE_SPEED") || subtype == "CAMERA" ||
            report.type == .speedCamera || report.type == .redLightCamera ||
            report.type == .averageSpeedCamera || report.type == .mobileSpeedCamera {
            return Style(symbol: "camera.fill", color: UIColor(red: 0.08, green: 0.55, blue: 0.91, alpha: 1))
        }
        if kind == "ACCIDENT" || title.contains("wypad") || title.contains("unfall") || title.contains("koliz") {
            return Style(symbol: "car.side.fill", color: UIColor(red: 0.94, green: 0.25, blue: 0.19, alpha: 1))
        }
        if kind == "JAM" || title.contains("korek") || title.contains("stau") || title.contains("stockend") || title.contains("spowol") {
            return Style(symbol: "car.2.fill", color: UIColor(red: 0.91, green: 0.19, blue: 0.24, alpha: 1))
        }
        if subtype.contains("WEATHER") || subtype.contains("FOG") || title.contains("pogod") ||
            title.contains("wetter") || title.contains("mgł") || title.contains("regen") || title.contains("deszcz") {
            return Style(symbol: "cloud.heavyrain.fill", color: UIColor(red: 0.16, green: 0.57, blue: 0.83, alpha: 1))
        }
        if kind == "ROAD_CLOSED" || subtype.contains("LANE_CLOSED") || title.contains("zamknię") ||
            title.contains("gesperr") || title.contains("sperrung") {
            return Style(symbol: "road.lanes", color: UIColor(red: 0.82, green: 0.19, blue: 0.22, alpha: 1))
        }
        if kind == "CONSTRUCTION" || subtype.contains("CONSTRUCTION") || title.contains("robot") || title.contains("baustell") {
            return Style(symbol: "cone.fill", color: UIColor(red: 0.98, green: 0.48, blue: 0.08, alpha: 1))
        }
        if subtype.contains("SHOULDER") || subtype.contains("CAR_STOPPED") || title.contains("pobocz") || title.contains("seitenstreif") {
            return Style(symbol: "car.side.fill", color: UIColor(red: 0.98, green: 0.62, blue: 0.08, alpha: 1))
        }
        if kind == "CHIT_CHAT" || title.contains("chat") {
            return Style(symbol: "ellipsis.bubble.fill", color: UIColor(red: 0.10, green: 0.72, blue: 0.39, alpha: 1))
        }
        if title.contains("pomoc") || title.contains("hilfe") || title.contains("help") {
            return Style(symbol: "lifepreserver.fill", color: UIColor(red: 0.10, green: 0.72, blue: 0.39, alpha: 1))
        }
        return Style(symbol: "exclamationmark.triangle.fill", color: UIColor(red: 0.98, green: 0.66, blue: 0.08, alpha: 1))
    }
}

final class RoadReportAnnotation: NSObject, MLNAnnotation {
    let report: RoadReport

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: report.latitude, longitude: report.longitude)
    }

    var title: String? { report.mapDisplayTitle }
    var subtitle: String? { report.mapDisplayDetails }

    init(report: RoadReport) {
        self.report = report
        super.init()
    }
}

final class RoadReportAnnotationView: MLNAnnotationView {
    private let symbolView = UIImageView()

    override init(annotation: MLNAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 30, height: 30)
        backgroundColor = .clear
        isOpaque = false

        symbolView.frame = bounds
        symbolView.contentMode = .scaleAspectFit
        symbolView.clipsToBounds = false
        addSubview(symbolView)

        if let item = annotation as? RoadReportAnnotation {
            configure(for: item.report)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(for report: RoadReport) {
        symbolView.image = report.source == .imported ? WazeMapIconFactory.image(for: report) : UIImage(systemName: report.mapSymbolName)
        accessibilityLabel = report.mapDisplayTitle
    }
}

extension RoadReportType {
    var displayName: String {
        switch self {
        case .speedCamera: "Fotoradar"
        case .redLightCamera: "Kamera na czerwonym świetle"
        case .averageSpeedCamera: "Odcinkowy pomiar prędkości"
        case .mobileSpeedCamera: "Fotoradar mobilny"
        case .police: "Policja / kontrola"
        case .policeAircraft: "Helikopter policyjny"
        case .accident: "Wypadek"
        case .hazard: "Niebezpieczeństwo"
        case .roadworks: "Roboty drogowe"
        }
    }

    var symbolName: String {
        switch self {
        case .speedCamera, .mobileSpeedCamera, .averageSpeedCamera: "camera.fill"
        case .redLightCamera: "trafficlight.fill"
        case .police, .policeAircraft: "person.fill"
        case .accident: "car.fill"
        case .hazard: "exclamationmark.triangle.fill"
        case .roadworks: "cone.fill"
        }
    }

    var markerColor: UIColor {
        switch self {
        case .speedCamera, .mobileSpeedCamera, .averageSpeedCamera, .redLightCamera:
            UIColor(red: 0.88, green: 0.20, blue: 0.24, alpha: 1)
        case .police, .policeAircraft:
            UIColor(red: 0.16, green: 0.43, blue: 0.91, alpha: 1)
        case .accident:
            UIColor(red: 0.91, green: 0.25, blue: 0.22, alpha: 1)
        case .hazard:
            UIColor(red: 0.96, green: 0.58, blue: 0.12, alpha: 1)
        case .roadworks:
            UIColor(red: 0.96, green: 0.53, blue: 0.12, alpha: 1)
        }
    }
}

extension RoadReportSource {
    var displayName: String {
        switch self {
        case .community: "społeczność"
        case .official: "źródło oficjalne"
        case .imported: "Waze"
        }
    }
}

extension RoadReport {
    var mapDisplayTitle: String {
        let parts = details?.components(separatedBy: " • ") ?? []
        if parts.first?.hasPrefix("WAZE|") == true, parts.count > 1 { return parts[1] }
        if source == .imported, let first = parts.first, !first.isEmpty { return first }
        return type.displayName
    }

    var mapDisplayDetails: String? {
        guard source == .imported else { return details }
        let parts = details?.components(separatedBy: " • ") ?? []
        let remainder = parts.dropFirst().filter { !$0.isEmpty }
        return remainder.isEmpty ? "Zgłoszenie z Waze" : remainder.joined(separator: " • ")
    }

    var mapSymbolName: String {
        guard source == .imported else { return type.symbolName }
        let title = mapDisplayTitle.lowercased()
        if title.contains("korek") || title.contains("zator") || title.contains("spowolnienie") || title.contains("zatrzymany ruch") || title.contains("stockender verkehr") {
            return "car.2.fill"
        }
        if title.contains("mgła") || title.contains("pogoda") || title.contains("śliska") || title.contains("zalana") {
            return "cloud.fill"
        }
        if title.contains("zamknięta") || title.contains("zamknięty pas") || title.contains("zamkniety pas") || title.contains("sperrung") || title.contains("gesperrte spur") {
            return "xmark"
        }
        if title.contains("dziura") || title.contains("przeszkoda") || title.contains("zagrożenie") {
            return "exclamationmark.triangle.fill"
        }
        if title.contains("roboty") {
            return "cone.fill"
        }
        if title.contains("policja") || title.contains("polic") || title.contains("patrol") || title.contains("kontrola") || title.contains("kontrol") {
            return "person.fill"
        }
        if title.contains("wypadek") || title.contains("kolizja") || title.contains("auto na") {
            return "car.fill"
        }
        if title.contains("fotoradar") || title.contains("pomiar prędkości") || title.contains("blitzer") || title.contains("speed camera") {
            return "camera.fill"
        }
        return type.symbolName
    }

    var mapMarkerColor: UIColor {
        guard source == .imported else { return type.markerColor }
        let title = mapDisplayTitle.lowercased()
        if title.contains("polic") || title.contains("patrol") || title.contains("kontrol") {
            return UIColor(red: 0.16, green: 0.43, blue: 0.91, alpha: 1)
        }
        if title.contains("stau") || title.contains("korek") || title.contains("unfall") ||
            title.contains("wypadek") || title.contains("blitzer") || title.contains("fotoradar") {
            return UIColor(red: 0.88, green: 0.20, blue: 0.24, alpha: 1)
        }
        if title.contains("wetter") || title.contains("pogod") || title.contains("mgła") {
            return UIColor(red: 0.20, green: 0.55, blue: 0.88, alpha: 1)
        }
        return UIColor(red: 0.96, green: 0.58, blue: 0.12, alpha: 1)
    }

    var mapIconImage: UIImage? { WazeMapIconFactory.image(for: self) }

}
