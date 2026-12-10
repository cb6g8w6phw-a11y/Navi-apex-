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
            VStack(spacing: 0) {
                searchControls
                if isLoading {
                    Spacer()
                    ProgressView("Szukam stacji w pobliżu…")
                    Spacer()
                } else if let errorMessage {
                    Spacer()
                    emptyState("Nie udało się pobrać cen", detail: errorMessage)
                    Spacer()
                } else if stations.isEmpty {
                    Spacer()
                    emptyState("Ceny paliw w pobliżu", detail: "Naciśnij „Szukaj stacji”, aby pobrać aktualne ceny z Tankerkönig.")
                    Spacer()
                } else {
                    resultsList
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Ceny paliw")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Ustawienia klucza API")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Zamknij") { dismiss() }
                }
            }
            .sheet(isPresented: $showingSettings) {
                FuelSettingsView().preferredColorScheme(.dark)
            }
        }
        .tint(Color(red: 0.12, green: 0.62, blue: 0.43))
    }

    private var searchControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Promień wyszukiwania", systemImage: "location.circle")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Picker("Promień", selection: $radius) {
                    ForEach([5, 10, 15, 25], id: \.self) { value in
                        Text("\(value) km").tag(value)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            Button(action: search) {
                HStack(spacing: 9) {
                    if isLoading { ProgressView().tint(.black) }
                    else { Image(systemName: "magnifyingglass") }
                    Text(isLoading ? "Pobieranie…" : "Szukaj stacji")
                        .fontWeight(.bold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .foregroundStyle(.black)
                .background(Color(red: 0.55, green: 0.95, blue: 0.78), in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(isLoading)
            if let lastUpdated {
                Text("Dane pobrane: \(lastUpdated.formatted(date: .omitted, time: .shortened)) · Tankerkönig")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("Wyszukiwanie odbywa się wyłącznie po naciśnięciu przycisku.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(.background)
    }

    private var resultsList: some View {
        List {
            Section {
                ForEach(sortedStations) { station in
                    stationRow(station)
                        .listRowInsets(EdgeInsets(top: 11, leading: 16, bottom: 11, trailing: 16))
                }
            } header: {
                Text("\(stations.count) stacji w promieniu \(radius) km")
            } footer: {
                Text("Źródło cen: Tankerkönig / MTS-K · Licencja CC BY 4.0. Ceny mogą się zmieniać.")
            }
        }
        .listStyle(.insetGrouped)
    }

    private var sortedStations: [FuelStation] {
        guard let location else { return stations }
        return stations.sorted { distance(to: $0, from: location) < distance(to: $1, from: location) }
    }

    private func stationRow(_ station: FuelStation) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(station.name).font(.headline)
                    if let address = station.address {
                        Text(address).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                if let location {
                    Text(String(format: "%.1f km", distance(to: station, from: location)))
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                pricePill("Diesel", kind: .diesel, station: station)
                pricePill("E5", kind: .e5, station: station)
                pricePill("E10", kind: .e10, station: station)
            }
        }
        .padding(.vertical, 2)
    }

    private func pricePill(_ title: String, kind: FuelKind, station: FuelStation) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            if let price = station.price(for: kind) {
                Text(price.pricePerLiter.formatted(.number.locale(Locale(identifier: "de_DE")).precision(.fractionLength(3))) + " €")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.75).lineLimit(1)
            } else {
                Text("—").font(.subheadline.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func emptyState(_ title: String, detail: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "fuelpump").font(.system(size: 34)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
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
