import CoreLocation
import MapKit
import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var model = AppModel()
    @ObservedObject private var launch = LaunchAction.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.horizontalSizeClass) private var hClass
    @Environment(\.verticalSizeClass) private var vClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var dockMotion
    @State private var screen: CGSize = .zero
    @State private var pageBackdropVisible = false
    /** The side panel's width on a big screen held sideways (the open iPhone Duo), 0 on a phone. */
    private var panel: CGFloat { SidePanel.width(for: screen, h: hClass, v: vClass) }

    /** Where the weather is asked for: your position rounded to about 10 km, so it only asks again after you've moved. */
    private var weatherSpot: String {
        guard let p = model.userLatLng else { return "" }
        return "\((p.lat * 10).rounded() / 10),\((p.lng * 10).rounded() / 10)"
    }

    @State private var showWeather = false
    @State private var showPlayer = false
    @State private var fuelPeek = false
    @ObservedObject private var music = NowPlay.shared

    /** The pieces on the row under the search bar: only on the plain map, with nothing picked or being planned. */
    private var plainMap: Bool {
        model.tab == .map && model.nav == nil && model.directions == nil && model.selected == nil && model.results.isEmpty
    }
    private var showFuelChip: Bool {
        plainMap && settings.defaultMode == .drive && settings.fuelOn && model.fuelBest != nil && model.fuelInfo == nil && model.roadInfo == nil
            && (settings.fuelOnReserve || fuelPeek)
    }
    private var showWeatherBall: Bool { plainMap && settings.weatherOn }
    /** Weather and fuel stand in a column on the left while the search is open or a notice or card is showing. */
    private var columnMode: Bool { model.searchActive || model.topBannerShowing }
    /** Keep floating cards clear of the top search field, route endpoints and weather controls. */
    private var sidePillInset: CGFloat {
        plainMap && (settings.weatherOn || (settings.defaultMode == .drive && settings.fuelOn && model.fuelBest != nil)) ? 58 : 0
    }
    private var mapTopCardInset: CGFloat {
        if model.directions != nil { return model.endpointsCardHeight + 14 }
        if model.selected != nil || !model.results.isEmpty { return 66 + 54 + 14 }
        let weatherBottom: CGFloat = showWeatherBall ? 58 + 34 + 12 : 64
        let fuelBottom: CGFloat = showFuelChip ? 58 + 52 + 12 : 0
        let stackedPillsBottom: CGFloat = 58 + (showWeatherBall ? 34 : 0)
            + (showFuelChip ? (showWeatherBall ? 8 : 0) + 52 : 0) + 12
        return max(weatherBottom, max(fuelBottom, columnMode ? stackedPillsBottom : 64))
    }

    private var dark: Bool { settings.colorScheme.map { $0 == .dark } ?? (systemScheme == .dark) }
    private func tabOrder(_ tab: AppTab) -> Int {
        switch tab { case .map: return 0; case .saved: return 1; case .settings: return 2 }
    }
    private var tabSpring: Animation { NavMotionEngine.animation(for: .drawer) }
    private var tabTransition: AnyTransition {
        guard !reduceMotion else { return .opacity.animation(.easeInOut(duration: 0.15)) }
        let edge: Edge = model.tabForward ? .trailing : .leading
        let removalEdge: Edge = model.tabForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: edge).animation(tabSpring),
            removal: .move(edge: removalEdge).animation(tabSpring)
        )
    }
    private func selectTab(_ tab: AppTab) {
        guard tab != model.tab else { return }
        model.tabForward = tabOrder(tab) > tabOrder(model.tab)
        Haptics.select()
        if tab != .map { pageBackdropVisible = true }
        let animation = reduceMotion ? Animation.easeInOut(duration: 0.15) : tabSpring
        withAnimation(animation, completionCriteria: .logicallyComplete) {
            model.tab = tab
        } completion: {
            if tab == .map && model.tab == .map { pageBackdropVisible = false }
        }
    }

    var body: some View {
        ZStack {
            VelaMapView(model: model, settings: settings, dark: dark)
                .ignoresSafeArea()
            // Stationary opaque cover prevents the moving page from exposing the live map.
            if pageBackdropVisible {
                PageBackdrop()
                    .zIndex(1)
                    .accessibilityHidden(true)
            }
            // Keep BrowseOverlay mounted so MapKit and search state survive tab changes.
            BrowseOverlay(model: model)
                .opacity(model.tab == .map && model.nav == nil && model.directions == nil ? 1 : 0)
                .allowsHitTesting(model.tab == .map && model.nav == nil && model.directions == nil)
                .animation(reduceMotion ? .easeInOut(duration: 0.15) : tabSpring, value: model.tab)
                .zIndex(model.tab == .map ? 2 : 0)
                .id(settings.theme == .black)

            // Foreground route and non-map pages sit above the persistent map page.
            Group {
                if let nav = model.nav {
                    NavigationOverlay(model: model, nav: nav)
                } else if model.directions != nil {
                    DirectionsOverlay(model: model).inSidePanel(panel)
                } else if model.tab == .saved {
                    SavedPage(model: model, onSelectTab: selectTab).sidePage(panel)
                        .transition(tabTransition).zIndex(3)
                } else if model.tab == .settings {
                    SettingsPage(model: model).sidePage(panel)
                        .transition(tabTransition).zIndex(3)
                }
            }
            .id(settings.theme == .black)
            if let ask = model.pump {
                VStack {
                    FuelPumpCard(settings: settings, ask: ask,
                                 no: { withAnimation { model.pumpNo() } },
                                 yes: { withAnimation { model.pumpYes() } },
                                 add: { litres in withAnimation { model.pumpAdd(litres: litres) } })
                        .padding(.horizontal, 12)
                        .padding(.top, model.nav?.isCouch == true ? 118 : 62)
                    Spacer()
                }
                .inSidePanel(panel)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            if let info = model.wazeInfo, model.tab == .map {
                VStack {
                    WazeInfoCard(alert: info, directionMatch: model.reportDirectionMatch,
                                 distanceMeters: model.reportDistanceMeters) { withAnimation { model.wazeInfo = nil; model.reportDirectionMatch = nil } }
                        .padding(.trailing, sidePillInset)
                        .padding(.top, mapTopCardInset)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    Spacer()
                }
                .inSidePanel(panel)
            }
            // Fuel, the tiny music square and weather share the row under the search bar.
            if plainMap && !model.searchActive {
                VStack {
                    if columnMode {
                        HStack {
                            Spacer(minLength: 0)
                            VStack(alignment: .trailing, spacing: 8) {
                                if showWeatherBall { WeatherBall { showWeather = true } }
                                if showFuelChip, let best = model.fuelBest {
                                    FuelMini(station: best) { withAnimation { model.fuelInfo = best } }
                                }
                            }
                            .padding(.top, 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 58)
                    } else {
                        HStack(alignment: .top) {
                            Spacer(minLength: 0)
                            if showWeatherBall { WeatherBall { showWeather = true } }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 58)
                    }
                    Spacer()
                }
                .inSidePanel(panel)
                .animation(KiteMotion.easeOut, value: columnMode)
            }
            if let st = model.fuelInfo, model.tab == .map, model.nav == nil {
                VStack {
                    FuelCard(station: st, meters: model.userLatLng.map { $0.distance(to: st.location) },
                             go: {
                                 model.fuelInfo = nil
                                 model.select(Place(id: "fuel:\(st.id)", name: st.title, location: st.location, source: "osm"))
                             },
                             close: { withAnimation { model.fuelInfo = nil } })
                        .padding(.top, mapTopCardInset)
                        .padding(.trailing, sidePillInset)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    Spacer()
                }
                .inSidePanel(panel)
            }
            if let event = model.roadInfo, model.tab == .map {
                VStack {
                    VStack(spacing: 8) {
                        RoadEventCard(event: event, directionMatch: model.reportDirectionMatch,
                                      distanceMeters: model.reportDistanceMeters) { withAnimation { model.roadInfo = nil; model.reportDirectionMatch = nil } }
                        if event.id.hasPrefix("user-") {
                            Button("Usuń zgłoszenie") {
                                ClosureBoard.shared.remove(event.id)
                                withAnimation { model.roadInfo = nil }
                            }
                            .font(.system(size: 15, weight: .bold))
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.trailing, sidePillInset)
                    .padding(.top, mapTopCardInset)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    Spacer()
                }
                .inSidePanel(panel)
            }
            if model.nav == nil && model.directions == nil && !model.searchActive
                && (model.tab != .map || (model.selected == nil && model.results.isEmpty)) {
                GeometryReader { geo in
                    KiteDock(model: model, bottomInset: geo.safeAreaInsets.bottom, pane: dockMotion, onSelectTab: selectTab)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                        .offset(y: geo.safeAreaInsets.bottom)
                }
                .zIndex(100)
            }
        }
        .overlay(alignment: .bottom) {
            if DemoScript.step == "wazemap" || DemoScript.step == "wazeuk" || DemoScript.step == "wazesizes" {
                // Screenshot run only: what Waze answered, since the build's computers can't be trusted to get through.
                TimelineView(.periodic(from: .now, by: 2)) { _ in
                    Text((Waze.lastStatus.map { "Waze: HTTP \($0.code), \($0.count) reports\($0.viaPage ? " via page" : ""): \($0.summary)" } ?? "Waze: not asked yet")
                         + "\n" + WazeWeb.shared.note + (DemoScript.wazeProbe.isEmpty ? "" : "\n" + DemoScript.wazeProbe))
                        .font(.caption.monospaced()).padding(6).background(Color.red).foregroundColor(.white)
                        .padding(.bottom, 120)
                }
            }
        }
        .background(GeometryReader { g in
            Color.clear
                .onAppear { screen = g.size }
                .onChange(of: g.size) { screen = $0 }
        })
        .task(id: weatherSpot) {
            if settings.weatherOn, let p = model.userLatLng {
                await WeatherNow.shared.refresh(lat: p.lat, lng: p.lng)
            }
        }
        .environment(\.sidePanel, panel)
        .onAppear { model.sideInset = panel }
        .onChange(of: panel) { model.sideInset = $0 }
        .onChange(of: model.tab) { tab in
            if tab != .map {
                model.wazeInfo = nil
                model.roadInfo = nil
                model.reportDirectionMatch = nil
            }
        }
        .onChange(of: model.directions != nil) { active in
            if active {
                model.wazeInfo = nil
                model.roadInfo = nil
                model.reportDirectionMatch = nil
            }
        }
        .animation(KiteMotion.easeOut, value: model.wazeInfo?.id)
        .animation(KiteMotion.easeOut, value: model.roadInfo?.id)
        .kiteType()
        .buttonStyle(PressableButtonStyle())
        .toggleStyle(HapticToggleStyle())
        .preferredColorScheme(settings.colorScheme)
        .overlay {
            if showPlayer && model.nav == nil {
                MusicPlayerOverlay(music: music, shown: $showPlayer)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .sheet(isPresented: $showWeather) {
            WeatherSheet(spot: model.userLatLng, settings: settings)
                .presentationDetents([.medium, .large])
        }
        .task { await DemoScript.run(model) }
        .task {
            await OfflineOSMRouter.shared.prefetchSavedPlaces(home: settings.home, work: settings.work, mode: settings.defaultMode)
        }
        .onChange(of: settings.home?.id) { _ in
            Task { await OfflineOSMRouter.shared.prefetchSavedPlaces(home: settings.home, work: settings.work, mode: settings.defaultMode) }
        }
        .onChange(of: settings.work?.id) { _ in
            Task { await OfflineOSMRouter.shared.prefetchSavedPlaces(home: settings.home, work: settings.work, mode: settings.defaultMode) }
        }
        .onChange(of: settings.defaultMode) { mode in
            Task { await OfflineOSMRouter.shared.prefetchSavedPlaces(home: settings.home, work: settings.work, mode: mode) }
        }
        .onReceive(launch.$pending) { kind in
            guard let kind else { return }
            launch.pending = nil
            Task { await model.perform(kind) }
        }
        .onChange(of: model.showSettings) { on in
            // Older ways in (a shortcut, the demo) open the Settings page of the dock.
            guard on else { return }
            model.showSettings = false
            selectTab(.settings)
        }
        .onChange(of: model.showSaved) { on in
            guard on else { return }
            model.showSaved = false
            selectTab(.saved)
        }
        .sheet(isPresented: $model.showLayers) {
            LayersSheet(settings: settings).kiteType()
        }
        .fullScreenCover(isPresented: $model.showCalibrate) {
            CalibrateSheet(location: model.location).kiteType()
        }
        .fullScreenCover(isPresented: .constant(DemoScript.step?.hasPrefix("svtest") == true)) {
            // Screenshot run only: the viewer on a test pattern, turned right by the step's number.
            GoogleStreetViewScreen(name: "Test pattern", pano: StreetView.Panorama(id: PanoramaViewer.testID, location: LatLng(0, 0)),
                                   heading: Double(DemoScript.step?.dropFirst(6) ?? "") ?? 0)
        }
        .fullScreenCover(isPresented: Binding(get: {
            (!settings.welcomed || settings.needsWazeChoice)
                && (!DemoScript.active || DemoScript.step == "welcome" || DemoScript.step == "wazeintro")
        }, set: { _ in })) {
            // First the Google choice, then (also once for people updating) the Waze one.
            Group {
                if settings.welcomed { WazeIntroView(settings: settings) } else { WelcomeView(settings: settings) }
            }
            .kiteType()
        }
        .sheet(isPresented: $model.addingStop) {
            StopPicker(model: model).kiteType()
        }
        .sheet(item: $model.picking) { kind in
            PlacePicker(model: model, kind: kind).kiteType()
        }
        .onChange(of: settings.welcomed && !settings.needsWazeChoice) { ready in
            if ready { model.location.start() }
        }
    }
}

/** Auto, on foot, or by bike: swaps the map and the routes that follow. */
struct ModeMapSwitch: View {
    @ObservedObject var settings: AppSettings
    @Namespace private var modeMotion

    var body: some View {
        HStack(spacing: 3) {
            ForEach([TravelMode.drive, .walk, .bike]) { mode in
                let selected = settings.defaultMode == mode
                Button {
                    guard !selected else { return }
                    Haptics.select()
                    withAnimation(KiteMotion.current) { settings.defaultMode = mode }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: icon(mode)).font(.system(size: 12, weight: .semibold))
                        Text(title(mode)).font(.system(size: 12, weight: .semibold)).fixedSize()
                    }
                    .foregroundColor(selected ? Vela.accentText(.dark) : Vela.muted(.dark))
                    .frame(maxWidth: .infinity).frame(height: 34)
                    .background {
                        if selected {
                            Capsule().fill(Vela.accentColor(.dark).opacity(0.20))
                                .overlay(Capsule().stroke(Vela.accentColor(.dark).opacity(0.30), lineWidth: 1))
                                .matchedGeometryEffect(id: "map-mode-selection", in: modeMotion)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(ModePressStyle())
                .accessibilityLabel(title(mode))
            }
        }
        .padding(3).frame(maxWidth: 252)
        .background(Capsule().fill(Vela.surface(.dark).opacity(0.94))
            .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1)))
    }

    private func icon(_ mode: TravelMode) -> String {
        switch mode { case .drive: return "car.fill"; case .walk: return "figure.walk"; case .bike: return "bicycle" }
    }
    private func title(_ mode: TravelMode) -> String {
        switch mode { case .drive: return "Auto"; case .walk: return "Pieszo"; case .bike: return "Rower" }
    }
    private struct ModePressStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.scaleEffect(configuration.isPressed ? 0.96 : 1)
                .animation(KiteMotion.bounce, value: configuration.isPressed)
        }
    }
}

/** The map page: a big "Where to?" bar, Home and Work one tap away, and the results or place sheet. */
struct BrowseOverlay: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var settings = AppSettings.shared
    @StateObject private var voice = VoiceSearch()
    @FocusState private var searchFocused: Bool
    @Namespace private var searchMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.sidePanel) private var panel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showClosure = false
    @State private var fuelPeek = false

    private var hasSheet: Bool { model.selected != nil || !model.results.isEmpty }
    /** Room on the left of the notice for the weather and fuel pills, when they stand there. */
    private var noticeInset: CGFloat {
        let pills: Bool = settings.weatherOn || (settings.fuelOn && model.fuelBest != nil)
        let clear: Bool = model.results.isEmpty && model.selected == nil
        return (pills && clear) ? 58 : 0
    }
    /** Only the map and the dock when nothing is open. */
    private var idle: Bool { !hasSheet && !searchFocused && !voice.listening }

    var body: some View {
        GeometryReader { geo in
            let full = geo.size.height + geo.safeAreaInsets.bottom
            let sheetH = hasSheet ? BottomSheet<EmptyView, EmptyView>.height(model.detent, container: full, peek: 230) : 0
            // Room the dock takes at the bottom, from the screen's edge.
            let dockTop = KiteDock.height + KiteDock.bottomGap(geo.safeAreaInsets.bottom)
            ZStack(alignment: .top) {
                if idle {
                    WazeMapChips(model: model)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 12)
                        .padding(.trailing, 96)
                        .padding(.top, 2)
                }
                // Compact map buttons, lifted closer to the top edge.
                VStack {
                    HStack(alignment: .top) {
                        Spacer()
                        VStack(spacing: 8) {
                            MapFab(icon: "square.3.layers.3d", size: 44) { model.showLayers = true }
                                .accessibilityLabel("Warstwy mapy")
                            if model.mapHeading > 1 && model.mapHeading < 359 {
                                Button { model.map?.setDirection(0, animated: true) } label: {
                                    CompassNeedle()
                                        .rotationEffect(.degrees(-model.mapHeading))
                                        .frame(width: 44, height: 44)
                                        .glass(Circle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Ustaw mapę na północ")
                                .transition(.scale.combined(with: .opacity))
                            }
                        }
                    }
                    // With a side panel the search box isn't above them: they go to the top right.
                    .padding(.top, 8)
                    Spacer()
                    // During navigation, NavigationOverlay owns the single recenter control.
                    // Do not stack a second map-location button underneath it.
                    if model.nav == nil && !searchFocused && !voice.listening
                        && (sheetH < full * 0.6 || panel > 0) {
                        HStack(alignment: .bottom) {
                            Spacer()
                            VStack(alignment: .trailing, spacing: 12) {
                                if settings.parkingButton || settings.parking != nil {
                                    Menu {
                                        Button { model.saveParking() } label: { Label("Zapisz miejsce", systemImage: "parkingsign") }
                                        if settings.parking != nil {
                                            Button { model.walkToCar() } label: { Label("Prowadź pieszo do auta", systemImage: "figure.walk") }
                                            Button(role: .destructive) { model.clearParking() } label: { Label("Zapomnij miejsce", systemImage: "trash") }
                                        }
                                    } label: {
                                        Image(systemName: "parkingsign")
                                            .font(.system(size: 19, weight: .semibold))
                                            .foregroundColor(settings.parking != nil ? Vela.accent : .primary)
                                            .frame(width: 48, height: 48)
                                            .glassButton(Circle())
                                    }
                                    .accessibilityLabel("Parking")
                                }
                                MapFab(icon: "location.north.fill", tint: Vela.accent, size: 48, prominent: true) {
                                    model.centerOnUser()
                                }
                                .accessibilityLabel(model.location.denied ? "Włącz lokalizację w Ustawieniach" : "Wyśrodkuj na mojej pozycji")
                                .contextMenu {
                                    if let u = model.userLatLng {
                                        ShareLink(item: URL(string: "https://maps.google.com/?q=\(u.lat),\(u.lng)")!) {
                                            Label("Udostępnij moją lokalizację", systemImage: "square.and.arrow.up")
                                        }
                                        Button { UIPasteboard.general.string = String(format: "%.6f, %.6f", u.lat, u.lng) } label: {
                                            Label("Kopiuj moje współrzędne", systemImage: "doc.on.doc")
                                        }
                                    }
                                    Button { showClosure = true } label: { Label("Zgłoś zamknięcie", systemImage: "exclamationmark.triangle.fill") }
                                }
                            }
                        }
                        .padding(.bottom, panel > 0 ? 16
                                 : hasSheet ? max(sheetH - geo.safeAreaInsets.bottom, 0) + 14
                                 : max(dockTop - geo.safeAreaInsets.bottom, 0) + (idle ? 88 : 16))
                        .padding(.leading, panel)
                    }
                }
                .padding(.horizontal, 16)

                if hasSheet {
                    VStack {
                        Spacer()
                        sheet(full: full)
                    }
                    .ignoresSafeArea(edges: .bottom)
                    .inSidePanel(panel)
                    .transition(.asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.985, anchor: .bottom)),
                        removal: .move(edge: .bottom).combined(with: .opacity)
                    ))
                }

                if idle || searchFocused || voice.listening || hasSheet {
                    Color.clear
                        .frame(width: geo.size.width, height: geo.size.height)
                        .overlay(alignment: .bottom) {
                            VStack(spacing: 8) {
                                if searchFocused {
                                    SuggestionsPanel(model: model) {
                                        Haptics.select()
                                        withAnimation(reduceMotion ? nil : NavMotionEngine.animation(for: .drawer)) { searchFocused = false }
                                    }
                                    .frame(maxHeight: 280)
                                    .transition(reduceMotion
                                        ? .opacity
                                        : .asymmetric(
                                            insertion: .modifier(
                                                active: BubbleRevealModifier(progress: 0),
                                                identity: BubbleRevealModifier(progress: 1)
                                            ),
                                            removal: .opacity
                                        ))
                                    .animation(reduceMotion ? nil : NavMotionEngine.animation(for: .drawer),
                                               value: searchFocused)
                                }
                                if voice.listening { ListeningCard(voice: voice) }
                                if !voice.listening && !hasSheet {
                                    HStack(spacing: 8) {
                                        ModeMapSwitch(settings: settings)
                                        Spacer(minLength: 2)
                                        if settings.defaultMode == .drive, settings.fuelOn, let best = model.fuelBest, model.fuelInfo == nil, model.roadInfo == nil {
                                            if settings.fuelOnReserve || fuelPeek {
                                                FuelChip(station: best, meters: model.userLatLng.map { $0.distance(to: best.location) }) {
                                                    withAnimation(KiteMotion.current) { model.fuelInfo = best }
                                                }
                                                .fixedSize(horizontal: true, vertical: false)
                                            } else {
                                                Button { withAnimation(KiteMotion.current) { fuelPeek = true } } label: {
                                                    Image(systemName: "fuelpump.fill")
                                                        .font(.system(size: 13, weight: .semibold))
                                                        .foregroundColor(Color(hex: 0x16A34A))
                                                        .frame(width: 34, height: 34)
                                                        .glassButton(Capsule())
                                                }
                                                .buttonStyle(.plain)
                                                .accessibilityLabel("Pokaż ceny paliw")
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                }
                                SearchBar(model: model, voice: voice, focused: $searchFocused,
                                          trailingInset: hasSheet ? 72 : 0, transitionNamespace: searchMotion)
                                    .offset(y: hasSheet ? -(geo.size.height - 66) : 0)
                                    .animation(reduceMotion ? nil : NavMotionEngine.animation(for: .drawer), value: hasSheet)
                            }
                            .padding(.bottom, searchFocused || voice.listening ? 8 : hasSheet ? 12 : dockTop + 10)
                        }
                        .ignoresSafeArea(edges: searchFocused ? [] : .bottom)
                        .inSidePanel(panel)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                VStack(spacing: 12) {
                    if let n = model.notice, !searchFocused {
                        NoticeBanner(text: n) { model.notice = nil }
                            .padding(.leading, noticeInset)
                    }
                    if !searchFocused { StatusCards() }
                }
                .padding(.top, 6)
                .inSidePanel(panel)
            }
            // Keep MapKit outside the focus animation; animate only the search surfaces.
            // Keep MapKit and keyboard layout out of broad implicit animations.
        }
        .onChange(of: searchFocused) { focused in
            model.searchActive = focused
            if focused {
                withAnimation(reduceMotion ? nil : NavMotionEngine.animation(for: .card)) {
                    model.wazeInfo = nil
                    model.roadInfo = nil
                    model.reportDirectionMatch = nil
                }
            }
        }
        .onDisappear { model.searchActive = false }
        .onChange(of: settings.defaultMode) { _ in
            guard model.tab == .map, model.nav == nil, model.directions == nil,
                  model.selected == nil, model.results.isEmpty else { return }
            model.centerOnUser()
        }
        .task {
            // Screenshot run only: the search box open, to check nothing sits on its panel.
            guard DemoScript.step == "searchfocus" else { return }
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            searchFocused = true
        }
        .sheet(isPresented: $showClosure) {
            ClosureReportSheet(at: model.userLatLng) { showClosure = false }.kiteType()
        }
    }

    @ViewBuilder
    private func sheet(full: CGFloat) -> some View {
        if let place = model.selected {
            BottomSheet(detent: $model.detent, containerHeight: full, peekHeight: 230) {
                PlaceHeader(model: model, place: place)
            } content: {
                PlaceBody(model: model, place: place)
            }
            .id(place.id)
        } else {
            BottomSheet(detent: $model.detent, containerHeight: full, peekHeight: 230, topClearance: 84) {
                ResultsHeader(model: model)
            } content: {
                ResultsList(model: model)
            }
        }
    }
}

/**
 * A compact circular reveal for the search suggestions. Its origin is the lower
 * centre of the panel, directly above the search field; Reduce Motion uses opacity.
 */
private struct BubbleRevealShape: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let origin = CGPoint(x: rect.midX, y: rect.maxY)
        let farthest = [
            hypot(origin.x - rect.minX, origin.y - rect.minY),
            hypot(origin.x - rect.maxX, origin.y - rect.minY),
            hypot(origin.x - rect.minX, origin.y - rect.maxY),
            hypot(origin.x - rect.maxX, origin.y - rect.maxY)
        ].max() ?? 0
        let radius = max(0.5, farthest * max(0, min(progress, 1)))
        return Path(ellipseIn: CGRect(x: origin.x - radius, y: origin.y - radius,
                                      width: radius * 2, height: radius * 2))
    }
}

private struct BubbleRevealModifier: AnimatableModifier {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .mask(BubbleRevealShape(progress: progress))
            .scaleEffect(0.985 + 0.015 * progress, anchor: .bottom)
            .opacity(Double(progress))
    }
}

/** "Where to?": the one way into search, big enough to hit from a phone holder. */
struct SearchBar: View {
    @ObservedObject var model: AppModel
    @ObservedObject var voice: VoiceSearch
    var focused: FocusState<Bool>.Binding
    var trailingInset: CGFloat = 0
    var transitionNamespace: Namespace.ID
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            if focused.wrappedValue || !model.results.isEmpty || model.selected != nil {
                Button {
                    Haptics.select()
                    if focused.wrappedValue {
                        withAnimation(NavMotionEngine.animation(for: .drawer)) { focused.wrappedValue = false }
                    } else {
                        model.clearSearch()
                    }
                } label: {
                    Image(systemName: "arrow.left").font(.system(size: 22, weight: .semibold))
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Wstecz")
            } else {
                Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Vela.muted(scheme))
                    .padding(.leading, 8)
            }
            TextField("Gdzie jedziemy?", text: $model.query)
                .font(.system(size: 16, weight: .medium))
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit { model.search() }
                .onChange(of: model.query) { q in
                    if focused.wrappedValue { model.typed(q) }
                }
            if model.searching {
                ProgressView().frame(width: 40, height: 40)
            } else if !model.query.isEmpty || !model.results.isEmpty || model.selected != nil {
                Button {
                    Haptics.tap()
                    model.clearSearch()
                    withAnimation(NavMotionEngine.animation(for: .drawer)) { focused.wrappedValue = false }
                } label: {
                    Image(systemName: "xmark").font(.system(size: 19, weight: .bold))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Vela.chip(scheme)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Wyczyść wyszukiwanie")
            } else {
                Button {
                    Haptics.tap()
                    withAnimation(NavMotionEngine.animation(for: .drawer)) { focused.wrappedValue = false }
                    voice.start(onDone: { text in
                        model.query = text
                        model.search(text)
                    }, onError: { model.notice = $0 })
                } label: {
                    Image(systemName: "mic.fill").font(.system(size: 16, weight: .semibold))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Vela.chip(scheme)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Szukaj głosem")
            }
        }
        .foregroundColor(.primary)
        // Focus animates only local search affordances, never the map surface.
        .onChange(of: focused.wrappedValue) { active in if active { Haptics.select() } }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(height: 44)
        .matchedGeometryEffect(id: "navi-search-capsule", in: transitionNamespace)
        .glass(Capsule())
        .navActiveGlow(focused.wrappedValue)
        .animation(NavMotionEngine.animation(for: .control), value: focused.wrappedValue)
        .padding(.leading, 16)
        .padding(.trailing, 16 + trailingInset)
        .frame(maxWidth: .infinity)
    }
}

struct SuggestionsPanel: View {
    @ObservedObject var model: AppModel
    @ObservedObject var settings = AppSettings.shared
    let done: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var copiedLink = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if !model.query.isEmpty && !(model.suggestions.places.isEmpty && model.suggestions.queries.isEmpty) {
                    ForEach(model.suggestions.places.prefix(6)) { p in
                        Button { done(); model.openSuggestion(p) } label: {
                            HStack(spacing: 16) {
                                Image(systemName: "mappin.circle.fill").font(.system(size: 20)).frame(width: 22).foregroundColor(.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.name).foregroundColor(.primary).lineLimit(1)
                                    if let a = p.address { Text(a).font(.caption).foregroundColor(.secondary).lineLimit(1) }
                                }
                                Spacer()
                                if let d = p.distanceMeters { Text(Fmt.distance(d)).font(.caption).foregroundColor(.secondary) }
                            }
                            .padding(.horizontal, 18)
                            .frame(minHeight: 40)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(model.suggestions.queries.prefix(5), id: \.self) { q in
                        row(icon: "magnifyingglass", text: q) { done(); model.search(q) }
                    }
                } else {
                    if copiedLink {
                        // The system Paste button reads the clipboard without iOS asking first.
                        HStack(spacing: 16) {
                            Image(systemName: "link").frame(width: 22).foregroundColor(.secondary)
                            Text("Otwórz skopiowany link do mapy").foregroundColor(.primary)
                            Spacer()
                            PasteButton(payloadType: String.self) { strings in
                                guard let text = strings.first else { return }
                                Task { @MainActor in
                                    done()
                                    model.openLink(text)
                                }
                            }
                            .labelStyle(.titleOnly)
                            .buttonBorderShape(.capsule)
                            .tint(Vela.accent)
                        }
                        .padding(.horizontal, 18)
                        .frame(height: 50)
                    }
                    Shortcuts(model: model, done: done)
                    if !settings.recentPlaces.isEmpty || !settings.recents.isEmpty {
                        HStack {
                            Text("Ostatnie").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                            Spacer()
                            Button("Wyczyść") { settings.recents = []; settings.recentPlaces = [] }
                                .font(.subheadline).foregroundColor(Vela.accent)
                        }
                        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 4)
                        ForEach(settings.recentPlaces.prefix(5)) { p in
                            Button { done(); model.openSuggestion(p) } label: {
                                HStack(spacing: 16) {
                                    Image(systemName: "clock").frame(width: 22).foregroundColor(.secondary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(p.name).foregroundColor(.primary).lineLimit(1)
                                        if let a = p.address ?? p.category { Text(a).font(.caption).foregroundColor(.secondary).lineLimit(1) }
                                    }
                                    Spacer()
                                    if let d = model.userLatLng?.distance(to: p.location) {
                                        Text(Fmt.distance(d)).font(.caption).foregroundColor(.secondary)
                                    }
                                }
                                .padding(.horizontal, 18)
                                .frame(minHeight: 38)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) { settings.recentPlaces.removeAll { $0.id == p.id } } label: {
                                    Label("Usuń z ostatnich", systemImage: "trash")
                                }
                            }
                        }
                        ForEach(settings.recents.filter { q in !settings.recentPlaces.prefix(5).contains { $0.name == q } }.prefix(6), id: \.self) { q in
                            row(icon: "magnifyingglass", text: q) { done(); model.search(q) }
                                .contextMenu {
                                    Button(role: .destructive) { settings.recents.removeAll { $0 == q } } label: {
                                        Label("Usuń z ostatnich", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    // Recents first, like every maps app: most searches are for somewhere you've been.
                    Text("W pobliżu").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 4)
                    ForEach(Category.all) { c in
                        row(icon: c.icon, text: c.label) { done(); model.search(c.query, title: c.label) }
                    }
                }
            }
            .padding(.vertical, 6)
            .font(.system(size: 15))
        }
        // Smaller and see-through: the map stays readable behind it.
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Vela.surface(.dark))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(
                            LinearGradient(colors: [Vela.accent.opacity(0.24), Color.white.opacity(0.07), Vela.accent.opacity(0.10)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 0.9
                        )
                }
                .shadow(color: Vela.accentSoft.opacity(0.16), radius: 22, y: 8)
        )
        .overlay(alignment: .top) {
            Capsule().fill(LinearGradient(colors: [Vela.accent.opacity(0.42), .clear],
                                          startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
                .padding(.horizontal, 30)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: 260)
        .task {
            // Only checks whether the clipboard looks like a link; it doesn't read it.
            guard UIPasteboard.general.hasStrings || UIPasteboard.general.hasURLs else { return }
            UIPasteboard.general.detectPatterns(for: [.probableWebURL]) { result in
                let found = (try? result.get())?.contains(.probableWebURL) ?? false
                Task { @MainActor in copiedLink = found }
            }
        }
    }

    private func row(icon: String, text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon).frame(width: 22).foregroundColor(.secondary)
                Text(text).foregroundColor(.primary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 38)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct NoticeBanner: View {
    let text: String
    let dismiss: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle").foregroundColor(.secondary)
            Text(text).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) { Image(systemName: "xmark").font(.footnote) }.buttonStyle(.plain)
        }
        .padding(12)
        .glass(RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal, 12)
    }
}

/** Home, Work and the parked car at the top of the search panel. */
struct Shortcuts: View {
    @ObservedObject var model: AppModel
    @ObservedObject var settings = AppSettings.shared
    let done: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            PlaceTile(model: model, icon: "house.fill", color: Vela.accent, title: "Dom", place: settings.home) {
                done()
                model.picking = .home
            } go: { done() }
            PlaceTile(model: model, icon: "briefcase.fill", color: Color(hex: 0x8B5CF6), title: "Praca", place: settings.work) {
                done()
                model.picking = .work
            } go: { done() }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

struct PlaceTile: View {
    @ObservedObject var model: AppModel
    let icon: String
    let color: Color
    let title: String
    let place: Place?
    let unset: () -> Void
    var go: () -> Void = {}
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let subtitle: String = {
            guard let p = place else { return "Stuknij, aby ustawić" }
            let usual = TripExtras.usual(id: p.id)
            let dist = model.userLatLng.map { Fmt.distance($0.distance(to: p.location)) }
            return [dist, usual].compactMap { $0 }.joined(separator: " · ")
        }()
        Button {
            if let p = place { go(); model.openDirections(to: p) } else { unset() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(place == nil ? Color.gray : color))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 15, weight: .bold)).lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium)).foregroundColor(Vela.muted(scheme)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 74)
            .glass(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .foregroundColor(.primary)
        .contextMenu {
            if place != nil, title == "Dom" || title == "Praca" {
                Button { model.picking = title == "Dom" ? .home : .work } label: { Label("Zmień", systemImage: "pencil") }
            }
        }
        .accessibilityLabel(place == nil ? "\(title), not set" : "Go to \(title)")
    }
}

/** Red-and-gray needle pointing north, like Vela's compass. */
struct CompassNeedle: View {
    var body: some View {
        ZStack {
            Triangle().fill(Color(hex: 0xEA4335)).frame(width: 10, height: 14).offset(y: -7)
            Triangle().fill(Color.secondary).frame(width: 10, height: 14).rotationEffect(.degrees(180)).offset(y: 7)
        }
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/** A quiet connection hint; GPS permission is handled only when the user taps the location control. */
struct StatusCards: View {
    @ObservedObject private var net = Connectivity.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if !net.online {
            card(icon: "wifi.slash", color: Color(hex: 0xF59E0B), title: "No internet connection",
                 detail: "Search, routes and live traffic need one. The map you've already seen still works.", button: nil) {}
        }
    }

    private func card(icon: String, color: Color, title: String, detail: String, button: String?, action: @escaping () -> Void) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 20, weight: .bold)).foregroundColor(.white)
                .frame(width: 44, height: 44).background(Circle().fill(color))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 18, weight: .bold))
                Text(detail).font(.system(size: 15)).foregroundColor(Vela.muted(scheme)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if let button {
                Button(action: action) {
                    Text(button).font(.system(size: 17, weight: .bold)).foregroundColor(Vela.onAccent(scheme))
                        .padding(.horizontal, 16).frame(height: 44).background(Capsule().fill(Vela.accentColor(scheme)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .glass(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
    }
}
