import SwiftUI

struct VehicleProfileView: View {
    @AppStorage("NaviApex.vehicle.name") private var vehicleName = "Mój samochód"
    @AppStorage("NaviApex.vehicle.fuelType") private var fuelTypeRaw = VehicleFuelType.diesel.rawValue
    @AppStorage("NaviApex.vehicle.tankCapacity") private var tankCapacity = 55.0
    @AppStorage("NaviApex.vehicle.fuelRemaining") private var fuelRemaining = 27.5
    @AppStorage("NaviApex.vehicle.averageConsumption") private var averageConsumption = 6.5
    @AppStorage("NaviApex.vehicle.odometer") private var odometer = 0.0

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
                                numberField("Pojemność baku", value: $tankCapacity, suffix: "l")
                                numberField("Aktualne paliwo w baku", value: $fuelRemaining, suffix: "l")
                                numberField("Średnie spalanie", value: $averageConsumption, suffix: "l/100 km")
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
                                numberField("Licznik kilometrów", value: $odometer, suffix: "km")
                            }
                        }
                        Text("Dane wpisujesz ręcznie. Zasięg jest szacunkiem na podstawie ilości paliwa i średniego spalania — aplikacja nie odczytuje jeszcze danych z komputera pokładowego.")
                            .font(.system(size: 11))
                            .foregroundStyle(ApexGlassPalette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Profil samochodu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Gotowe") { }
                        .tint(ApexGlassPalette.accentSoft)
                }
            }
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

    private func numberField(_ title: String, value: Binding<Double>, suffix: String) -> some View {
        NumericInputField(title: title, value: value, suffix: suffix)
    }
}

private struct NumericInputField: View {
    let title: String
    @Binding var value: Double
    let suffix: String
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(ApexGlassPalette.textSecondary)
            HStack(spacing: 8) {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .focused($isFocused)
                    .onChange(of: text) { newValue in
                        let normalized = newValue.replacingOccurrences(of: ",", with: ".")
                        if let parsed = Double(normalized), parsed.isFinite, parsed >= 0 {
                            value = parsed
                        }
                    }
                    .onChange(of: value) { newValue in
                        guard !isFocused else { return }
                        text = Self.formatted(newValue)
                    }
                    .onChange(of: isFocused) { focused in
                        if focused {
                            if text.isEmpty { text = Self.formatted(value) }
                        } else if text.isEmpty {
                            text = Self.formatted(value)
                        }
                    }
                Text(suffix)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
            .padding(12)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
        }
        .onAppear {
            text = Self.formatted(value)
        }
    }

    private static func formatted(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}
