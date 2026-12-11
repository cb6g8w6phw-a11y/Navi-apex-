import CoreLocation
import MapLibre
import UIKit

private enum WazeReportIconAtlas {
    // Oryginalny atlas jest podzielony na dwa pliki tekstowe w App/Resources.
    // Po złączeniu i dekodowaniu PNG ma 240 × 208 px; siatka ma 5 kolumn,
    // a każda ikona zajmuje komórkę 48 × 48 px.
    static let image: CGImage? = {
        let names = ["WazeReportIconsPart1", "WazeReportIconsPart2"]
        let encoded = names.compactMap { name -> String? in
            guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
                  let value = try? String(contentsOf: url, encoding: .utf8) else { return nil }
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }.joined()
        guard !encoded.isEmpty,
              let data = Data(base64Encoded: encoded),
              let image = UIImage(data: data)?.cgImage,
              image.width == 240, image.height == 192 else {
            RouteDiagnostics.log("WAZE IKONY: nie udało się odczytać atlasu 240×192")
            return nil
        }
        RouteDiagnostics.log("WAZE IKONY: atlas poprawnie wczytany 240×192")
        return image
    }()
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
        frame = CGRect(x: 0, y: 0, width: 18, height: 18)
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
        symbolView.image = report.mapIconImage ?? UIImage(systemName: report.mapSymbolName)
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

    var mapIconIndex: Int {
        let title = mapDisplayTitle.lowercased()

        // Nazwy odpowiadają kategoriom widocznym w oryginalnym Waze.
        if title.contains("unfallschwerpunkt") || title.contains("accident hotspot") { return 15 }
        if title.contains("straßeneigenschaften") || title.contains("strasseneigenschaften") ||
            title.contains("warunki drogi") || title.contains("road conditions") { return 16 }
        if title.contains("karten-chat") || title.contains("map chat") { return 17 }
        if title.contains("blitz") || title.contains("radar") || title.contains("kamera") ||
            title.contains("camera") { return 0 }
        if title.contains("polic") || title.contains("patrol") || title.contains("kontroll") { return 1 }
        if title.contains("unfall") || title.contains("wypad") || title.contains("koliz") { return 2 }
        if title.contains("stau") || title.contains("korek") || title.contains("zator") { return 3 }
        if title.contains("stockend") || title.contains("spowol") || title.contains("slow traffic") { return 4 }
        if title.contains("wetter") || title.contains("pogod") || title.contains("mgła") ||
            title.contains("weather") { return 8 }
        if title.contains("baustell") || title.contains("robot") || title.contains("construction") { return 11 }
        if title.contains("gesperrte spur") || title.contains("zamknięty pas") ||
            title.contains("zamkniety pas") || title.contains("closed lane") { return 9 }
        if title.contains("wazer braucht hilfe") || title.contains("potrzebuje pomocy") ||
            title.contains("needs help") { return 10 }
        if title.contains("sperr") || title.contains("closure") || title.contains("blokad") { return 12 }
        if title.contains("tier") || title.contains("animal") || title.contains("zwier") { return 13 }
        if title.contains("radfahr") || title.contains("cyclist") || title.contains("rower") { return 14 }
        if title.contains("seitenstreif") || title.contains("pobocz") || title.contains("fahrzeug am straßenrand") || title.contains("pojazd na poboczu") ||
            title.contains("fahrzeug am straßenrand") || title.contains("vehicle on shoulder") { return 6 }
        if title.contains("gefahr") || title.contains("hazard") || title.contains("niebezpiec") || title.contains("inne zagrożenia") || title.contains("inne zagrozenia") {
            if title.contains("straße") || title.contains("strasse") || title.contains("road") ||
                title.contains("droga") { return 5 }
            return 7
        }

        switch type {
        case .speedCamera, .redLightCamera, .averageSpeedCamera, .mobileSpeedCamera: return 0
        case .police, .policeAircraft: return 1
        case .accident: return 2
        case .roadworks: return 11
        case .hazard: return 7
        }
    }

    var mapIconImage: UIImage? {
        guard let atlas = WazeReportIconAtlas.image, (0..<18).contains(mapIconIndex) else { return nil }
        let cell: CGFloat = 48
        let columns = 5
        let column = mapIconIndex % columns
        let row = mapIconIndex / columns
        let rect = CGRect(x: CGFloat(column) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
        guard let icon = atlas.cropping(to: rect) else { return nil }
        return UIImage(cgImage: icon, scale: 1, orientation: .up)
    }
}
