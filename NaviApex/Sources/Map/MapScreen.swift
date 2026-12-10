import SwiftUI

struct MapScreen: View {
    @StateObject private var location = LocationService()
    @State private var followsUser = true
    @State private var recenterToken = 0
    @State private var reports: [RoadReport] = []
    @State private var selectedReport: RoadReport?
    @State private var activeFuelSheet: FuelSheet?
    @State private var fuelStations: [FuelStation] = []
    @State private var didAttemptMapFuelLoad = false
    @State private var searchQuery = ""
    @State private var searchResults: [PlaceSearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?
    @State private var selectedDestination: PlaceSearchResult?
    @AppStorage("NaviApex.preferredFuelKind") private var preferredFuelRawValue = FuelKind.diesel.rawValue
    @AppStorage("NaviApex.mapFuelStationLimit") private var mapFuelStationLimit = 5

    private var preferredFuelKind: FuelKind {
        FuelKind(rawValue: preferredFuelRawValue) ?? .diesel
    }

    private enum FuelSheet: String, Identifiable {
        case settings
        var id: String { rawValue }
    }

    var body: some View {
        ZStack {
            MapLibreView(
                location: location.location,
                followsUser: followsUser,
                recenterToken: recenterToken,
                reports: reports,
                fuelStations: fuelStations,
                preferredFuelKind: preferredFuelKind,
                maxFuelStationsToShow: mapFuelStationLimit,
                destination: selectedDestination,
                onSelectReport: { selectedReport = $0 }
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                Spacer()
                if let selectedReport {
                    reportDetails(selectedReport)
                        .padding(.bottom, 12)
                }
                HStack {
                    Spacer()
                    locationButton
                }
                .padding(.bottom, 12)
                bottomStatus
                destinationSearch
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 22)
        }
        .background(Color.black)
        .onAppear { location.start() }
        .onChange(of: location.location?.coordinate.latitude) { _ in
            if let currentLocation = location.location { loadMapFuelPrices(for: currentLocation) }
        }
        .onDisappear {
            searchTask?.cancel()
            location.stop()
        }
        .onChange(of: searchQuery) { newValue in
            if selectedDestination?.title == newValue { return }
            scheduleDestinationSearch(for: newValue)
        }
        .sheet(item: $activeFuelSheet, onDismiss: {
            if let currentLocation = location.location { loadMapFuelPrices(for: currentLocation) }
        }) { sheet in
            switch sheet {
            case .settings:
                AutoFuelSettingsView(locationService: location)
                    .preferredColorScheme(.dark)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [ApexGlassPalette.accentSoft.opacity(0.95), ApexGlassPalette.accent.opacity(0.72)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(.white.opacity(0.48), lineWidth: 1)
                    }
                    .shadow(color: ApexGlassPalette.accent.opacity(0.22), radius: 12, y: 4)
                Image(systemName: "location.north.circle.fill")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.82))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text("NAVI")
                        .foregroundStyle(.white)
                    Text("APEX")
                        .foregroundStyle(ApexGlassPalette.accentSoft)
                }
                .font(.system(size: 15, weight: .black, design: .rounded))
                .tracking(2.2)

                HStack(spacing: 5) {
                    Circle()
                        .fill(location.location == nil ? Color.orange : Color.green)
                        .frame(width: 5, height: 5)
                    Text(location.location == nil ? "ŁĄCZENIE Z GPS" : "GOTOWY DO DROGI")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .tracking(1.05)
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                }
            }

            Spacer(minLength: 4)

            ApexGlassIconButton(
                systemName: "slider.horizontal.3",
                accessibilityTitle: "Ustawienia"
            ) {
                activeFuelSheet = .settings
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.17), .white.opacity(0.045), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.42), .white.opacity(0.13), .white.opacity(0.07)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: .black.opacity(0.30), radius: 26, x: 0, y: 12)
        }
    }

    private func reportDetails(_ report: RoadReport) -> some View {
        HStack(spacing: 12) {
            Image(systemName: report.type.symbolName)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Color(uiColor: report.type.markerColor), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(report.type.displayName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                Text(report.details ?? "Zgłoszenie • \(report.source.displayName) • \(report.updatedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .lineLimit(2)
            }
            Spacer()
            ApexGlassIconButton(systemName: "xmark", accessibilityTitle: "Zamknij szczegóły zgłoszenia") {
                selectedReport = nil
            }
        }
        .padding(13)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.23), lineWidth: 1))
                .shadow(color: .black.opacity(0.24), radius: 20, y: 8)
        }
    }

    private var bottomStatus: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(location.location == nil ? Color.orange.opacity(0.16) : ApexGlassPalette.accent.opacity(0.16))
                    .frame(width: 42, height: 42)
                Circle()
                    .stroke(.white.opacity(0.12), lineWidth: 1)
                    .frame(width: 42, height: 42)
                Image(systemName: location.location == nil ? "location.slash.fill" : "location.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(location.location == nil ? .orange : ApexGlassPalette.accentSoft)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(location.location == nil ? "Sygnał GPS" : "Pozycja ustalona")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(location.location.map { currentLocation in
                    "Dokładność ±\(Int(currentLocation.horizontalAccuracy)) m"
                } ?? locationStatusText)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 5)

            VStack(alignment: .trailing, spacing: 5) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(location.location == nil ? Color.orange : Color.green)
                        .frame(width: 6, height: 6)
                    Text(location.location == nil ? "SZUKAM" : "GPS LIVE")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .tracking(0.9)
                        .foregroundStyle(location.location == nil ? .orange : .green)
                }
                Text("NAVI APEX")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.38))
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.15), .white.opacity(0.035), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(.white.opacity(0.27), lineWidth: 1
                        )
                }
                .shadow(color: .black.opacity(0.30), radius: 24, x: 0, y: 10)
        }
    }

    private var locationButton: some View {
        Button {
            if location.authorizationStatus == .notDetermined {
                location.requestPermission()
            }
            followsUser = true
            recenterToken += 1
        } label: {
            Image(systemName: "location.north.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(ApexGlassPalette.accentSoft)
                .frame(width: 48, height: 48)
                .background {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay(Circle().fill(ApexGlassPalette.accent.opacity(0.13)))
                        .overlay(Circle().stroke(.white.opacity(0.34), lineWidth: 1))
                        .shadow(color: .black.opacity(0.28), radius: 16, y: 7)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Wróć do mojej lokalizacji")
        .accessibilityHint("Wyśrodkuj mapę na aktualnej pozycji GPS")
    }

    private var destinationSearch: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ApexGlassPalette.accentSoft)

                TextField("Dokąd jedziemy?", text: $searchQuery)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.search)

                if isSearching {
                    ProgressView()
                        .tint(ApexGlassPalette.accentSoft)
                } else if !searchQuery.isEmpty {
                    Button {
                        searchTask?.cancel()
                        searchQuery = ""
                        searchResults = []
                        searchError = nil
                        isSearching = false
                        selectedDestination = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Wyczyść wyszukiwanie")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            if !searchResults.isEmpty {
                Rectangle()
                    .fill(.white.opacity(0.13))
                    .frame(height: 1)

                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(searchResults) { result in
                            Button {
                                selectDestination(result)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "mappin.and.ellipse")
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(ApexGlassPalette.accentSoft)
                                        .frame(width: 30)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(result.title)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Text(result.subtitle.isEmpty ? "OpenStreetMap" : result.subtitle)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(ApexGlassPalette.textSecondary)
                                            .lineLimit(2)
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: "arrow.up.left")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                                .padding(.horizontal, 15)
                                .padding(.vertical, 11)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if result.id != searchResults.last?.id {
                                Rectangle()
                                    .fill(.white.opacity(0.08))
                                    .frame(height: 1)
                                    .padding(.leading, 56)
                            }
                        }
                    }
                }
                .frame(maxHeight: 230)
            } else if let searchError {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                    Text(searchError)
                        .lineLimit(2)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ApexGlassPalette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            } else if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).count < 3,
                      !searchQuery.isEmpty,
                      selectedDestination?.title != searchQuery {
                Text("Wpisz co najmniej 3 znaki")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.15), .white.opacity(0.035), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(.white.opacity(0.28), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.30), radius: 24, x: 0, y: 10)
        }
    }

    private func scheduleDestinationSearch(for rawQuery: String) {
        searchTask?.cancel()
        searchResults = []
        searchError = nil

        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 3 else {
            isSearching = false
            return
        }

        isSearching = true
        searchTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 850_000_000)
                guard !Task.isCancelled else { return }

                let results = try await PhotonPlaceSearchService.search(query: query)
                guard !Task.isCancelled,
                      searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }

                searchResults = results
                isSearching = false
                searchError = results.isEmpty ? "Nie znaleziono pasujących miejsc." : nil
            } catch is CancellationError {
                // A newer query replaced this one.
            } catch {
                guard !Task.isCancelled,
                      searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
                isSearching = false
                searchError = "Nie udało się pobrać wyników. Spróbuj ponownie."
            }
        }
    }

    private func selectDestination(_ destination: PlaceSearchResult) {
        searchTask?.cancel()
        selectedDestination = destination
        searchQuery = destination.title
        searchResults = []
        searchError = nil
        isSearching = false
        followsUser = false
    }

    private func loadMapFuelPrices(for currentLocation: CLLocation) {
        guard !didAttemptMapFuelLoad, FuelAPIKeyStore().hasKey else { return }
        didAttemptMapFuelLoad = true
        Task {
            do {
                fuelStations = try await FuelSearchService().searchNearby(
                    latitude: currentLocation.coordinate.latitude,
                    longitude: currentLocation.coordinate.longitude,
                    radiusKilometers: 10
                )
            } catch {
                // Fuel prices are optional map data; GPS and the map remain usable if the API is unavailable.
            }
        }
    }

    private var locationStatusText: String {
        switch location.authorizationStatus {
        case .notDetermined: "Zezwól na dostęp do lokalizacji"
        case .denied: "Dostęp do lokalizacji wyłączony"
        case .restricted: "Lokalizacja niedostępna"
        case .authorizedAlways, .authorizedWhenInUse: "Oczekiwanie na pozycję"
        @unknown default: "Status GPS nieznany"
        }
    }
}
