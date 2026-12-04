import SwiftUI

/** Route preview: the from/to card on top, routes on the map, the trip sheet below. */
struct DirectionsOverlay: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var mind = MindSettings.shared
    /** How tall the from/to card is, so the sheet at full height stops below it. */
    @State private var cardHeight: CGFloat = 110

    /// Compact planner with the three travel modes integrated into the route panel.
    private var sheetPeek: CGFloat {
        guard let d = model.directions else { return 150 }
        if d.transit { return 158 }
        // Keep the map visible while fitting the mode tabs, route choices and Go button.
        guard d.route != nil else { return 170 }
        return 126 + CGFloat(min(max(d.current.count, 1), 2)) * 56 + (d.mode == .drive ? 34 : 0)
    }

    /// The zone this pin or this line still has to enter. Hidden once you're already inside.
    private var zone: RouteMind.Zone? {
        guard mind.umwelt, let d = model.directions else { return nil }
        let me = d.reversed ? d.destination.location : model.userLatLng
        let dest = d.reversed ? model.userLatLng : d.destination.location
        return RouteMind.umweltToShow(me: me, destination: dest, line: d.route?.polyline ?? [], along: 0, driving: false)
    }

    var body: some View {
        GeometryReader { geo in
            let full = geo.size.height + geo.safeAreaInsets.bottom
            ZStack(alignment: .top) {
                VStack {
                    Spacer()
                    BottomSheet(detent: $model.detent, containerHeight: full, peekHeight: sheetPeek,
                                topClearance: cardHeight + 16) {
                        TripHeader(model: model)
                    } content: {
                        TripBody(model: model)
                    }
                }
                .ignoresSafeArea(edges: .bottom)
                if let d = model.directions {
                    EndpointsCard(model: model, state: d)
                        .padding(.top, 6)
                        .background(GeometryReader { g in
                            Color.clear
                                .onAppear { cardHeight = g.size.height; model.endpointsCardHeight = g.size.height }
                                .onChange(of: g.size.height) { cardHeight = $0; model.endpointsCardHeight = $0 }
                        })
                }
                if let zone {
                    // Upper left, under the from/to card: the sheet must not cover it.
                    VStack {
                        HStack {
                            UmweltChip(name: zone.name, blocked: !settings.mayEnterUmwelt && model.directions?.mode == .drive)
                            Spacer(minLength: 0)
                        }
                        .padding(.leading, 16)
                        .padding(.trailing, 72)
                        .padding(.top, cardHeight + 12)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                }
            }
            // Never wider than the screen, whatever a row inside asks for: a long trip's row once
            // pushed the whole screen, from/to box included, off the right edge.
            .frame(width: geo.size.width)
        }
    }
}

struct EndpointsCard: View {
    @ObservedObject var model: AppModel
    let state: DirectionsState
    @Environment(\.colorScheme) private var scheme
    @State private var pickerKind: RouteEndpointKind?

    var body: some View {
        HStack(spacing: 10) {
            Button { withAnimation { model.closeDirections() } } label: {
                Image(systemName: "arrow.left").font(.system(size: 14, weight: .bold))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Wróć")
            VStack(spacing: 0) {
                Button {
                    model.clearReportCards()
                    pickerKind = state.reversed ? .destination : .origin
                } label: {
                    endpoint(icon: "circle", color: Vela.tealLight,
                             text: state.reversed ? state.destination.name : (state.origin?.name ?? L.t("Twoja lokalizacja", "Ihr Standort", "Your location")))
                }.buttonStyle(.plain)
                ForEach(Array(state.stops.enumerated()), id: \.offset) { i, stop in
                    Divider().padding(.leading, 30)
                    HStack(spacing: 12) {
                        Text("\(i + 1)").font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                            .frame(width: 18, height: 18).background(Circle().fill(Color.secondary))
                        Text(stop.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        Spacer()
                        Button { model.removeStop(i) } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)) }
                            .buttonStyle(.plain).foregroundColor(.secondary)
                            .accessibilityLabel("Usuń postój")
                    }
                    .frame(height: 22)
                }
                Divider().padding(.leading, 30)
                Button {
                    model.clearReportCards()
                    pickerKind = state.reversed ? .origin : .destination
                } label: {
                    endpoint(icon: "mappin.circle.fill", color: Vela.closed,
                             text: state.reversed ? (state.origin?.name ?? L.t("Twoja lokalizacja", "Ihr Standort", "Your location")) : state.destination.name)
                }.buttonStyle(.plain)
                if !state.transit && state.stops.count < 8 {
                    Divider().padding(.leading, 30)
                    Button { model.addingStop = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus").font(.system(size: 14, weight: .bold)).frame(width: 18)
                            Text(L.t("Dodaj postój", "Zwischenhalt", "Add stop")).font(.system(size: 12, weight: .semibold))
                            Spacer()
                        }
                        .foregroundColor(Vela.accentText(scheme))
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Button { model.reverseDirections() } label: {
                Image(systemName: "arrow.up.arrow.down").font(.system(size: 12, weight: .bold))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Vela.chip(scheme)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Zamień start i cel")
        }
        .foregroundColor(.primary)
        .padding(.leading, 2)
        .padding(.trailing, 6)
        .padding(.vertical, 7)
        .glass(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 12)
        .sheet(item: $pickerKind) { kind in
            RoutePlacePickerSheet(model: model, kind: kind) { place in
                if kind == .origin { model.setDirectionsOrigin(place) }
                else if let place { model.setDirectionsDestination(place) }
                pickerKind = nil
            }
        }
    }

    private func endpoint(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundColor(color).frame(width: 16)
            Text(text).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
            Spacer()
        }
        .frame(minHeight: 32)
        .contentShape(Rectangle())
    }
}

enum RouteEndpointKind: String, Identifiable, Equatable {
    case origin, destination
    var id: String { rawValue }
}

private struct RoutePlacePickerSheet: View {
    @ObservedObject var model: AppModel
    let kind: RouteEndpointKind
    let onPick: (Place?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [Place] = []
    @State private var searching = false

    private var savedPlaces: [Place] {
        let all = [model.settings.home, model.settings.work].compactMap { $0 } + model.settings.saved + model.settings.recentPlaces
        var seen = Set<String>()
        return all.filter { seen.insert($0.id).inserted }
    }

    var body: some View {
        NavigationView {
            Form {
                if kind == .origin {
                    Section {
                        Button {
                            onPick(nil)
                            dismiss()
                        } label: {
                            Label("Użyj bieżącej lokalizacji GPS", systemImage: "location.fill")
                        }
                    }
                }
                Section("Wyszukaj adres lub miasto") {
                    HStack {
                        TextField("Miasto, adres lub miejsce", text: $query)
                            .submitLabel(.search)
                            .onSubmit { search() }
                        Button("Szukaj") { search() }.disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || searching)
                    }
                }
                if searching {
                    Section { HStack { ProgressView(); Text("Szukam miejsca…") } }
                }
                if !results.isEmpty {
                    Section("Wyniki") {
                        ForEach(results) { place in
                            Button { onPick(place); dismiss() } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(place.name).foregroundColor(.primary)
                                    if let address = place.address { Text(address).font(.caption).foregroundColor(.secondary) }
                                }
                            }
                        }
                    }
                }
                if !savedPlaces.isEmpty {
                    Section("Zapisane i ostatnie miejsca") {
                        ForEach(savedPlaces) { place in
                            Button { onPick(place); dismiss() } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(place.name).foregroundColor(.primary)
                                    if let address = place.address ?? place.category { Text(address).font(.caption).foregroundColor(.secondary) }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(kind == .origin ? "Punkt początkowy" : "Zmień cel trasy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Anuluj") { dismiss() } } }
        }
        .kiteType()
    }

    private func search() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        searching = true
        Task {
            let center = model.userLatLng ?? model.viewport.center
            let found = await PlaceSearch.search(q, center: center, spanMeters: 100_000, useGoogle: !model.settings.noGoogle)
            results = found.places
            searching = false
        }
    }
}

/** The part of the trip sheet always in view: compact routes, a small Go, then how you travel. */
struct TripHeader: View {
    @ObservedObject var model: AppModel

    var body: some View {
        if let d = model.directions {
            VStack(alignment: .leading, spacing: 7) {
                ModeTabs(model: model, state: d)
                    .padding(.horizontal, 16)
                if !d.transit, let route = d.route {
                    if route.mode == .drive {
                        RouteWazeSummary(route: route, model: model)
                            .padding(.horizontal, 13)
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        Text("PORÓWNAJ TRASY")
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(1)
                            .foregroundColor(Color(hex: 0xAAB8C7))
                        RouteChips(model: model, state: d, picked: route)
                    }
                    .padding(.horizontal, 13)

                    if !d.reversed {
                        Button { model.startNavigation() } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "location.north.fill")
                                Text("Rozpocznij nawigację").font(.system(size: 15, weight: .bold))
                                Spacer()
                                Image(systemName: "arrow.right")
                            }
                            .foregroundColor(Color(hex: 0x071A1B))
                            .padding(.horizontal, 15)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x75D9C7)))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 13)
                    }
                }
            }
            .padding(.bottom, 7)
        }
    }
}

/** Up to three ways, like the big maps planner, but one short row each. */
struct CompactRoutes: View {
    @ObservedObject var model: AppModel
    let state: DirectionsState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let routes = Array(state.current.prefix(3))
        VStack(spacing: 4) {
            ForEach(Array(routes.enumerated()), id: \.element.id) { i, r in
                let on = r.id == state.route?.id
                Button { model.selectRoute(i) } label: { row(r, on: on) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func row(_ r: Route, on: Bool) -> some View {
        let ink: Color = on ? Vela.onAccent(scheme) : .primary
        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(via(r))
                    .font(.system(size: 13, weight: .bold))
                    .lineLimit(1)
                Text(traffic(r))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(on ? Vela.onAccent(scheme).opacity(0.88) : trafficInk(r))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 0) {
                Text(Fmt.shortDuration(r.durationSeconds))
                    .font(.system(size: 15, weight: .heavy))
                Text(Fmt.arrival(r.durationSeconds))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(on ? Vela.onAccent(scheme).opacity(0.88) : Vela.muted(scheme))
            }
        }
        .foregroundColor(ink)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .center)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Vela.accent(scheme) : Vela.chip(scheme)))
    }

    private func via(_ r: Route) -> String {
        if let s = r.summary, !s.isEmpty { return "przez \(s)" }
        return Fmt.distance(r.distanceMeters)
    }

    private func traffic(_ r: Route) -> String {
        let dist = Fmt.distance(r.distanceMeters)
        guard r.mode == .drive, r.trafficSeconds != nil else { return dist }
        switch r.delayLevel {
        case 2: return "Korek · \(dist)"
        case 1: return "Wolniej · \(dist)"
        default: return "Ruch lekki · \(dist)"
        }
    }

    private func trafficInk(_ r: Route) -> Color {
        guard r.mode == .drive, r.trafficSeconds != nil else { return Vela.muted(scheme) }
        switch r.delayLevel {
        case 2: return Color(hex: 0xDC2626)
        case 1: return Color(hex: 0xE37400)
        default: return Color(hex: 0x16A34A)
        }
    }
}

struct DrivePlanBar: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var scheme
    @State private var kind = 0
    @State private var when = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("Kiedy", selection: $kind) {
                Text("Teraz").tag(0)
                Text("Wyjadę o").tag(1)
                Text("Muszę być o").tag(2)
            }
            .pickerStyle(.segmented)
            if kind != 0 {
                DatePicker("Godzina", selection: $when, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                    .font(.subheadline)
                Text("Prognoza typowego ruchu na tę godzinę, nie korek na żywo.")
                    .font(.caption).foregroundColor(Vela.muted(scheme))
            }
        }
        .onAppear {
            kind = model.directions?.planKind ?? 0
            when = model.directions?.planWhen ?? Date()
        }
        .onChange(of: kind) { k in model.setDrivePlan(kind: k, at: when) }
        .onChange(of: when) { w in if kind != 0 { model.setDrivePlan(kind: kind, at: w) } }
    }
}

struct ModeTabs: View {
    @ObservedObject var model: AppModel
    let state: DirectionsState
    @Environment(\.colorScheme) private var scheme

    private func icon(_ mode: TravelMode) -> String {
        switch mode {
        case .drive: return "car.fill"
        case .bike: return "bicycle"
        case .walk: return "figure.walk"
        }
    }

    private func title(_ mode: TravelMode) -> String {
        switch mode {
        case .drive: return "Auto"
        case .bike: return "Rower"
        case .walk: return "Pieszo"
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(TravelMode.allCases) { mode in
                let selected = !state.transit && mode == state.mode
                let loading = state.loading.contains(mode)
                let time = state.routes[mode]?.first.map { Fmt.shortDuration($0.durationSeconds) }
                Button { model.setMode(mode) } label: {
                    VStack(spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: icon(mode))
                                .font(.system(size: 13, weight: .semibold))
                            Text(title(mode))
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        if loading {
                            ProgressView().scaleEffect(0.55).frame(height: 11)
                        } else {
                            Text(time ?? "—")
                                .font(.system(size: 10, weight: .medium).monospacedDigit())
                                .foregroundColor(selected ? Color(hex: 0xA9E9DE) : Color(hex: 0x8190A0))
                        }
                        Capsule()
                            .fill(selected ? Color(hex: 0x75D9C7) : Color.clear)
                            .frame(height: 2)
                    }
                    .foregroundColor(selected ? Color(hex: 0x75D9C7) : Color(hex: 0xC5D0DC))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(mode))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

/** The other ways, in the part of the sheet that is always on screen. Green is quicker, light red is slower. */
struct RouteChips: View {
    @ObservedObject var model: AppModel
    let state: DirectionsState
    let picked: Route

    private var visibleRoutes: [(index: Int, route: Route)] {
        let candidates = state.current.enumerated().sorted { a, b in
            if a.element.id == picked.id { return true }
            if b.element.id == picked.id { return false }
            return a.offset < b.offset
        }
        var result: [(index: Int, route: Route)] = []
        for candidate in candidates {
            let duplicate = result.contains { existing in
                TripBody.overlap(candidate.element, existing.route) >= 0.84
            }
            if !duplicate {
                result.append((index: candidate.offset, route: candidate.element))
            }
            if result.count == 2 { break }
        }
        return result
    }

    var body: some View {
        VStack(spacing: 6) {
            ForEach(visibleRoutes, id: \.route.id) { item in
                let route = item.route
                let selected = route.id == picked.id
                let delta = route.durationSeconds - picked.durationSeconds
                Button { model.selectRoute(item.index) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "arrow.triangle.branch")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(selected ? Color(hex: 0x80DCCB) : Color(hex: 0xAAB8C7))
                            .frame(width: 23)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selected ? "Wybrana trasa" : (route.summary.map { "Przez \($0)" } ?? "Alternatywna trasa"))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color(hex: 0xF0F4F8))
                                .lineLimit(1)
                            if !selected {
                                Text(delta == 0 ? "Podobny czas" : delta > 0 ? "+\(Fmt.shortDuration(delta))" : "\(Fmt.shortDuration(-delta)) szybciej")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(Color(hex: 0xAAB8C7))
                            }
                        }
                        Spacer(minLength: 4)
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(Fmt.shortDuration(route.durationSeconds))
                                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundColor(.white)
                            Text(Fmt.distance(route.distanceMeters))
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .foregroundColor(Color(hex: 0xAAB8C7))
                        }
                        if selected {
                            Text("AKTUALNA")
                                .font(.system(size: 9, weight: .heavy))
                                .tracking(0.6)
                                .foregroundColor(Color(hex: 0x80DCCB))
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Color(hex: 0x203C42) : Color(hex: 0x111B27)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(selected ? Color(hex: 0x5BBEAE).opacity(0.65) : Color.white.opacity(0.045), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct TripBody: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var scheme
    @State private var pathNote: String?
    @State private var sky: [String] = []
    @State private var showRouteWeatherDetails = false
    @State private var lightsOnRoute: Int?
    @State private var findingParking = false

    var body: some View {
        if let d = model.directions {
            ScrollViewReader { proxy in
                ScrollView {
                    SheetTopMarker()
                        .id("trip-content-top")
                    VStack(alignment: .leading, spacing: d.mode == .bike ? 9 : 12) {
                    if d.transit {
                        TransitBody(model: model, state: d)
                    } else if let r = d.route {
                        summary(r, d)
                        if let url = d.destination.shareURL { shareButton(url) }
                        Text("NAWIGACJA").font(.system(size: 10, weight: .heavy)).tracking(1).foregroundColor(Color(hex: 0x80DCCB))
                        StepsList(route: r)
                    } else if d.loading.contains(d.mode) {
                        HStack { ProgressView().tint(Color(hex: 0x75D9C7)); Text("Szukam tras…").foregroundColor(Color(hex: 0xC5D0DC)) }
                            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(d.errors[d.mode] ?? "Nie znaleziono trasy.").foregroundColor(Color(hex: 0xC5D0DC)).padding(18)
                    }
                }
                    .padding(.horizontal, 16)
                    .padding(.top, 0)
                    .padding(.bottom, 18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(Color(hex: 0x111B27).ignoresSafeArea(edges: .bottom))
                .foregroundColor(Color(hex: 0xF3F6FA))
                .scrollIndicators(.hidden)
                .onAppear {
                    if model.detent == .full {
                        DispatchQueue.main.async { proxy.scrollTo("trip-content-top", anchor: .top) }
                    }
                }
                .onChange(of: model.detent) { value in
                    guard value == .full else { return }
                    DispatchQueue.main.async { proxy.scrollTo("trip-content-top", anchor: .top) }
                }
                .task(id: d.route?.id) {
                guard let r = model.directions?.route else { pathNote = nil; sky = []; lightsOnRoute = nil; return }
                pathNote = await TripExtras.pathNote(line: r.polyline, mode: r.mode)
                let arrive = model.directions?.forecast?.arrive ?? Date().addingTimeInterval(r.durationSeconds)
                sky = await RouteSky.lines(along: r.polyline, arrive: arrive)
                    lightsOnRoute = r.mode == .drive || r.mode == .bike ? await Overpass.signals(along: r.polyline)?.count : nil
                }
            }
        }
    }

    static func delayColor(_ r: Route, _ scheme: ColorScheme) -> Color {
        switch r.delayLevel {
        case 2: return scheme == .dark ? Vela.closedDark : Vela.closed
        case 1: return Color(hex: 0xE37400)
        default: return Vela.accentText(scheme)
        }
    }

    private func delayColor(_ r: Route) -> Color { Self.delayColor(r, scheme) }

    private func metric(_ symbol: String, _ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(caption, systemImage: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Vela.muted(scheme))
            Text(value).font(.system(size: 17, weight: .bold).monospacedDigit())
        }
    }

    private func fuelCard(_ route: Route) -> some View {
        let settings = AppSettings.shared
        let litres = TripExtras.litres(km: route.distanceMeters / 1_000, consumption: settings.carConsumption)
        let litresText = String(format: "%.1f", litres).replacingOccurrences(of: ".", with: ",")
        let price = model.fuelBest?.price
        let cost = price.map { Int((litres * $0).rounded()) }
        let fact = TripExtras.costLine(meters: route.distanceMeters, consumption: settings.carConsumption,
                                       litresLeft: settings.fuelLeft, price: price)
        return VStack(alignment: .leading, spacing: 9) {
            Label("KOSZT PRZEJAZDU", systemImage: "fuelpump.fill")
                .font(.system(size: 10, weight: .heavy))
                .tracking(0.8)
                .foregroundColor(Vela.muted(scheme))
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(litresText) l")
                    .font(.system(size: 23, weight: .heavy, design: .rounded).monospacedDigit())
                Text("szacowane zużycie")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Vela.muted(scheme))
                Spacer(minLength: 4)
                if let cost {
                    Text("~\(cost) €")
                        .font(.system(size: 21, weight: .heavy, design: .rounded).monospacedDigit())
                }
            }
            if let price {
                Text("Cena paliwa: \(String(format: "%.2f", price).replacingOccurrences(of: ".", with: ",")) €/l")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Vela.muted(scheme))
            } else {
                Text("Brak aktualnej ceny paliwa — koszt nie jest dostępny.")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Vela.muted(scheme))
            }
            if fact.short {
                Label(fact.text, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color(hex: 0xDC2626))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Vela.chip(scheme)))
    }

    private var routeWeatherBanner: some View {
        Group {
            if let line = sky.first {
                let parts = line.components(separatedBy: " · ")
                let condition = parts.count > 1 ? parts[1] : line
                let chance = parts.last?.contains("%") == true ? parts.last! : nil
                let lowered = condition.lowercased()
                let isStorm = lowered.contains("burz") || lowered.contains("gewitt") || lowered.contains("storm")
                let isWet = lowered.contains("deszcz") || lowered.contains("regen") || lowered.contains("rain")
                let isCold = lowered.contains("śnieg") || lowered.contains("schnee") || lowered.contains("snow")
                    || lowered.contains("mgł") || lowered.contains("nebel") || lowered.contains("fog")
                    || lowered.contains("lód") || lowered.contains("glätte") || lowered.contains("ice")
                let tint = isStorm || isWet ? Color(hex: 0xD99A42) : (isCold ? Color(hex: 0x70A9D8) : Color(hex: 0x75D9C7))
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        Image(systemName: isStorm ? "cloud.bolt.rain.fill" : (isWet ? "cloud.rain.fill" : (isCold ? "cloud.snow.fill" : "cloud.sun.fill")))
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(tint)
                            .frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(condition.capitalized)\(chance.map { " • " + $0 } ?? "")")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color(hex: 0xE8EEF5))
                                .lineLimit(1)
                            Text("Pogoda na trasie")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(Color(hex: 0xAAB8C7))
                        }
                        Spacer(minLength: 4)
                        Button {
                            withAnimation(.easeInOut(duration: 0.22)) { showRouteWeatherDetails.toggle() }
                        } label: {
                            Image(systemName: showRouteWeatherDetails ? "info.circle.fill" : "info.circle")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(Color(hex: 0xB8C7D5))
                                .frame(width: 34, height: 34)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Szczegóły pogody na trasie")
                    }
                    if showRouteWeatherDetails {
                        VStack(alignment: .leading, spacing: 7) {
                            ForEach(sky, id: \.self) { detail in
                                Label(detail, systemImage: "cloud.sun.fill")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(Color(hex: 0xD5DFE9))
                            }
                        }
                        .padding(.leading, 36)
                        .padding(.top, 9)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint.opacity(0.13)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(0.22), lineWidth: 1))
            }
        }
    }

    private func summary(_ r: Route, _ d: DirectionsState) -> some View {
        VStack(alignment: .leading, spacing: r.mode == .bike ? 8 : 10) {
            if r.mode == .bike || r.mode == .walk {
                routeWeatherBanner
            }
            if r.mode == .drive {
                fuelCard(r)
            }
            if let pathNote {
                Text(pathNote)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color(hex: 0xC5D0DC))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0x1A2634)))
            }
            if let n = lightsOnRoute {
                Label(n == 0 ? "Na tej trasie nie ma świateł w mapie." : "Na trasie \(n) sygnalizacji świetlnych.", systemImage: "trafficlight")
                    .font(.subheadline).foregroundColor(Color(hex: 0xC5D0DC))
            }
            if r.mode == .drive {
                let gates = RouteMind.borderChoices(along: r.polyline)
                if !gates.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PRZEJŚCIA GRANICZNE · TYPOWE OCZEKIWANIE").font(.system(size: 10, weight: .heavy)).foregroundColor(Color(hex: 0x80DCCB))
                        ForEach(gates, id: \.name) { gate in
                            HStack {
                                Text("\(gate.name) · \(gate.waitMin) min").font(.subheadline.weight(.semibold))
                                Spacer()
                                Button("Tędy") {
                                    var p = Place(id: "border:\(gate.name)", name: gate.name, location: gate.location, source: "border")
                                    p.category = L.t("Przejście graniczne", "Grenzübergang", "Border crossing")
                                    model.addStop(p)
                                }.font(.subheadline.weight(.bold)).tint(Color(hex: 0x80DCCB))
                            }
                        }
                    }
                    .padding(14).background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0x17212D)))
                }
            }
            if let usual = TripExtras.usual(id: d.destination.id) {
                Text(usual).font(.subheadline).foregroundColor(Color(hex: 0xB8C5D2))
            }
            if r.mode == .drive {
            HStack(spacing: 8) {
                Button {
                    guard !findingParking else { return }
                    findingParking = true
                    let whereTo = d.destination.location
                    Task { @MainActor in
                        let pins = await TripExtras.parking(near: whereTo)
                        findingParking = false
                        if pins.isEmpty {
                            model.notice = L.t("Nie znalazłem parkingu przy celu.", "Keinen Parkplatz am Ziel gefunden.", "No parking near the destination.")
                        } else { model.showStopsOnMap(pins) }
                    }
                } label: {
                    Label(findingParking ? "Szukam parkingu…" : "Parking przy celu", systemImage: "parkingsign.circle.fill")
                        .font(.system(size: 13, weight: .bold)).frame(maxWidth: .infinity).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x243241)))
                }.buttonStyle(.plain)
                if let url = TripExtras.sms(arrive: Date().addingTimeInterval(r.durationSeconds), place: d.destination.name) {
                    Link(destination: url) {
                        Label("Wyślij ETA", systemImage: "message.fill").font(.system(size: 13, weight: .bold))
                            .frame(maxWidth: .infinity).frame(height: 44).background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x243241)))
                    }
                }
            }
            ForEach(model.parkingHits.prefix(6)) { spot in
                Button { model.addStop(spot) } label: {
                    HStack {
                        Image(systemName: "parkingsign.circle.fill").foregroundColor(Color(hex: 0x80DCCB))
                        Text(spot.name).lineLimit(1)
                        Spacer()
                        if let meters = spot.distanceMeters { Text(Fmt.distance(meters)).foregroundColor(Color(hex: 0xAAB8C7)) }
                    }
                    .font(.subheadline.weight(.semibold)).padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x17212D)))
                }.buttonStyle(.plain)
            }
            }
        }
    }

    private func shareButton(_ url: URL) -> some View {
        ShareLink(item: url) {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up").font(.system(size: 17, weight: .bold))
                Text("Udostępnij miejsce").font(.system(size: 17, weight: .bold))
            }
            .padding(.horizontal, 20)
            .frame(height: 52)
            .foregroundColor(Vela.onTonal(scheme))
            .background(Capsule().fill(Vela.tonal(scheme)))
        }
        .buttonStyle(.plain)
    }

    /** How much of route [a] runs along route [b] (0 to 1), by looking at about 60 points of [a]. Remembered per pair. */
    private static var overlapCache: [String: Double] = [:]
    static func overlap(_ a: Route, _ b: Route) -> Double {
        let key = "\(a.id)-\(b.id)"
        if let hit = overlapCache[key] { return hit }
        let pa = a.polyline, pb = b.polyline
        guard !pa.isEmpty, !pb.isEmpty else { return 1 }
        let step = max(1, pa.count / 60)
        var near = 0, total = 0
        for i in stride(from: 0, to: pa.count, by: step) {
            total += 1
            let p = pa[i]
            // A cheap look first: a point far away in degrees can't be within 100 m.
            if pb.contains(where: { abs($0.lat - p.lat) < 0.002 && abs($0.lng - p.lng) < 0.003 && $0.distance(to: p) < 100 }) { near += 1 }
        }
        let share = total == 0 ? 1 : Double(near) / Double(total)
        overlapCache[key] = share
        return share
    }


}

struct StepsList: View {
    let route: Route
    /** While driving: start at the next step, so turns already made aren't listed. */
    var from = 0

    /** The steps worth saying, each with the length of the quiet name changes after it added on. */
    private var shown: [Maneuver] {
        var out: [Maneuver] = []
        for m in route.maneuvers.dropFirst(min(max(from, 0), route.maneuvers.count)) {
            if m.silent, !out.isEmpty { out[out.count - 1].distanceMeters += m.distanceMeters }
            else if !m.silent { out.append(m) }
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, m in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: maneuverSymbol(m.type))
                        .font(.system(size: 22, weight: .bold))
                        .frame(width: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.instruction).font(.system(size: 18, weight: .medium))
                        if let lane = m.laneHint { Text(lane).font(.subheadline).foregroundColor(.secondary) }
                        if m.distanceMeters > 0 {
                            Text(Fmt.distance(m.distanceMeters)).font(.subheadline).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 9)
                Divider().padding(.leading, 40)
            }
        }
    }
}

/** The Transit tab: each trip as a row of line chips with its times, the picked one's legs below. */
struct TransitBody: View {
    @ObservedObject var model: AppModel
    let state: DirectionsState
    @Environment(\.colorScheme) private var scheme

    @State private var kind = 0
    @State private var when = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("", selection: $kind) {
                Text("Wyjedź teraz").tag(0)
                Text("Wyjazd o").tag(1)
                Text("Przyjazd do").tag(2)
            }
            .pickerStyle(.segmented)
            if kind != 0 {
                DatePicker("Time", selection: $when, in: Date().addingTimeInterval(-3600)..., displayedComponents: [.date, .hourAndMinute])
                    .font(.subheadline)
            }
        }
        .onAppear {
            kind = state.transitTime == nil ? 0 : (state.arriveBy ? 2 : 1)
            when = state.transitTime ?? Date()
        }
        .onChange(of: kind) { k in model.setTransitTime(kind: k, at: when) }
        .onChange(of: when) { w in if kind != 0 { model.setTransitTime(kind: kind, at: w) } }
        trips
    }

    @ViewBuilder
    private var trips: some View {
        if let trips = state.trips, !trips.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(trips.enumerated()), id: \.element.id) { i, t in
                    Button { model.selectTrip(i) } label: { TripRow(trip: t, picked: t.id == state.pickedTrip?.id) }
                        .buttonStyle(.plain)
                    Divider()
                }
            }
            if let t = state.pickedTrip {
                Text("Kroki").font(.headline).padding(.top, 6)
                TransitSteps(trip: t)
            }
            Text("Rozkłady z Transitous").font(.caption).foregroundColor(.secondary).padding(.top, 4)
        } else if state.trips == nil {
            HStack { ProgressView(); Text("Szukam połączeń…").foregroundColor(.secondary) }
                .padding(.vertical, 20)
        } else {
            Text(state.tripsError ?? "No transit trips found.").foregroundColor(.secondary).padding(.vertical, 20)
        }
    }
}

private let clock: DateFormatter = {
    let f = DateFormatter()
    f.timeStyle = .short
    return f
}()

struct TripRow: View {
    let trip: TransitTrip
    let picked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                if let a = trip.depart, let b = trip.arrive {
                    Text("\(clock.string(from: a)) – \(clock.string(from: b))").font(.subheadline.weight(.semibold))
                }
                Spacer()
                Text(Fmt.duration(trip.durationSeconds)).font(.headline)
            }
            // Wraps onto more lines for trips with many changes, like Google Maps does.
            WrapLayout(spacing: 4, lineSpacing: 6) {
                ForEach(Array(trip.legs.enumerated()), id: \.offset) { i, leg in
                    HStack(spacing: 4) {
                        if i > 0 { Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary) }
                        if leg.isWalk {
                            HStack(spacing: 1) {
                                Image(systemName: "figure.walk").font(.system(size: 13))
                                if leg.durationSeconds >= 60 { Text("\(Int((leg.durationSeconds / 60).rounded()))").font(.caption2) }
                            }
                            .foregroundColor(.secondary)
                        } else {
                            LineChip(leg: leg)
                        }
                    }
                }
            }
            .lineLimit(1)
            HStack(spacing: 6) {
                if let first = trip.rides.first, let dep = first.depart {
                    Text("\(clock.string(from: dep)) from \(first.fromName)").lineLimit(1)
                }
                if let late = trip.rides.first?.delayMinutes {
                    Text(late > 0 ? "\(late) min late" : late < 0 ? "\(-late) min early" : "On time")
                        .foregroundColor(late > 1 ? Vela.closed : Vela.open)
                }
            }
            .font(.caption).foregroundColor(.secondary)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(picked ? Color.secondary.opacity(0.14) : Color.clear))
        .contentShape(Rectangle())
    }
}

/** Lays its views out left to right, starting a new line when the next one doesn't fit. */
struct WrapLayout: Layout {
    var spacing: CGFloat = 4
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        let used = rows.map { $0.width }.max() ?? 0
        let height = rows.map { $0.height }.reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: min(used, width), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for i in row.items {
                let size = subviews[i].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[i].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                  proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
                x += min(size.width, bounds.width) + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [(items: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [Int], width: CGFloat, height: CGFloat)] = []
        var items: [Int] = [], x: CGFloat = 0, h: CGFloat = 0
        for (i, v) in subviews.enumerated() {
            let size = v.sizeThatFits(ProposedViewSize(width: width, height: nil))
            let w = min(size.width, width)
            if !items.isEmpty && x + spacing + w > width {
                rows.append((items, x, h))
                items = []; x = 0; h = 0
            }
            x += (items.isEmpty ? 0 : spacing) + w
            h = max(h, size.height)
            items.append(i)
        }
        if !items.isEmpty { rows.append((items, x, h)) }
        return rows
    }
}

/** A line's name on its own color, the way stations sign it. */
struct LineChip: View {
    let leg: TransitLeg

    var body: some View {
        let bg = leg.color.map { Color(hex: $0) } ?? Vela.routeBlue
        let fg = leg.textColor.map { Color(hex: $0) } ?? .white
        HStack(spacing: 3) {
            Image(systemName: vehicleSymbol(leg.vehicle)).font(.system(size: 10, weight: .bold))
            Text(leg.line.isEmpty ? leg.mode.capitalized : leg.line).font(.caption.weight(.bold))
        }
        .padding(.horizontal, 6)
        .frame(height: 22)
        .foregroundColor(fg)
        .background(RoundedRectangle(cornerRadius: 5).fill(bg))
    }
}

func vehicleSymbol(_ v: TransitLeg.Vehicle) -> String {
    switch v {
    case .walk: return "figure.walk"
    case .bus: return "bus.fill"
    case .metro: return "tram.fill.tunnel"
    case .tram: return "tram.fill"
    case .train: return "train.side.front.car"
    case .ferry: return "ferry.fill"
    case .other: return "tram.fill"
    }
}

struct TransitSteps: View {
    let trip: TransitTrip

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(trip.legs.enumerated()), id: \.offset) { _, leg in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: vehicleSymbol(leg.vehicle))
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(leg.isWalk ? .secondary : (leg.color.map { Color(hex: $0) } ?? Vela.routeBlue))
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 3) {
                        if leg.isWalk {
                            Text(leg.toName.isEmpty || leg.toName == "END" ? "Walk to the destination" : "Walk to \(leg.toName)").font(.subheadline)
                            Text("\(Fmt.duration(leg.durationSeconds)) · \(Fmt.distance(leg.distanceMeters))").font(.caption).foregroundColor(.secondary)
                        } else {
                            HStack(spacing: 6) {
                                LineChip(leg: leg)
                                if let h = leg.headsign { Text("to \(h)").font(.subheadline).lineLimit(1) }
                            }
                            Text(times(leg.depart, leg.fromName)).font(.subheadline)
                            Text("\(leg.stops) przystanków · \(Fmt.duration(leg.durationSeconds))")
                                .font(.caption).foregroundColor(.secondary)
                            Text(times(leg.arrive, "Get off at \(leg.toName)")).font(.caption).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 9)
                Divider().padding(.leading, 40)
            }
        }
    }

    private func times(_ d: Date?, _ text: String) -> String {
        d.map { "\(clock.string(from: $0))  \(text)" } ?? text
    }
}

/** Search for a place to stop at on the way. Home, work and saved places are one tap. */
struct StopPicker: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var settings = AppSettings.shared
    @State private var query = ""
    @State private var found: [Place] = []
    @State private var searching = false
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    private let along: [(String, String)] = [
        ("Stacje benzynowe", "stacja benzynowa"),
        ("Kawa", "kawa"),
        ("Restauracje", "restauracja"),
        ("Ładowanie auta", "ładowarka samochodowa"),
    ]

    var body: some View {
        NavigationStack {
            List {
                if !found.isEmpty {
                    Section {
                        Button { model.showStopsOnMap(found) } label: {
                            Label("Pokaż na mapie", systemImage: "map")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        ForEach(found) { row($0, icon: "mappin.circle.fill") }
                    } header: {
                        Text("Wyniki")
                    }
                } else if searching {
                    HStack { ProgressView(); Text("Szukam…").foregroundColor(.secondary) }
                }
                let mine = [settings.home.map { ($0, "house.fill") }, settings.work.map { ($0, "briefcase.fill") }].compactMap { $0 }
                    + settings.saved.prefix(12).map { ($0, "bookmark.fill") }
                if !mine.isEmpty && found.isEmpty {
                    Section("Twoje miejsca") { ForEach(mine, id: \.0.id) { row($0.0, icon: $0.1) } }
                }
                if found.isEmpty && !searching {
                    Section("Po drodze") {
                        ForEach(along, id: \.0) { item in
                            Button { query = item.1; run() } label: { Label(item.0, systemImage: "magnifyingglass") }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .listRowSeparator(.hidden)
            .listRowBackground(StopGlassRow())
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Szukaj przystanku")
            .onSubmit(of: .search) { run() }
            .navigationTitle("Dodaj przystanek")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Anuluj") { dismiss() } } }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .modifier(StopSheetBackdrop())
    }

    private func row(_ p: Place, icon: String) -> some View {
        HStack(spacing: 10) {
            Button {
                model.addStop(p)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon).foregroundColor(.secondary).frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).foregroundColor(.primary).lineLimit(1)
                        if let a = p.address { Text(a).font(.caption).foregroundColor(.secondary).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                    if let d = model.userLatLng?.distance(to: p.location) {
                        Text(Fmt.distance(d)).font(.caption).foregroundColor(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
            Button { model.showStopsOnMap([p]) } label: {
                Image(systemName: "map")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pokaż na mapie")
        }
    }

    private func run() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        searching = true
        found = []
        // Look between you and where you're going, so stops fall along the way.
        let a = model.userLatLng ?? model.viewport.center
        let b = model.directions?.destination.location ?? a
        let mid = LatLng((a.lat + b.lat) / 2, (a.lng + b.lng) / 2)
        let span = max(a.distance(to: b) * 1.2, 5_000)
        let useGoogle = !settings.noGoogle
        Task {
            let r = await PlaceSearch.search(q, center: mid, spanMeters: span, useGoogle: useGoogle)
            found = Array(r.places.prefix(30))
            searching = false
        }
    }
}

/** Solid dark backdrop for the stop picker sheet. */
private struct StopSheetBackdrop: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.presentationBackground { StopSheetGlass() }
        } else {
            content.background(StopSheetGlass().ignoresSafeArea())
        }
    }
}

private struct StopSheetGlass: View {
    var body: some View { Rectangle().fill(Vela.sheet(.dark)) }
}

/** Solid navy row matching the rest of the app. */
private struct StopGlassRow: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Vela.surface(.dark))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.07), lineWidth: 1))
            .padding(.vertical, 3)
            .padding(.horizontal, 2)
    }
}
