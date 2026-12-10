import SwiftUI
import CoreLocation

private struct DestinationSearchCategory: Identifiable {
    let title: String
    let symbol: String
    let query: String

    var id: String { query }
}

struct MapScreen: View {
    @StateObject private var location = LocationService()
    @State private var followsUser = true
    @State private var recenterToken = 0
    @State private var reports: [RoadReport] = []
    @State private var wazeRefreshTask: Task<Void, Never>?
    @State private var selectedReport: RoadReport?
    @State private var activeFuelSheet: FuelSheet?
    @State private var fuelStations: [FuelStation] = []
    @State private var didAttemptMapFuelLoad = false
    @State private var searchQuery = ""
    @State private var searchExpanded = false
    @FocusState private var isSearchFieldFocused: Bool
    @State private var searchResults: [PlaceSearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?
    @State private var selectedDestination: PlaceSearchResult?
    @State private var routeDestination: RouteDestination?
    @State private var selectedRoute: RouteOption?
    @AppStorage("NaviApex.recentDestinationSearches") private var recentSearchesData = "[]"
    @AppStorage("NaviApex.preferredFuelKind") private var preferredFuelRawValue = FuelKind.diesel.rawValue
    @AppStorage("NaviApex.mapFuelStationLimit") private var mapFuelStationLimit = 5
    @AppStorage("NaviApex.searchRadiusKilometers") private var searchRadiusKilometers = 10
    @AppStorage("NaviApex.searchOnlyOpenPlaces") private var searchOnlyOpenPlaces = false

    private let searchCategories = [
        DestinationSearchCategory(title: "Sklepy", symbol: "basket", query: "supermarket"),
        DestinationSearchCategory(title: "Stacje paliw", symbol: "fuelpump.fill", query: "Tankstelle"),
        DestinationSearchCategory(title: "Restauracje", symbol: "fork.knife", query: "Restaurant"),
        DestinationSearchCategory(title: "Parkingi", symbol: "parkingsign.circle", query: "Parkplatz"),
        DestinationSearchCategory(title: "Apteki", symbol: "cross.case", query: "Apotheke"),
        DestinationSearchCategory(title: "Hotele", symbol: "bed.double", query: "Hotel")
    ]

    private var recentSearches: [PlaceSearchResult] {
        guard let data = recentSearchesData.data(using: .utf8),
              let searches = try? JSONDecoder().decode([PlaceSearchResult].self, from: data) else {
            return []
        }
        return searches
    }

    private func saveRecentSearch(_ destination: PlaceSearchResult) {
        var searches = recentSearches.filter { $0.id != destination.id }
        searches.insert(destination, at: 0)
        searches = Array(searches.prefix(5))
        guard let data = try? JSONEncoder().encode(searches),
              let value = String(data: data, encoding: .utf8) else { return }
        recentSearchesData = value
    }

    private func clearRecentSearches() {
        recentSearchesData = "[]"
    }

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
                route: selectedRoute,
                onSelectReport: { selectedReport = $0 },
                onLongPressMap: { coordinate in
                    RouteDiagnostics.log("MAPA: długie przytrzymanie mapy — otwieram podgląd")
                    followsUser = false
                    selectedReport = nil
                    selectedRoute = nil
                    routeDestination = RouteDestination(coordinate: coordinate, title: "Punkt na mapie")
                }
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
                destinationSearch
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 22)

            if let destinationForRoute = self.routeDestination {
                RoutePreviewSheet(
                    destination: destinationForRoute,
                    origin: location.location,
                    onSelectRoute: { route in
                        RouteDiagnostics.log("MAPA: zatwierdzono trasę na mapie; punkty: \(route?.coordinates.count ?? 0)")
                        selectedRoute = route
                    },
                    onClose: { routeDestination = nil }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: routeDestination?.id)
        .background(Color.black)
        .onAppear { RouteDiagnostics.log("MAPA: widok uruchomiony"); location.start() }
        .onChange(of: selectedRoute?.id) { _ in
            RouteDiagnostics.log("MAPA: wybrana trasa przekazana do mapy; punkty: \(selectedRoute?.coordinates.count ?? 0)")
            refreshWazeReportsForSelectedRoute()
        }
        .onChange(of: location.location?.coordinate.latitude) { _ in
            if let currentLocation = location.location { loadMapFuelPrices(for: currentLocation) }
        }
        .onDisappear {
            searchTask?.cancel()
            wazeRefreshTask?.cancel()
            RouteDiagnostics.log("MAPA: widok zamknięty")
            location.stop()
        }
        .onChange(of: isSearchFieldFocused) { focused in
            if focused { searchExpanded = true }
        }
        .onChange(of: searchQuery) { newValue in
            if selectedDestination?.title == newValue { return }
            scheduleDestinationSearch(for: newValue)
        }
        .onChange(of: searchRadiusKilometers) { _ in
            if !searchQuery.isEmpty { scheduleDestinationSearch(for: searchQuery) }
        }
        .onChange(of: searchOnlyOpenPlaces) { _ in
            if !searchQuery.isEmpty { scheduleDestinationSearch(for: searchQuery) }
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

    private func refreshWazeReportsForSelectedRoute() {
        wazeRefreshTask?.cancel()
        guard let route = selectedRoute else {
            RouteDiagnostics.log("WAZE: brak wybranej trasy — pobieranie zatrzymane")
            return
        }
        guard let currentLocation = location.location else {
            RouteDiagnostics.log("WAZE: brak lokalizacji GPS — pominięto pobieranie")
            return
        }
        let line = route.coordinates.map { LatLng($0.latitude, $0.longitude) }
        guard line.count > 1 else {
            RouteDiagnostics.log("WAZE: trasa ma za mało punktów")
            return
        }
        let initialHere = LatLng(currentLocation.coordinate.latitude, currentLocation.coordinate.longitude)
        RouteDiagnostics.log("WAZE: uruchomiono pobieranie; punktów trasy: \(line.count)")
        wazeRefreshTask = Task {
            while !Task.isCancelled {
                let current = location.location?.coordinate
                let here = current.map { LatLng($0.latitude, $0.longitude) } ?? initialHere
                let alerts = await WazeLive.shared.alongRoute(line, here: here)
                guard !Task.isCancelled else { break }

                if let alerts {
                    let wazeReports = alerts.map(WazeRoadReportAdapter.makeReport)
                    await MainActor.run {
                        let local = reports.filter { $0.source != .imported }
                        reports = local + wazeReports
                    }
                    RouteDiagnostics.log("WAZE: odpowiedź odebrana; zgłoszeń: \(wazeReports.count)")
                } else {
                    let code = WazeLive.lastStatus?.code ?? -999
                    RouteDiagnostics.log("WAZE: brak odpowiedzi; kod statusu: \(code)")
                }

                do {
                    try await Task.sleep(nanoseconds: 120_000_000_000)
                } catch {
                    break
                }
            }
        }
    }

    private static func mergeTrafficReports(_ waze: [RoadReport], _ tomTom: [RoadReport]) -> [RoadReport] {
        var merged = waze
        for candidate in tomTom {
            let duplicate = merged.contains { existing in
                guard existing.type == candidate.type || (existing.type == .hazard && candidate.type == .hazard) else { return false }
                let a = CLLocation(latitude: existing.latitude, longitude: existing.longitude)
                let b = CLLocation(latitude: candidate.latitude, longitude: candidate.longitude)
                return a.distance(from: b) < 180
            }
            if !duplicate { merged.append(candidate) }
        }
        return merged
    }

    private func reportCardSubtitle(_ report: RoadReport) -> String {
        let time = report.updatedAt.formatted(date: .omitted, time: .shortened)
        let source = report.source == .imported
            ? "Waze • \\(report.confirmationCount) potwierdzeń"
            : report.source.displayName
        return [report.mapDisplayDetails, source, time]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " • ")
    }

    private func reportDetails(_ report: RoadReport) -> some View {
        HStack(spacing: 12) {
            Image(systemName: report.mapSymbolName)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Color(uiColor: report.type.markerColor), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(report.mapDisplayTitle)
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
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ApexGlassPalette.accentSoft)
                    .frame(width: 38, height: 38)
                    .background {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(ApexGlassPalette.accent.opacity(0.13))
                            .overlay {
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(.white.opacity(0.12), lineWidth: 1)
                            }
                    }

                VStack(alignment: .leading, spacing: 3) {
                    TextField("Dokąd jedziemy?", text: $searchQuery)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .focused($isSearchFieldFocused)
                        .onTapGesture { searchExpanded = true }

                    Text("WYSZUKIWANIE MIEJSC")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .tracking(1.15)
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                }

                Spacer(minLength: 2)

                if isSearching {
                    ProgressView()
                        .tint(ApexGlassPalette.accentSoft)
                        .frame(width: 34, height: 34)
                        .background(.white.opacity(0.07), in: Circle())
                        .accessibilityLabel("Wyszukiwanie")
                } else if !searchQuery.isEmpty {
                    Button {
                        searchTask?.cancel()
                        searchQuery = ""
                        searchResults = []
                        searchError = nil
                        isSearching = false
                        selectedDestination = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.78))
                            .frame(width: 32, height: 32)
                            .background(.white.opacity(0.09), in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Wyczyść wyszukiwanie")
                }

                if searchExpanded {
                    Button {
                        searchExpanded = false
                        isSearchFieldFocused = false
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(width: 32, height: 32)
                            .background(.white.opacity(0.09), in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Zwiń wyszukiwarkę")
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)

            if searchExpanded {
                Rectangle()
                    .fill(.white.opacity(0.12))
                    .frame(height: 1)

                ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(searchCategories) { category in
                        let isSelected = searchQuery == category.query
                        Button {
                            selectedDestination = nil
                            if searchQuery == category.query {
                                scheduleDestinationSearch(for: category.query)
                            } else {
                                searchQuery = category.query
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: category.symbol)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(category.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .fixedSize()
                            }
                            .foregroundStyle(isSelected ? Color.black : Color.white.opacity(0.9))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background {
                                Capsule()
                                    .fill(isSelected ? ApexGlassPalette.accentSoft : Color.white.opacity(0.075))
                                    .overlay {
                                        Capsule()
                                            .stroke(isSelected ? .white.opacity(0.35) : .white.opacity(0.15), lineWidth: 1)
                                    }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Szukaj: \(category.title)")
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
            }

            if !searchResults.isEmpty {
                Rectangle()
                    .fill(.white.opacity(0.13))
                    .frame(height: 1)

                HStack {
                    Text("WYNIKI WYSZUKIWANIA")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(ApexGlassPalette.textSecondary)

                    Spacer()

                    Text("\(searchResults.count)/5")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(ApexGlassPalette.accentSoft)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ApexGlassPalette.accent.opacity(0.14), in: Capsule())

                    Menu {
                        Section("Maksymalna odległość") {
                            ForEach([1, 3, 5, 10, 20, 50], id: \.self) { radius in
                                Button {
                                    searchRadiusKilometers = radius
                                } label: {
                                    if searchRadiusKilometers == radius {
                                        Label("\(radius) km", systemImage: "checkmark")
                                    } else {
                                        Text("\(radius) km")
                                    }
                                }
                            }
                        }
                        Toggle("Tylko otwarte", isOn: $searchOnlyOpenPlaces)
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(ApexGlassPalette.accentSoft)
                            .frame(width: 28, height: 28)
                            .background(.white.opacity(0.08), in: Circle())
                    }
                    .accessibilityLabel("Filtry wyszukiwania")
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 5)

                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(searchResults) { result in
                            Button {
                                selectDestination(result)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: result.categorySymbol)
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(ApexGlassPalette.accentSoft)
                                        .frame(width: 40, height: 40)
                                        .background {
                                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                .fill(ApexGlassPalette.accent.opacity(0.13))
                                                .overlay {
                                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                        .stroke(.white.opacity(0.13), lineWidth: 1)
                                                }
                                        }

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(result.title)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)

                                        Text(result.category.uppercased())
                                            .font(.system(size: 8, weight: .bold, design: .rounded))
                                            .tracking(0.8)
                                            .foregroundStyle(ApexGlassPalette.accentSoft)
                                            .lineLimit(1)

                                        Text(result.subtitle.isEmpty ? "Adres niedostępny" : result.subtitle)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(ApexGlassPalette.textSecondary)
                                            .lineLimit(2)

                                        HStack(spacing: 7) {
                                            if let currentLocation = location.location {
                                                let distance = CLLocation(latitude: result.latitude, longitude: result.longitude)
                                                    .distance(from: currentLocation) / 1000
                                                Text(String(format: "%.1f km", distance))
                                                    .foregroundStyle(ApexGlassPalette.textSecondary)
                                            }
                                            if let isOpen = result.isOpenNow {
                                                Text(isOpen ? "OTWARTE" : "ZAMKNIĘTE")
                                                    .foregroundStyle(isOpen ? Color.green : Color.orange)
                                            }
                                        }
                                        .font(.system(size: 9, weight: .bold, design: .rounded))

                                        if let todayHours = result.todayOpeningHours {
                                            Text(todayHours)
                                                .font(.system(size: 9, weight: .medium))
                                                .foregroundStyle(ApexGlassPalette.textSecondary)
                                                .lineLimit(1)
                                        }
                                    }

                                    Spacer(minLength: 4)

                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.55))
                                        .frame(width: 28, height: 28)
                                        .background(.white.opacity(0.07), in: Circle())
                                }
                                .padding(.horizontal, 15)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if result.id != searchResults.last?.id {
                                Rectangle()
                                    .fill(.white.opacity(0.075))
                                    .frame(height: 1)
                                    .padding(.leading, 67)
                            }
                        }
                    }
                    .padding(.bottom, 5)
                }
                .frame(maxHeight: 250)
            } else if (searchQuery.isEmpty || selectedDestination?.title == searchQuery) && !recentSearches.isEmpty {
                Rectangle()
                    .fill(.white.opacity(0.13))
                    .frame(height: 1)

                HStack {
                    Text("OSTATNIE WYSZUKIWANIA")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(ApexGlassPalette.textSecondary)

                    Spacer()

                    Button("WYCZYŚĆ") {
                        clearRecentSearches()
                    }
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(0.7)
                    .foregroundStyle(ApexGlassPalette.accentSoft)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 5)

                VStack(spacing: 0) {
                    ForEach(recentSearches) { result in
                        Button {
                            selectDestination(result)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(ApexGlassPalette.accentSoft)
                                    .frame(width: 40, height: 40)
                                    .background {
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .fill(ApexGlassPalette.accent.opacity(0.13))
                                            .overlay {
                                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                    .stroke(.white.opacity(0.13), lineWidth: 1)
                                            }
                                    }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(result.title)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)

                                    Text(result.subtitle.isEmpty ? result.category : result.subtitle)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(ApexGlassPalette.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 4)

                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.48))
                            }
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if result.id != recentSearches.last?.id {
                            Rectangle()
                                .fill(.white.opacity(0.075))
                                .frame(height: 1)
                                .padding(.leading, 67)
                        }
                    }
                }
                .padding(.bottom, 5)
            } else if isSearching {
                HStack(spacing: 9) {
                    ProgressView()
                        .tint(ApexGlassPalette.accentSoft)
                    Text("Szukam pasujących miejsc…")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 17)
                .padding(.bottom, 13)
            } else if let searchError {
                HStack(spacing: 9) {
                    Image(systemName: "mappin.slash")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ApexGlassPalette.accentSoft)
                    Text(searchError)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 17)
                .padding(.bottom, 13)
            } else if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).count < 3,
                      !searchQuery.isEmpty,
                      selectedDestination?.title != searchQuery {
                Text("Wpisz co najmniej 3 znaki")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 17)
                    .padding(.bottom, 13)
            }
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.17), .white.opacity(0.045), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.38), .white.opacity(0.15), .white.opacity(0.07)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: .black.opacity(0.32), radius: 26, x: 0, y: 11)
        }
        .animation(.easeInOut(duration: 0.18), value: searchResults.count)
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

                guard let currentLocation = location.location else {
                    isSearching = false
                    searchError = "Włącz dostęp do lokalizacji, aby znaleźć 5 najbliższych miejsc."
                    return
                }
                let center = currentLocation.coordinate
                let results = try await GoogleMapsPlaceSearchService.search(query: query, center: center)
                guard !Task.isCancelled,
                      searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }

                let nearby = results
                    .map { result -> (PlaceSearchResult, CLLocationDistance) in
                        let place = CLLocation(latitude: result.latitude, longitude: result.longitude)
                        return (result, place.distance(from: currentLocation))
                    }
                    .filter { $0.1 <= Double(searchRadiusKilometers) * 1000 }
                    .sorted { $0.1 < $1.1 }
                    .prefix(searchOnlyOpenPlaces ? 15 : 5)
                    .map(\.0)

                let detailed = await withTaskGroup(of: (Int, PlaceSearchResult).self) { group in
                    for (index, result) in nearby.enumerated() {
                        group.addTask {
                            let enriched = await GoogleMapsPlaceSearchService.openingHours(for: result, center: center)
                            return (index, enriched)
                        }
                    }
                    var indexed: [(Int, PlaceSearchResult)] = []
                    for await item in group { indexed.append(item) }
                    return indexed.sorted { $0.0 < $1.0 }.map(\.1)
                }
                let visible = searchOnlyOpenPlaces
                    ? Array(detailed.filter { $0.isOpenNow == true }.prefix(5))
                    : Array(detailed.prefix(5))
                searchResults = visible
                isSearching = false
                if visible.isEmpty {
                    searchError = searchOnlyOpenPlaces
                        ? "Nie znaleziono otwartych miejsc w promieniu \(searchRadiusKilometers) km."
                        : "Brak miejsc w promieniu \(searchRadiusKilometers) km."
                } else {
                    searchError = nil
                }
            } catch is CancellationError {
                // A newer query replaced this one.
            } catch {
                guard !Task.isCancelled,
                      searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
                isSearching = false
                searchError = "Google Maps chwilowo nie odpowiada. Spróbuj ponownie."
            }
        }
    }

    private func selectDestination(_ destination: PlaceSearchResult) {
        searchTask?.cancel()
        saveRecentSearch(destination)
        selectedDestination = destination
        searchQuery = destination.title
        searchResults = []
        searchError = nil
        isSearching = false
        followsUser = false
        searchExpanded = false
        isSearchFieldFocused = false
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
