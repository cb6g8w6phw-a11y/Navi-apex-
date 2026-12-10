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
                bottomControls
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
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("NAVI APEX")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .tracking(2.2)
                Text("Twoja droga. Twoje zasady.")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
            Spacer()
            Button {
                activeFuelSheet = .stations
            } label: {
                Image(systemName: "fuelpump.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stacje paliw w pobliżu")
            .accessibilityHint("Otwiera wyszukiwarkę stacji i cen paliw")

            Button {
                activeFuelSheet = .settings
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ustawienia cen paliw")
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white.opacity(0.13), lineWidth: 1))
    }

    private func reportDetails(_ report: RoadReport) -> some View {
        HStack(spacing: 12) {
            Image(systemName: report.type.symbolName)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Color(uiColor: report.type.markerColor), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(report.type.displayName)
                    .font(.system(size: 14, weight: .bold))
                Text(report.details ?? "Zgłoszenie • \(report.source.displayName) • \(report.updatedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(2)
            }
            Spacer()
            Button {
                selectedReport = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 30, height: 30)
                    .background(.white.opacity(0.12), in: Circle())
            }
            .accessibilityLabel("Zamknij szczegóły zgłoszenia")
        }
        .padding(13)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(.white.opacity(0.13), lineWidth: 1))
    }

    private var bottomControls: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(location.location == nil ? "Łączenie z GPS" : "GPS aktywny")
                    .font(.system(size: 13, weight: .semibold))
                Text(location.location.map { currentLocation in
                    "Dokładność ±\(Int(currentLocation.horizontalAccuracy)) m"
                } ?? locationStatusText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.13), lineWidth: 1))
    }

    private var locationButton: some View {
        Button {
            if location.authorizationStatus == .notDetermined {
                location.requestPermission()
            }
            followsUser = true
            recenterToken += 1
        } label: {
            Image(systemName: "location.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 44, height: 44)
                .background(Color(red: 0.55, green: 0.95, blue: 0.78), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 1))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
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
