import SwiftUI

struct MapScreen: View {
    @StateObject private var location = LocationService()
    @State private var followsUser = true
    @State private var recenterToken = 0
    @State private var reports: [RoadReport] = []
    @State private var selectedReport: RoadReport?
    @State private var activeFuelSheet: FuelSheet?

    private enum FuelSheet: String, Identifiable {
        case stations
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
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 22)
        }
        .background(Color.black)
        .onAppear { location.start() }
        .onDisappear { location.stop() }
        .sheet(item: $activeFuelSheet) { sheet in
            switch sheet {
            case .stations:
                FuelStationsView(locationService: location)
                    .preferredColorScheme(.dark)
            case .settings:
                FuelSettingsView()
                    .preferredColorScheme(.dark)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 13) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text("NAVI")
                        .foregroundStyle(.white)
                    Text("APEX")
                        .foregroundStyle(ApexGlassPalette.accent)
                }
                .font(.system(size: 14, weight: .black, design: .rounded))
                .tracking(2.5)
                Text("Twoja droga. Twoje zasady.")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.68))
            }
            Spacer(minLength: 8)
            ApexGlassIconButton(
                systemName: "fuelpump.fill",
                accessibilityTitle: "Stacje paliw w pobliżu",
                highlighted: true
            ) {
                activeFuelSheet = .stations
            }
            ApexGlassIconButton(
                systemName: "slider.horizontal.3",
                accessibilityTitle: "Ustawienia"
            ) {
                activeFuelSheet = .settings
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 11)
        .background {
            RoundedRectangle(cornerRadius: 25, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 25, style: .continuous)
                        .fill(LinearGradient(
                            colors: [.white.opacity(0.12), .white.opacity(0.025)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 25, style: .continuous)
                        .stroke(.white.opacity(0.24), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.24), radius: 24, y: 10)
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
                    .fill(location.location == nil ? Color.orange.opacity(0.18) : ApexGlassPalette.accent.opacity(0.18))
                    .frame(width: 40, height: 40)
                Image(systemName: location.location == nil ? "location.slash.fill" : "location.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(location.location == nil ? .orange : ApexGlassPalette.accent)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(location.location == nil ? "Łączenie z GPS" : "Pozycja GPS")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                Text(location.location.map { currentLocation in
                    "Dokładność ±\(Int(currentLocation.horizontalAccuracy)) m"
                } ?? locationStatusText)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(location.location == nil ? Color.orange : Color.green)
                    .frame(width: 6, height: 6)
                Text(location.location == nil ? "SZUKAM" : "AKTYWNY")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(location.location == nil ? .orange : .green)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 23, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .fill(LinearGradient(
                            colors: [.white.opacity(0.105), .white.opacity(0.018)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                }
                .overlay(RoundedRectangle(cornerRadius: 23, style: .continuous).stroke(.white.opacity(0.23), lineWidth: 1))
                .shadow(color: .black.opacity(0.26), radius: 22, y: 9)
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
