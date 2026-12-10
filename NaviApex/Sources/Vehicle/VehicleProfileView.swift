import PhotosUI
import SwiftUI

struct VehicleProfileView: View {
    @AppStorage("NaviApex.vehicle.name") private var vehicleName = "Mój samochód"
    @AppStorage("NaviApex.vehicle.fuelType") private var fuelTypeRaw = VehicleFuelType.diesel.rawValue
    @AppStorage("NaviApex.vehicle.tankCapacity") private var tankCapacity = 55.0
    @AppStorage("NaviApex.vehicle.fuelRemaining") private var fuelRemaining = 27.5
    @AppStorage("NaviApex.vehicle.averageConsumption") private var averageConsumption = 6.5
    @AppStorage("NaviApex.vehicle.odometer") private var odometer = 0.0
    @AppStorage("NaviApex.vehicle.photoBase64") private var vehiclePhotoBase64 = ""

    @State private var tankCapacityText = ""
    @State private var fuelRemainingText = ""
    @State private var averageConsumptionText = ""
    @State private var odometerText = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoLoadError = false
    @State private var showValidationError = false
    @State private var savedMessage = false
    @FocusState private var focusedField: NumericField?

    private enum NumericField: Hashable {
        case tank, remaining, consumption, odometer
    }

    private var fuelType: VehicleFuelType {
        VehicleFuelType(rawValue: fuelTypeRaw) ?? .diesel
    }

    private var estimatedRange: Double {
        guard averageConsumption > 0 else { return 0 }
        return max(0, fuelRemaining) / averageConsumption * 100
    }

    private var litersToFill: Double {
        max(0, tankCapacity - fuelRemaining)
    }

    private var vehiclePhoto: UIImage? {
        guard let data = Data(base64Encoded: vehiclePhotoBase64) else { return nil }
        return UIImage(data: data)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ApexGlassBackdrop()
                ScrollView {
                    VStack(spacing: 16) {
                        rangeCard
                        ApexGlassCard {
                            VStack(alignment: .leading, spacing: 14) {
                                sectionTitle("Samochód", icon: "car.side.fill")
                                PhotosPicker(selection: $selectedPhoto, matching: .images, photoLibrary: .shared()) {
                                    HStack(spacing: 14) {
                                        Group {
                                            if let vehiclePhoto {
                                                Image(uiImage: vehiclePhoto)
                                                    .resizable()
                                                    .scaledToFill()
                                            } else {
                                                ZStack {
                                                    RoundedRectangle(cornerRadius: 14)
                                                        .fill(.white.opacity(0.08))
                                                    Image(systemName: "camera.fill")
                                                        .font(.system(size: 23))
                                                        .foregroundStyle(ApexGlassPalette.accentSoft)
                                                }
                                            }
                                        }
                                        .frame(width: 92, height: 70)
                                        .clipShape(RoundedRectangle(cornerRadius: 14))
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(vehiclePhoto == nil ? "Dodaj zdjęcie auta" : "Zmień zdjęcie auta")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(.white)
                                            Text("Wybierz zdjęcie z galerii")
                                                .font(.system(size: 11))
                                                .foregroundStyle(ApexGlassPalette.textSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(ApexGlassPalette.textSecondary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .onChange(of: selectedPhoto) { item in
                                    guard let item else { return }
                                    Task {
                                        do {
                                            if let data = try await item.loadTransferable(type: Data.self),
                                               let image = UIImage(data: data),
                                               let jpeg = image.jpegData(compressionQuality: 0.78) {
                                                vehiclePhotoBase64 = jpeg.base64EncodedString()
                                                photoLoadError = false
                                            } else {
                                                photoLoadError = true
                                            }
                                        } catch {
                                            photoLoadError = true
                                        }
                                    }
                                }
                                if photoLoadError {
                                    Text("Nie udało się wczytać zdjęcia. Spróbuj wybrać inne.")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.orange)
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Nazwa pojazdu")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(ApexGlassPalette.textSecondary)
                                    TextField("Np. Audi A3", text: $vehicleName)
                                        .textInputAutocapitalization(.words)
                                        .padding(12)
                                        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Rodzaj paliwa")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(ApexGlassPalette.textSecondary)
                                    Picker("Rodzaj paliwa", selection: $fuelTypeRaw) {
                                        Text("Diesel").tag(VehicleFuelType.diesel.rawValue)
                                        Text("Benzyna E5").tag(VehicleFuelType.petrolE5.rawValue)
                                        Text("Benzyna E10").tag(VehicleFuelType.petrolE10.rawValue)
                                        Text("LPG").tag(VehicleFuelType.lpg.rawValue)
                                    }
                                    .pickerStyle(.menu)
                                    .tint(ApexGlassPalette.accentSoft)
                                }
                            }
                        }
                        ApexGlassCard {
                            VStack(alignment: .leading, spacing: 14) {
                                sectionTitle("Paliwo i spalanie", icon: "fuelpump.fill")
                                numberField("Pojemność baku", text: $tankCapacityText, suffix: "l", field: .tank)
                                numberField("Aktualne paliwo w baku", text: $fuelRemainingText, suffix: "l", field: .remaining)
                                numberField("Średnie spalanie", text: $averageConsumptionText, suffix: "l/100 km", field: .consumption)
                                HStack {
                                    Text("Do pełna brakuje")
                                        .foregroundStyle(ApexGlassPalette.textSecondary)
                                    Spacer()
                                    Text("\(litersToFill, specifier: "%.1f") l")
                                        .fontWeight(.bold)
                                        .foregroundStyle(.white)
                                }
                                .font(.system(size: 13))
                            }
                        }
                        ApexGlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                sectionTitle("Przebieg", icon: "speedometer")
                                numberField("Licznik kilometrów", text: $odometerText, suffix: "km", field: .odometer)
                            }
                        }
                        if showValidationError {
                            Text("Sprawdź wartości. Bak i spalanie muszą być większe od zera, a pozostałe liczby nie mogą być ujemne.")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if savedMessage {
                            Label("Dane samochodu zapisane na tym iPhonie", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.green)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Button(action: saveVehicleData) {
                            HStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.down.fill")
                                Text("Zapisz dane")
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(ApexGlassPalette.accentSoft, in: RoundedRectangle(cornerRadius: 15))
                        }
                        .buttonStyle(.plain)
                        Text("Dane są przechowywane lokalnie na iPhonie. Zasięg jest szacunkiem na podstawie ilości paliwa i średniego spalania — aplikacja nie odczytuje jeszcze danych z komputera pokładowego.")
                            .font(.system(size: 11))
                            .foregroundStyle(ApexGlassPalette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                    .padding(18)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Profil samochodu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Gotowe") { focusedField = nil }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Zapisz") { saveVehicleData() }
                        .fontWeight(.semibold)
                        .tint(ApexGlassPalette.accentSoft)
                }
            }
            .onAppear(perform: loadVehicleData)
        }
    }

    private var rangeCard: some View {
        ApexGlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "car.side.fill")
                        .foregroundStyle(ApexGlassPalette.accentSoft)
                    Text(vehicleName.isEmpty ? "Mój samochód" : vehicleName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(fuelTypeLabel)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(ApexGlassPalette.accentSoft)
                }
                if let vehiclePhoto {
                    Image(uiImage: vehiclePhoto)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 145)
                        .clipShape(RoundedRectangle(cornerRadius: 15))
                }
                Text("\(Int(estimatedRange.rounded())) km")
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text("Szacowany zasięg")
                    .font(.system(size: 12))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                ProgressView(value: tankCapacity > 0 ? min(max(fuelRemaining / tankCapacity, 0), 1) : 0)
                    .tint(ApexGlassPalette.accentSoft)
                Text("\(max(0, fuelRemaining), specifier: "%.1f") l w baku z \(max(0, tankCapacity), specifier: "%.0f") l")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
        }
    }

    private var fuelTypeLabel: String {
        switch fuelType {
        case .diesel: "DIESEL"
        case .petrolE5: "BENZYNA E5"
        case .petrolE10: "BENZYNA E10"
        case .lpg: "LPG"
        }
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(ApexGlassPalette.accentSoft)
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
        }
    }

    private func numberField(_ title: String, text: Binding<String>, suffix: String, field: NumericField) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(ApexGlassPalette.textSecondary)
            HStack(spacing: 8) {
                TextField("Wpisz wartość", text: text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .focused($focusedField, equals: field)
                    .onChange(of: text.wrappedValue) { _ in
                        savedMessage = false
                        showValidationError = false
                    }
                Text(suffix)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
            .padding(12)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func loadVehicleData() {
        tankCapacityText = Self.formatted(tankCapacity)
        fuelRemainingText = Self.formatted(fuelRemaining)
        averageConsumptionText = Self.formatted(averageConsumption)
        odometerText = Self.formatted(odometer)
    }

    private func saveVehicleData() {
        // Only the three fuel values are required. The odometer is optional.
        guard let tank = Self.parse(tankCapacityText), tank > 0,
              let remaining = Self.parse(fuelRemainingText), remaining >= 0,
              let consumption = Self.parse(averageConsumptionText), consumption > 0 else {
            showValidationError = true
            savedMessage = false
            return
        }

        tankCapacity = tank
        fuelRemaining = remaining
        averageConsumption = consumption
        if let distance = Self.parse(odometerText), distance >= 0 {
            odometer = distance
        }
        showValidationError = false
        savedMessage = true
        focusedField = nil
    }

    private static func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Accept Polish decimal commas, decimal dots, and accidental spaces.
        let normalized = trimmed
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\\u{00a0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    private static func formatted(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "pl_PL")).precision(.fractionLength(0...1)))
    }
}
