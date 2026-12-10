import CoreLocation
import SwiftUI

struct RoutePreviewSheet: View {
    let destination: RouteDestination
    let origin: CLLocation?
    let onSelectRoute: (RouteOption?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var selectedMode: RouteTravelMode = .car
    @State private var routes: [RouteOption] = []
    @State private var selectedRouteID: String?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var requestTask: Task<Void, Never>?
    private var selectedRoute: RouteOption? { routes.first { $0.id == selectedRouteID } ?? routes.first }

    var body: some View {
        VStack(spacing: 15) {
            Capsule().fill(.white.opacity(0.25)).frame(width: 38, height: 5).padding(.top, 10)
            HStack(spacing: 12) {
                Image(systemName: "mappin.and.ellipse").font(.system(size: 18, weight: .bold))
                    .foregroundStyle(ApexGlassPalette.accentSoft).frame(width: 42, height: 42)
                    .background(ApexGlassPalette.accent.opacity(0.15), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("Podgląd trasy").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                    Text(destination.title).font(.system(size: 12, weight: .medium)).foregroundStyle(ApexGlassPalette.textSecondary).lineLimit(1)
                }
                Spacer()
                Button { onSelectRoute(nil); dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8)).frame(width: 32, height: 32).background(.white.opacity(0.09), in: Circle())
                }.buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                ForEach(RouteTravelMode.allCases) { mode in
                    Button { selectedMode = mode; loadRoutes() } label: {
                        VStack(spacing: 6) {
                            Image(systemName: mode.symbol).font(.system(size: 17, weight: .semibold))
                            Text(mode.title).font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(selectedMode == mode ? Color.black : Color.white.opacity(0.9))
                        .frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(selectedMode == mode ? ApexGlassPalette.accentSoft : Color.white.opacity(0.07))
                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(.white.opacity(0.15), lineWidth: 1)))
                    }.buttonStyle(.plain)
                }
            }
            Group {
                if isLoading {
                    ProgressView("Wyznaczam trasę…").tint(ApexGlassPalette.accentSoft).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 92)
                } else if let errorMessage {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                        Text(errorMessage).font(.system(size: 12, weight: .medium)).foregroundStyle(ApexGlassPalette.textSecondary).multilineTextAlignment(.center)
                        Button("Spróbuj ponownie") { loadRoutes() }.font(.system(size: 12, weight: .bold)).foregroundStyle(ApexGlassPalette.accentSoft)
                    }.frame(maxWidth: .infinity, minHeight: 92)
                } else {
                    VStack(spacing: 8) {
                        ForEach(routes) { route in
                            Button { selectedRouteID = route.id; onSelectRoute(route) } label: {
                                HStack(spacing: 11) {
                                    Image(systemName: route.id == routes.first?.id ? "bolt.fill" : "arrow.triangle.branch")
                                        .foregroundStyle(ApexGlassPalette.accentSoft).frame(width: 32, height: 32)
                                        .background(ApexGlassPalette.accent.opacity(0.14), in: Circle())
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(route.title).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                        Text("\(route.distanceText)  •  \(route.durationText)").font(.system(size: 11, weight: .medium)).foregroundStyle(ApexGlassPalette.textSecondary)
                                    }
                                    Spacer()
                                    if selectedRouteID == route.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(ApexGlassPalette.accentSoft) }
                                }.padding(10)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(selectedRouteID == route.id ? ApexGlassPalette.accent.opacity(0.14) : Color.white.opacity(0.055))
                                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.white.opacity(0.12), lineWidth: 1)))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }.frame(maxWidth: .infinity)
            Button { if let selectedRoute { onSelectRoute(selectedRoute) }; dismiss() } label: {
                HStack(spacing: 8) { Image(systemName: "map.fill"); Text("Pokaż wybraną trasę") }
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(Color.black.opacity(0.9))
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(ApexGlassPalette.accentSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }.buttonStyle(.plain).disabled(selectedRoute == nil).opacity(selectedRoute == nil ? 0.45 : 1)
        }
        .padding(.horizontal, 18).padding(.bottom, 22)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.ultraThinMaterial)
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(.white.opacity(0.2), lineWidth: 1)))
        .preferredColorScheme(.dark).presentationDetents([.height(420)]).presentationDragIndicator(.hidden)
        .task { loadRoutes() }.onDisappear { requestTask?.cancel() }
    }

    private func loadRoutes() {
        requestTask?.cancel()
        routes = []; selectedRouteID = nil; errorMessage = nil
        guard let origin else { errorMessage = "Brak lokalizacji GPS. Sprawdź uprawnienia lokalizacji."; return }
        isLoading = true
        let mode = selectedMode
        requestTask = Task {
            do {
                let result = try await ValhallaRouteService.calculate(from: origin.coordinate, to: destination.coordinate, mode: mode)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    routes = result; selectedRouteID = result.first?.id; isLoading = false
                    if let first = result.first { onSelectRoute(first) }
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run { isLoading = false; errorMessage = error.localizedDescription }
            }
        }
    }
}
