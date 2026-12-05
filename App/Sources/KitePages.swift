import SwiftUI
import UIKit

/**
 * The bar along the bottom: Map, Saved and Settings, each a big target.
 *
 * One pane of Liquid Glass, with the chosen item sitting in a little pane of its own that
 * slides from place to place, so a tap reads as one thing moving rather than two repaints.
 */
struct KiteDock: View {
    @ObservedObject var model: AppModel
    let bottomInset: CGFloat
    let pane: Namespace.ID
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let height: CGFloat = 58
    /** How far the dock sits above the screen's bottom edge. */
    static func bottomGap(_ inset: CGFloat) -> CGFloat { max(inset - 16, 10) }

    var body: some View {
        HStack(spacing: 4) {
            item(.map, on: "map.fill", off: "map", title: "Mapa")
            item(.saved, on: "bookmark.fill", off: "bookmark", title: "Zapisane")
            item(.settings, on: "gearshape.fill", off: "gearshape", title: "Ustawienia")
        }
        .padding(6)
        .frame(height: Self.height)
        .glass(Capsule(style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, Self.bottomGap(bottomInset))
    }

    private func item(_ tab: AppTab, on: String, off: String, title: String) -> some View {
        let chosen = model.tab == tab
        return Button {
            pick(tab)
        } label: {
            ZStack {
                if chosen {
                    // The pane of glass under the chosen item: teal-tinted, with a bright rim on top.
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(colors: [Vela.accentColor(scheme).opacity(scheme == .dark ? 0.34 : 0.24),
                                                    Vela.accentColor(scheme).opacity(scheme == .dark ? 0.16 : 0.10)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(
                                    LinearGradient(colors: [Color.white.opacity(scheme == .dark ? 0.34 : 0.85),
                                                            Color.white.opacity(0.04)],
                                                   startPoint: .top, endPoint: .bottom),
                                    lineWidth: 1
                                )
                        )
                        .shadow(color: Vela.accentColor(scheme).opacity(scheme == .dark ? 0.45 : 0.30), radius: 10, y: 3)
                        .matchedGeometryEffect(id: "dockPane", in: pane)
                }
                VStack(spacing: 3) {
                    Image(systemName: chosen ? on : off)
                        .font(.system(size: 18, weight: chosen ? .semibold : .regular))
                        .scaleEffect(chosen ? 1.04 : 1)
                    Text(title)
                        .font(.system(size: 11, weight: chosen ? .bold : .medium))
                }
                .foregroundColor(chosen ? Vela.accentText(scheme) : Vela.muted(scheme))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(DockPress())
        .accessibilityLabel(title)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func pick(_ tab: AppTab) {
        guard tab != model.tab else { return }
        Haptics.select()
        if model.tab == .settings { model.reloadRoutes() }
        let order: [AppTab] = [.map, .saved, .settings]
        model.tabForward = (order.firstIndex(of: tab) ?? 0) > (order.firstIndex(of: model.tab) ?? 0)
        let animation = reduceMotion ? Animation.easeInOut(duration: 0.15) : NavMotionEngine.animation(for: .drawer)
        withAnimation(animation) { model.tab = tab }
    }

    /** The item sinks a little under the finger before the pane travels. */
    private struct DockPress: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(KiteMotion.bounce, value: configuration.isPressed)
        }
    }
}

/** One medium pill at the top of the map: police heat, the risk here, and how many live reports are in view. */
struct WazeMapChips: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        if settings.wazeOn {
            let level = model.areaRisk.map { PoliceRisk.level($0) } ?? .low
            let live = model.wazeLiveCount ?? 0
            HStack(spacing: 6) {
                Image(systemName: "flame.fill").font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: 0xE91E63))
                LinearGradient(colors: [Color(hex: 0x4285F4), Color(hex: 0xE91E63), Color(hex: 0xD50000)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: 32, height: 5).clipShape(Capsule())
                Capsule().fill(Color.primary.opacity(0.2)).frame(width: 1, height: 16)
                Image(systemName: "shield.lefthalf.filled").font(.system(size: 13, weight: .bold))
                    .foregroundColor(PoliceRiskChip.color(level))
                Text(level.rawValue.capitalized).font(.system(size: 12, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.65).fixedSize(horizontal: false, vertical: true)
                Capsule().fill(Color.primary.opacity(0.2)).frame(width: 1, height: 16)
                Circle().fill(Color(hex: 0x22C55E)).frame(width: 8, height: 8)
                Text("\(live)").font(.system(size: 12, weight: .bold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundColor(.primary)
            .padding(.horizontal, 12)
            .frame(height: 38)
            .frame(maxWidth: 250, alignment: .leading)
            .glass(Capsule())
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Policja, ryzyko \(level.rawValue), \(live) zgłoszeń na żywo")
        }
    }
}

/** The Saved page of the dock: Home and Work as big tiles, then every saved place with its own Go. */
struct SavedPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var scheme
    @State private var renaming: Place?
    @State private var newName = ""

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                PageBackdrop()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Zapisane").font(.system(size: 36, weight: .heavy)).padding(.horizontal, 4)
                        HStack(spacing: 12) {
                            mineTile("house.fill", Vela.accent, "Dom", settings.home)
                            mineTile("briefcase.fill", Color(hex: 0x8B5CF6), "Praca", settings.work)
                        }
                        if let car = settings.parking {
                            row(car, icon: "parkingsign", color: Vela.accent, editable: false)
                                .glassCard()
                        }
                        if settings.saved.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "bookmark").font(.system(size: 40, weight: .semibold)).foregroundColor(Vela.muted(scheme))
                                Text("Nie ma jeszcze zapisanych miejsc").font(.title3.weight(.bold))
                                Text("Otwórz miejsce i stuknij Zapisz, żeby zostało tutaj.").font(.body).foregroundColor(Vela.muted(scheme))
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(settings.saved.enumerated()), id: \.element.id) { i, p in
                                    if i > 0 { Divider().padding(.leading, 78) }
                                    row(p, icon: "bookmark.fill", color: Color(hex: 0xF59E0B), editable: true)
                                }
                            }
                            .glassCard()
                            Text("Przytrzymaj miejsce, żeby zmienić nazwę albo usunąć.").font(.subheadline).foregroundColor(Vela.muted(scheme))
                                .padding(.horizontal, 4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, KiteDock.height + 40)
                }
            }
        }
        .alert("Zmień nazwę", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nazwa", text: $newName)
            Button("Zapisz") {
                if let p = renaming { settings.renameSaved(p.id, to: newName) }
                renaming = nil
            }
            Button("Anuluj", role: .cancel) { renaming = nil }
        }
    }

    private func distance(_ p: Place) -> String? {
        model.userLatLng.map { Fmt.distance($0.distance(to: p.location)) }
    }

    private func mineTile(_ icon: String, _ color: Color, _ title: String, _ place: Place?) -> some View {
        Button {
            if let p = place { go(p) } else {
                model.picking = title == "Dom" ? .home : .work
            }
        } label: {
            VStack(alignment: .leading) {
                IconBadge(icon: icon, color: place == nil ? Color(hex: 0x94A3B8) : color, size: 48)
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.system(size: 21, weight: .bold))
                    Spacer()
                    Text(place.flatMap(distance) ?? (place == nil ? "Ustaw" : "")).font(.system(size: 16, weight: .medium))
                        .foregroundColor(Vela.muted(scheme))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
            .glassCard()
            .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .foregroundColor(.primary)
        .contextMenu {
            if place != nil {
                Button { model.picking = title == "Dom" ? .home : .work } label: { Label("Zmień \(title.lowercased())", systemImage: "pencil") }
            }
        }
        .accessibilityLabel(place == nil ? "\(title), nie ustawiono" : "Jedź do: \(title)")
    }

    private func row(_ p: Place, icon: String, color: Color, editable: Bool) -> some View {
        HStack(spacing: 14) {
            Button { show(p) } label: {
                HStack(spacing: 14) {
                    IconBadge(icon: icon, color: color, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.system(size: 20, weight: .bold)).lineLimit(2)
                        if let line = [distance(p), p.address ?? p.category].compactMap({ $0 }).first {
                            Text(line).font(.system(size: 16)).foregroundColor(Vela.muted(scheme)).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { go(p) } label: {
                Image(systemName: "location.north.fill").font(.system(size: 24, weight: .bold))
                    .foregroundColor(Vela.onAccent(scheme))
                    .frame(width: 60, height: 60)
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(colors: [Vela.accentColor(scheme).opacity(0.92), Vela.accentColor(scheme)],
                                               startPoint: .top, endPoint: .bottom)
                            )
                            .overlay(Circle().stroke(Color.white.opacity(0.30), lineWidth: 1))
                            .shadow(color: Vela.accentColor(scheme).opacity(0.35), radius: 8, y: 3)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Prowadź do: \(p.name)")
        }
        .foregroundColor(.primary)
        .padding(.leading, 14).padding(.trailing, 12)
        .frame(minHeight: 88)
        .contextMenu {
            if editable {
                Button { newName = p.name; renaming = p } label: { Label("Zmień nazwę", systemImage: "pencil") }
                Button(role: .destructive) { settings.saved.removeAll { $0.id == p.id } } label: {
                    Label("Usuń", systemImage: "trash")
                }
            }
        }
    }

    private func go(_ p: Place) {
        Haptics.select()
        model.tabForward = false
        withAnimation(NavMotionEngine.animation(for: .drawer)) { model.tab = .map }
        model.openDirections(to: p)
    }

    private func show(_ p: Place) {
        Haptics.select()
        model.tabForward = false
        withAnimation(NavMotionEngine.animation(for: .drawer)) { model.tab = .map }
        model.select(p)
    }
}

/** The Settings page of the dock. */
struct SettingsPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                PageBackdrop()
                SettingsView(settings: settings, inTab: true, pick: { model.picking = $0 }, calibrate: { model.showCalibrate = true },
                             simulate: { scene, done in model.startCouch(scene, done: done) },
                             rideAgain: { model.rideAgain($0, reverse: $1) },
                             onChange: { model.reloadRoutes() })
                    .safeAreaInset(edge: .bottom) { Color.clear.frame(height: KiteDock.height + KiteDock.bottomGap(geo.safeAreaInsets.bottom) + 24) }
            }
        }
    }
}

/** Choosing home or work: type an address or postcode, or use where you are now. */
struct PlacePicker: View {
    @ObservedObject var model: AppModel
    let kind: PickKind
    @ObservedObject private var settings = AppSettings.shared
    @State private var query = ""
    @State private var found: [Place] = []
    @State private var searching = false
    @State private var task: Task<Void, Never>?
    @State private var locating = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    private var title: String { kind == .home ? "Dom" : "Praca" }
    private var current: Place? { kind == .home ? settings.home : settings.work }

    var body: some View {
        NavigationView {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section {
                        Button { useHere() } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "location.fill").font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.white).frame(width: 40, height: 40)
                                    .background(Circle().fill(Vela.routeBlue))
                                Text("Użyj miejsca, w którym jestem").font(.system(size: 19, weight: .semibold)).foregroundColor(.primary)
                                Spacer()
                                if locating { ProgressView() }
                            }
                        }
                        .disabled(model.userLatLng == nil || locating)
                    } footer: {
                        Text(model.location.denied ? "Lokalizacja jest wyłączona. Wpisz adres ręcznie."
                             : "Możesz też wpisać adres lub kod pocztowy.")
                    }
                    if let p = current {
                        Section("Obecnie ustawiono") {
                            row(p)
                            Button(role: .destructive) {
                                if kind == .home { model.setHome(nil) } else { model.setWork(nil) }
                                dismiss()
                            } label: { Label("Usuń: \(title.lowercased())", systemImage: "trash") }
                        }
                    }
                } else if !found.isEmpty {
                    Section { ForEach(found) { row($0) } }
                } else if searching {
                    HStack(spacing: 10) { ProgressView(); Text("Szukam…").foregroundColor(.secondary) }
                } else {
                    Text(Connectivity.explain("Nic jeszcze nie znaleziono. Wpisz więcej szczegółów lub kod pocztowy."))
                        .foregroundColor(.secondary)
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Adres lub kod pocztowy")
            .onChange(of: query) { q in lookUp(q, full: false) }
            .onSubmit(of: .search) { lookUp(query, full: true) }
            .kiteList()
            .navigationTitle("Ustaw: \(title.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Anuluj") { dismiss() } } }
        }
    }

    private func row(_ p: Place) -> some View {
        Button { pick(p) } label: {
            HStack(spacing: 14) {
                Image(systemName: "mappin.circle.fill").font(.system(size: 26)).foregroundColor(Vela.accentText(scheme))
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).font(.system(size: 18, weight: .semibold)).foregroundColor(.primary).lineLimit(2)
                    if let a = p.address, a != p.name {
                        Text(a).font(.system(size: 15)).foregroundColor(.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if let d = model.userLatLng?.distance(to: p.location) {
                    Text(Fmt.distance(d)).font(.system(size: 15)).foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func pick(_ p: Place) {
        if kind == .home { model.setHome(p) } else { model.setWork(p) }
        dismiss()
    }

    private func useHere() {
        guard let me = model.userLatLng else { return }
        locating = true
        Task {
            let near = await Photon.reverse(me)
            var p = Place(id: "\(kind.rawValue):\(me.lat),\(me.lng)", name: near?.name ?? title, location: me, source: "osm")
            p.address = near?.address
            locating = false
            pick(p)
        }
    }

    /** As you type: quick suggestions. On Search: a full search, postcodes included. */
    private func lookUp(_ text: String, full: Bool) {
        task?.cancel()
        let q = text.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { found = []; searching = false; return }
        searching = true
        let center = model.userLatLng ?? model.viewport.center
        let useGoogle = !settings.noGoogle
        task = Task {
            if !full { try? await Task.sleep(nanoseconds: 300_000_000) }
            guard !Task.isCancelled else { return }
            var places: [Place] = []
            if full {
                places = await PlaceSearch.search(q, center: center, spanMeters: 50_000, useGoogle: useGoogle).places
            } else {
                if let pc = await Postcodes.lookup(q) { places = [pc] }
                if places.isEmpty, useGoogle {
                    places = (try? await GoogleClient.shared.suggest(q, near: center, spanMeters: 50_000))?.places ?? []
                }
                if places.isEmpty { places = (try? await Photon.search(q, near: center, limit: 10)) ?? [] }
            }
            guard !Task.isCancelled else { return }
            found = Array(places.prefix(20))
            searching = false
        }
    }
}
