import CoreLocation
import MapLibre
import UIKit

final class FuelStationAnnotation: NSObject, MLNAnnotation {
    let station: FuelStation
    let fuelKind: FuelKind
    let price: FuelPrice

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: station.latitude, longitude: station.longitude)
    }
    var title: String? { station.name }
    var subtitle: String? {
        "\(fuelKind.displayName): \(price.pricePerLiter.formatted(.number.locale(Locale(identifier: "de_DE")).precision(.fractionLength(3)))) €/l"
    }

    init?(station: FuelStation, fuelKind: FuelKind) {
        guard let price = station.price(for: fuelKind) else { return nil }
        self.station = station
        self.fuelKind = fuelKind
        self.price = price
        super.init()
    }
}

final class FuelStationAnnotationView: MLNAnnotationView {
    private let priceLabel = UILabel()

    override init(annotation: MLNAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 88, height: 32)
        backgroundColor = .clear
        isOpaque = false
        priceLabel.frame = bounds
        priceLabel.textAlignment = .center
        priceLabel.font = .systemFont(ofSize: 11, weight: .bold)
        priceLabel.textColor = UIColor(red: 0.98, green: 0.92, blue: 0.79, alpha: 1)
        priceLabel.backgroundColor = UIColor(red: 0.055, green: 0.075, blue: 0.105, alpha: 0.96)
        priceLabel.layer.cornerRadius = 11
        priceLabel.layer.masksToBounds = true
        priceLabel.layer.borderWidth = 1
        priceLabel.layer.borderColor = UIColor(red: 0.88, green: 0.78, blue: 0.59, alpha: 0.9).cgColor
        addSubview(priceLabel)
        if let item = annotation as? FuelStationAnnotation { configure(for: item) }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(for annotation: FuelStationAnnotation) {
        let amount = annotation.price.pricePerLiter.formatted(
            .number.locale(Locale(identifier: "de_DE")).precision(.fractionLength(3))
        )
        priceLabel.text = "\(amount) €/l"
        accessibilityLabel = "\(annotation.station.name), \(annotation.fuelKind.displayName), \(amount) euro za litr"
    }
}
