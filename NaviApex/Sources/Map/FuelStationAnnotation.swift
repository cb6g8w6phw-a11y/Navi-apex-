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
    private let glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let pumpIcon = UIImageView(image: UIImage(systemName: "fuelpump.fill"))
    private let priceLabel = UILabel()
    private let stack = UIStackView()

    override init(annotation: MLNAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 82, height: 30)
        backgroundColor = .clear
        isOpaque = false

        glass.frame = bounds
        glass.layer.cornerRadius = 10
        glass.clipsToBounds = true
        glass.layer.borderWidth = 1
        glass.layer.borderColor = UIColor.white.withAlphaComponent(0.30).cgColor
        glass.isUserInteractionEnabled = false
        addSubview(glass)

        pumpIcon.image = UIImage(systemName: "fuelpump.fill")
        pumpIcon.tintColor = UIColor(red: 0.96, green: 0.80, blue: 0.49, alpha: 1)
        pumpIcon.contentMode = .scaleAspectFit
        pumpIcon.setContentHuggingPriority(.required, for: .horizontal)
        pumpIcon.widthAnchor.constraint(equalToConstant: 12).isActive = true
        pumpIcon.heightAnchor.constraint(equalToConstant: 14).isActive = true

        priceLabel.font = .systemFont(ofSize: 11, weight: .bold)
        priceLabel.textColor = .white
        priceLabel.textAlignment = .left
        priceLabel.adjustsFontSizeToFitWidth = true
        priceLabel.minimumScaleFactor = 0.85

        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(pumpIcon)
        stack.addArrangedSubview(priceLabel)
        glass.contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor, constant: -7),
            stack.topAnchor.constraint(equalTo: glass.contentView.topAnchor, constant: 3),
            stack.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -3)
        ])

        if let item = annotation as? FuelStationAnnotation { configure(for: item) }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(for annotation: FuelStationAnnotation) {
        let amount = annotation.price.pricePerLiter.formatted(
            .number.locale(Locale(identifier: "de_DE")).precision(.fractionLength(3))
        )
        priceLabel.text = amount
        accessibilityLabel = "\(annotation.station.name), \(annotation.fuelKind.displayName), \(amount) euro za litr"
    }
}
