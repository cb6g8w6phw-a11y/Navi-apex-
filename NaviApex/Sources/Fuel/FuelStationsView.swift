import CoreLocation
import SwiftUI

struct FuelStationsView: View {
    @ObservedObject var locationService: LocationService
    @Environment(\.dismiss) private var dismiss
    @State private var stations: [FuelStation] = []
    @State private var radius = 10
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var lastUpdated: Date?
    @State private var showingSettings = false
    private let service = FuelSearchService()
    private var location: CLLocation? { locationService.location }

    var body: some View {
        NavigationStack {
            ZStack {
                ApexGlassBackdrop()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 17) {
                        intro
                        searchPanel
                        if isLoading {
                            loadingState
                        } else if let errorMessage {
                            messageState(title: "Nie udało się pobrać cen", detail: errorMessage, symbol: "wifi.exclamationmark")
                        } else if stations.isEmpty {
                            messageState(title: "Stacje w Twojej okolicy", detail: "Wybierz promień i rozpocznij wyszukiwanie aktualnych cen paliw.", symbol: "fuelpump")
                        } else {
                            resultsHeader
                            ForEach(sortedStations) { station in
                                stationCard(station)
                            }
                            attribution
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Stacje paliw")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    ApexGlassIconButton(systemName: "gearshape.fill", accessibilityTitle: "Ustawienia klucza API") {
                        showingSettings = true
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Gotowe") { dismiss() }
                        .foregroundStyle(ApexGlassPalette.accent)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingSettings) {
                FuelSettingsView().preferredColorScheme(.dark)
            }
        }
        .tint(ApexGlassPalette.accent)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PALIWO • CENY NA ŻYWO")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(2)
                .foregroundStyle(ApexGlassPalette.accent)
            Text("Znajdź najlepszą cenę.")
                .font(.system(size: 27, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Porównaj Diesel, E5 i E10 w pobliżu.")
                .font(.system(size: 12))
                .foregroundStyle(ApexGlassPalette.textSecondary)
        }
        .padding(.vertical, 5)
    }

    private var searchPanel: some View {
        ApexGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Obszar wyszukiwania", systemImage: "scope")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Menu {
                        ForEach([5, 10, 15, 25], id: \.self) { value in
                            Button("\(value) km") { radius = value }
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Text("\(radius) km")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(ApexGlassPalette.accentSoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(.white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                    }
                }
                Button(action: search) {
                    HStack(spacing: 9) {
                        if isLoading {
                            ProgressView().tint(.black)
                        } else {
                            Image(systemName: "magnifyingglass")
                        }
                        Text(isLoading ? "Wyszukiwanie…" : "Szukaj stacji")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(Color.black.opacity(0.9))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            colors: [ApexGlassPalette.accentSoft, ApexGlassPalette.accent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                    )
                    .shadow(color: ApexGlassPalette.accent.opacity(0.16), radius: 12, y: 5)
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
                HStack(spacing: 7) {
                    Image(systemName: "clock")
                    Text(lastUpdated.map { "Aktualizacja: \($0.formatted(date: .omitted, time: .shortened))" } ?? "Dane pobierane wyłącznie na Twoje żądanie")
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(ApexGlassPalette.textSecondary)
            }
        }
    }

    private var loadingState: some View {
        ApexGlassCard {
            VStack(spacing: 12) {
                ProgressView().tint(ApexGlassPalette.accent).scaleEffect(1.15)
                Text("Szukam stacji w pobliżu…")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Pobieram dostępne ceny z Tankerkönig.")
                    .font(.system(size: 11))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        }
    }

    private var resultsHeader: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Wyniki w pobliżu")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("\(stations.count) stacji • promień \(radius) km")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
            Spacer()
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ApexGlassPalette.accent)
        }
        .padding(.top, 3)
    }

    private func stationCard(_ station: FuelStation) -> some View {
        ApexGlassCard(cornerRadius: 21) {
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "fuelpump.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(ApexGlassPalette.accent)
                        .frame(width: 38, height: 38)
                        .background(ApexGlassPalette.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(station.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if let address = station.address {
                            Text(address)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(ApexGlassPalette.textSecondary)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 4)
                    if let location {
                        Text(String(format: "%.1f km", distance(to: station, from: location)))
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(ApexGlassPalette.accentSoft)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(.white.opacity(0.07), in: Capsule())
                    }
                }
                HStack(spacing: 8) {
                    priceTile("Diesel", kind: .diesel, station: station)
                    priceTile("Super E5", kind: .e5, station: station)
                    priceTile("Super E10", kind: .e10, station: station)
                }
            }
        }
    }

    private func priceTile(_ title: String, kind: FuelKind, station: FuelStation) -> some View {
        VStack(spacing: 5) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(ApexGlassPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if let price = station.price(for: kind) {
                Text(price.pricePerLiter.formatted(.number.locale(Locale(identifier: "de_DE")).precision(.fractionLength(3))))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                Text("€/l")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.accent)
            } else {
                Text("—")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                Text("brak danych")
                    .font(.system(size: 8))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.white.opacity(0.055))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(.white.opacity(0.09), lineWidth: 1))
        }
    }

    private func messageState(title: String, detail: String, symbol: String) -> some View {
        ApexGlassCard {
            VStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 27, weight: .light))
                    .foregroundStyle(ApexGlassPalette.accent)
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    private var attribution: some View {
        Text("Źródło cen: Tankerkönig / MTS-K · CC BY 4.0. Ceny mogą się zmieniać.")
            .font(.system(size: 9))
            .foregroundStyle(ApexGlassPalette.textSecondary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.top, 2)
    }

    private var sortedStations: [FuelStation] {
        guard let location else { return stations }
        return stations.sorted { distance(to: $0, from: location) < distance(to: $1, from: location) }
    }

    private func search() {
        guard !isLoading else { return }
        guard let location else {
            errorMessage = "Czekam na pozycję GPS. Upewnij się, że lokalizacja jest włączona."
            return
        }
        isLoading = true
        errorMessage = nil
        Task {
            do {
                let found = try await service.searchNearby(
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude,
                    radiusKilometers: radius
                )
                stations = found
                lastUpdated = Date()
                isLoading = false
            } catch {
                errorMessage = error.localizedDescription
                isLoading = false
            }
        }
    }

    private func distance(to station: FuelStation, from location: CLLocation) -> Double {
        CLLocation(latitude: station.latitude, longitude: station.longitude).distance(from: location) / 1000
    }
}
