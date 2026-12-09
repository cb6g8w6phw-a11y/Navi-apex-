import CoreLocation
import MapLibre
import UIKit

final class RoadReportAnnotation: NSObject, MLNAnnotation {
    let report: RoadReport

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: report.latitude, longitude: report.longitude)
    }

    var title: String? { report.type.displayName }
    var subtitle: String? { report.details }

    init(report: RoadReport) {
        self.report = report
        super.init()
    }
}

final class RoadReportAnnotationView: MLNAnnotationView {
    private let symbolView = UIImageView()

    override init(annotation: MLNAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 42, height: 42)
        backgroundColor = .clear
        isOpaque = false
        layer.cornerRadius = 21
        layer.borderWidth = 2
        layer.borderColor = UIColor.white.cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 5
        layer.shadowOffset = CGSize(width: 0, height: 2)
        symbolView.frame = bounds.insetBy(dx: 10, dy: 10)
        symbolView.contentMode = .scaleAspectFit
        symbolView.tintColor = .white
        addSubview(symbolView)
        if let item = annotation as? RoadReportAnnotation {
            configure(for: item.report)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(for report: RoadReport) {
        backgroundColor = report.type.markerColor
        symbolView.image = UIImage(systemName: report.type.symbolName)
        accessibilityLabel = report.type.displayName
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
        case .police, .policeAircraft: "shield.lefthalf.filled"
        case .accident: "car.fill"
        case .hazard: "exclamationmark.triangle.fill"
        case .roadworks: "cone.fill"
        }
    }

    var markerColor: UIColor {
        switch self {
        case .speedCamera, .mobileSpeedCamera, .averageSpeedCamera, .redLightCamera:
            UIColor(red: 0.92, green: 0.24, blue: 0.22, alpha: 1)
        case .police, .policeAircraft:
            UIColor(red: 0.18, green: 0.43, blue: 0.95, alpha: 1)
        case .accident:
            UIColor(red: 1, green: 0.48, blue: 0.12, alpha: 1)
        case .hazard:
            UIColor(red: 0.98, green: 0.72, blue: 0.12, alpha: 1)
        case .roadworks:
            UIColor(red: 0.88, green: 0.48, blue: 0.12, alpha: 1)
        }
    }
}

extension RoadReportSource {
    var displayName: String {
        switch self {
        case .community: "społeczność"
        case .official: "źródło oficjalne"
        case .imported: "import"
        }
    }
}
