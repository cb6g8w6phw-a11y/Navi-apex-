import CoreLocation
import MapLibre
import UIKit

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
    private let bubbleLayer = CAShapeLayer()

    override init(annotation: MLNAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 18, height: 20)
        backgroundColor = .clear
        isOpaque = false

        let bubble = UIBezierPath(roundedRect: CGRect(x: 1, y: 1, width: 16, height: 14), cornerRadius: 5)
        bubble.move(to: CGPoint(x: 5, y: 13))
        bubble.addLine(to: CGPoint(x: 9, y: 19))
        bubble.addLine(to: CGPoint(x: 13, y: 13))
        bubble.close()
        bubbleLayer.path = bubble.cgPath
        bubbleLayer.fillColor = UIColor.systemOrange.cgColor
        bubbleLayer.shadowColor = UIColor.black.cgColor
        bubbleLayer.shadowOpacity = 0.18
        bubbleLayer.shadowRadius = 1.5
        bubbleLayer.shadowOffset = CGSize(width: 0, height: 1)
        layer.addSublayer(bubbleLayer)

        symbolView.frame = CGRect(x: 4, y: 3, width: 10, height: 10)
        symbolView.contentMode = .scaleAspectFit
        symbolView.tintColor = .white
        symbolView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 9, weight: .bold)
        addSubview(symbolView)

        if let item = annotation as? RoadReportAnnotation {
            configure(for: item.report)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(for report: RoadReport) {
        bubbleLayer.fillColor = report.mapMarkerColor.cgColor
        symbolView.image = UIImage(systemName: report.mapSymbolName)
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
        guard source == .imported,
              let first = details?.components(separatedBy: " • ").first,
              !first.isEmpty else {
            return type.displayName
        }
        return first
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
        if title.contains("korek") || title.contains("zator") || title.contains("spowolnienie") {
            return "car.2.fill"
        }
        if title.contains("mgła") || title.contains("pogoda") || title.contains("śliska") || title.contains("zalana") {
            return "cloud.fill"
        }
        if title.contains("zamknięta") {
            return "xmark"
        }
        if title.contains("dziura") || title.contains("przeszkoda") || title.contains("zagrożenie") {
            return "exclamationmark.triangle.fill"
        }
        if title.contains("roboty") {
            return "cone.fill"
        }
        if title.contains("policja") || title.contains("patrol") || title.contains("kontrola") {
            return "person.fill"
        }
        if title.contains("wypadek") || title.contains("kolizja") || title.contains("auto na") {
            return "car.fill"
        }
        if title.contains("fotoradar") || title.contains("pomiar prędkości") {
            return "camera.fill"
        }
        return type.symbolName
    }

    var mapMarkerColor: UIColor {
        guard source == .imported else { return type.markerColor }
        let title = mapDisplayTitle.lowercased()
        if title.contains("policja") || title.contains("patrol") || title.contains("kontrola") {
            return UIColor(red: 0.16, green: 0.43, blue: 0.91, alpha: 1)
        }
        if title.contains("korek") || title.contains("zator") || title.contains("spowolnienie") ||
            title.contains("wypadek") || title.contains("kolizja") || title.contains("fotoradar") ||
            title.contains("pomiar prędkości") || title.contains("zamknięta") {
            return UIColor(red: 0.88, green: 0.20, blue: 0.24, alpha: 1)
        }
        if title.contains("mgła") || title.contains("pogoda") || title.contains("śliska") || title.contains("zalana") {
            return UIColor(red: 0.20, green: 0.55, blue: 0.88, alpha: 1)
        }
        return UIColor(red: 0.96, green: 0.58, blue: 0.12, alpha: 1)
    }
}
