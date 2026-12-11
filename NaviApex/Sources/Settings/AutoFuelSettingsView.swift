import SwiftUI

struct AutoFuelSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var locationService: LocationService
    @State private var activeSection: SettingsSection?

    private enum SettingsSection: String, Identifiable {
        case vehicle, fuel, stations, routing, diagnostics
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ApexGlassBackdrop()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("CENTRUM KONTROLI")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(2.1)
                                .foregroundStyle(ApexGlassPalette.accent)
                            Text("Auto i paliwo")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Wszystkie dane samochodu i ustawienia paliwa w jednym miejscu.")
                                .font(.system(size: 13))
                                .foregroundStyle(ApexGlassPalette.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 7)

                        sectionCard(title: "Auto", subtitle: "Zdjęcie, dane pojazdu, bak, spalanie i przebieg", symbol: "car.side.fill") {
                            activeSection = .vehicle
                        }
                        sectionCard(title: "Paliwo", subtitle: "Rodzaj paliwa, ceny, klucz API i liczba stacji na mapie", symbol: "fuelpump.fill") {
                            activeSection = .fuel
                        }
                        sectionCard(title: "Stacje paliw", subtitle: "Wyszukaj stacje i sprawdź ceny w pobliżu", symbol: "map.fill") {
                            activeSection = .stations
                        }
                        sectionCard(title: "Nawigacja online", subtitle: "Silnik tras, darmowy klucz API i prowadzenie samochodowe", symbol: "arrow.triangle.turn.up.right.diamond.fill") {
                            activeSection = .routing
                        }
                        sectionCard(title: "Diagnostyka", subtitle: "Zapisz i skopiuj log po nieoczekiwanym zamknięciu aplikacji", symbol: "stethoscope") {
                            activeSection = .diagnostics
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("Ustawienia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Gotowe") { dismiss() }
                        .foregroundStyle(ApexGlassPalette.accent)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .tint(ApexGlassPalette.accent)
        .sheet(item: $activeSection) { section in
            switch section {
            case .vehicle:
                VehicleProfileView()
                    .preferredColorScheme(.dark)
            case .fuel:
                FuelSettingsView()
                    .preferredColorScheme(.dark)
            case .stations:
                FuelStationsView(locationService: locationService)
                    .preferredColorScheme(.dark)
            case .routing:
                RoutingSettingsView()
                    .preferredColorScheme(.dark)
            case .diagnostics:
                RouteDiagnosticsView()
                    .preferredColorScheme(.dark)
            }
        }
    }

    private func sectionCard(title: String, subtitle: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ApexGlassCard {
                HStack(spacing: 13) {
                    Image(systemName: symbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(ApexGlassPalette.accentSoft)
                        .frame(width: 46, height: 46)
                        .background(ApexGlassPalette.accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(ApexGlassPalette.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
