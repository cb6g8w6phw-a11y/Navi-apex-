import CoreLocation
import SwiftUI

struct RoutePreviewSheet: View {
    let destination: RouteDestination
    let origin: CLLocation?
    let onSelectRoute: (RouteOption?) -> Void
    let onClose: () -> Void

    @State private var selectedMode: RouteTravelMode = .car
    @State private var routes: [RouteOption] = []
    @State private var selectedRouteID: String?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var requestTask: Task<Void, Never>?

    private var selectedRoute: RouteOption? {
        routes.first { $0.id == selectedRouteID } ?? routes.first
    }

    var body: some View {
        VStack(spacing: 13) {
            Capsule()
                .fill(.white.opacity(0.35))
                .frame(width: 38, height: 5)
                .padding(.top, 10)

            HStack(spacing: 12) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(ApexGlassPalette.accentSoft)
                    .frame(width: 42, height: 42)
                    .background(ApexGlassPalette.accent.opacity(0.15), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text("Wyznaczona trasa")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                    Text(destination.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    onSelectRoute(nil)
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.09), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Zamknij podgląd trasy")
            }

            HStack(spacing: 8) {
                ForEach(RouteTravelMode.allCases) { mode in
                    Button {
                        selectedMode = mode
                        loadRoutes()
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: mode.symbol)
                                .font(.system(size: 17, weight: .semibold))
                            Text(mode.title)
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(selectedMode == mode ? Color.black : Color.white.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(selectedMode == mode ? ApexGlassPalette.accentSoft : Color.white.opacity(0.07))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .stroke(.white.opacity(0.15), lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Group {
                if isLoading {
                    ProgressView("Wyznaczam trasę…")
                        .tint(ApexGlassPalette.accentSoft)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 76)
                } else if let errorMessage {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                        Text(errorMessage)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(ApexGlassPalette.textSecondary)
                            .multilineTextAlignment(.center)
                        Button("Spróbuj ponownie") { loadRoutes() }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(ApexGlassPalette.accentSoft)
                    }
                    .frame(maxWidth: .infinity, minHeight: 76)
                } else if routes.isEmpty {
                    Text("Szukam najlepszej drogi…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 76)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 7) {
                            ForEach(routes) { route in
                                Button {
                                    selectedRouteID = route.id
                                } label: {
                                    HStack(spacing: 11) {
                                        Image(systemName: route.id == routes.first?.id ? "bolt.fill" : "arrow.triangle.branch")
                                            .foregroundStyle(ApexGlassPalette.accentSoft)
                                            .frame(width: 32, height: 32)
                                            .background(ApexGlassPalette.accent.opacity(0.14), in: Circle())

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(route.title)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(.white)
                                            Text("\(route.distanceText)  •  \(route.durationText)")
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundStyle(ApexGlassPalette.textSecondary)
                                            if let firstManeuver = route.maneuvers.first {
                                                Text(firstManeuver.instruction)
                                                    .font(.system(size: 10, weight: .medium))
                                                    .foregroundStyle(ApexGlassPalette.textSecondary.opacity(0.9))
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.leading)
                                            }
                                        }

                                        Spacer()

                                        if selectedRouteID == route.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(ApexGlassPalette.accentSoft)
                                        }
                                    }
                                    .padding(9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(selectedRouteID == route.id ? ApexGlassPalette.accent.opacity(0.14) : Color.white.opacity(0.055))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(.white.opacity(0.12), lineWidth: 1)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 132)
                }
            }
            .frame(maxWidth: .infinity)

            Button {
                if let selectedRoute {
                    onSelectRoute(selectedRoute)
                    onClose()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "map.fill")
                    Text("Pokaż trasę na mapie")
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.black.opacity(0.9))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(ApexGlassPalette.accentSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(selectedRoute == nil || isLoading)
            .opacity(selectedRoute == nil || isLoading ? 0.45 : 1)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.12), .white.opacity(0.025), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(.white.opacity(0.22), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.32), radius: 24, y: 10)
        )
        .preferredColorScheme(.dark)
        .task {
            RouteDiagnostics.log("PODGLĄD: ekran trasy wyświetlony")
            loadRoutes()
        }
        .onDisappear {
            RouteDiagnostics.log("PODGLĄD: ekran trasy zamknięty")
            requestTask?.cancel()
        }
    }

    private func loadRoutes() {
        RouteDiagnostics.log("TRASA: rozpoczęcie obliczania; tryb: \(selectedMode)")
        requestTask?.cancel()
        routes = []
        selectedRouteID = nil
        errorMessage = nil

        guard let origin else {
            RouteDiagnostics.log("TRASA: przerwano — brak lokalizacji GPS")
            errorMessage = "Brak lokalizacji GPS. Sprawdź uprawnienia lokalizacji."
            return
        }

        isLoading = true
        RouteDiagnostics.log("TRASA: wysyłanie zapytania do silnika tras")
        let mode = selectedMode
        requestTask = Task {
            do {
                let result = try await ValhallaRouteService.calculate(
                    from: origin.coordinate,
                    to: destination.coordinate,
                    mode: mode
                )
                guard !Task.isCancelled else { return }
                RouteDiagnostics.log("TRASA: silnik zwrócił \(result.count) wariantów")
                await MainActor.run {
                    routes = result
                    selectedRouteID = result.first?.id
                    isLoading = false
                    RouteDiagnostics.log("TRASA: podgląd gotowy; punktów pierwszej trasy: \(result.first?.coordinates.count ?? 0)")
                }
            } catch {
                guard !Task.isCancelled else { return }
                RouteDiagnostics.log("TRASA: BŁĄD — \(error.localizedDescription)")
                await MainActor.run {
                    isLoading = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
