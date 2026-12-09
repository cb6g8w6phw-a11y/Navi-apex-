import SwiftUI

struct MapScreen: View {
    @StateObject private var location = LocationService()
    @State private var followsUser = true
    @State private var reports: [RoadReport] = MapScreen.loadSavedReports()
    @State private var selectedReport: RoadReport?
    @State private var isAddingReport = false
    @State private var newReportType: RoadReportType = .hazard
    @State private var newReportDetails = ""

    var body: some View {
        ZStack {
            MapLibreView(
                location: location.location,
                followsUser: followsUser,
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
                bottomControls
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 22)
        }
        .background(Color.black)
        .onAppear { location.start() }
        .onDisappear { location.stop() }
        .sheet(isPresented: $isAddingReport) {
            addReportSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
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
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 46, height: 46)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
                .accessibilityLabel("Szukaj")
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
                Text(location.location.map {
                    "Dokładność ±\(Int($0.horizontalAccuracy)) m"
                } ?? locationStatusText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
            Button {
                newReportType = .hazard
                newReportDetails = ""
                isAddingReport = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.14), in: Circle())
            }
            .disabled(location.location == nil || location.location!.horizontalAccuracy < 0 || location.location!.horizontalAccuracy > 100)
            .accessibilityLabel("Dodaj zgłoszenie drogowe")
            Button {
                if location.authorizationStatus == .notDetermined {
                    location.requestPermission()
                } else {
                    followsUser = true
                }
            } label: {
                Image(systemName: "location.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 48, height: 48)
                    .background(Color(red: 0.55, green: 0.95, blue: 0.78), in: Circle())
            }
            .accessibilityLabel("Wróć do mojej lokalizacji")
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.13), lineWidth: 1))
    }


    private var addReportSheet: some View {
        NavigationStack {
            Form {
                Section("Rodzaj zgłoszenia") {
                    Picker("Zdarzenie", selection: $newReportType) {
                        ForEach(RoadReportType.allCases) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                }
                Section("Szczegóły (opcjonalnie)") {
                    TextField("Np. przeszkoda na prawym pasie", text: $newReportDetails, axis: .vertical)
                        .lineLimit(2...4)
                }
                Section {
                    Label("Lokalizacja zostanie pobrana z aktualnej pozycji GPS.", systemImage: "location.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Nowe zgłoszenie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { isAddingReport = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Dodaj") { saveNewReport() }
                        .disabled(location.location == nil)
                }
            }
        }
    }

    private func saveNewReport() {
        guard let currentLocation = location.location,
              currentLocation.horizontalAccuracy >= 0,
              currentLocation.horizontalAccuracy <= 100 else { return }

        let report = RoadReport(
            type: newReportType,
            latitude: currentLocation.coordinate.latitude,
            longitude: currentLocation.coordinate.longitude,
            source: .community,
            details: newReportDetails.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : newReportDetails.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        reports.append(report)
        if let data = try? JSONEncoder().encode(reports) {
            UserDefaults.standard.set(data, forKey: "naviApex.roadReports")
        }
        selectedReport = report
        isAddingReport = false
    }

    private static func loadSavedReports() -> [RoadReport] {
        guard let data = UserDefaults.standard.data(forKey: "naviApex.roadReports"),
              let saved = try? JSONDecoder().decode([RoadReport].self, from: data) else {
            return []
        }
        return saved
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
