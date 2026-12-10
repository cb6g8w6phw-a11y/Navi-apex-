import SwiftUI

struct FuelSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = ""
    @State private var isSaved: Bool
    @State private var message: String?
    @State private var errorMessage: String?
    @AppStorage("NaviApex.preferredFuelKind") private var preferredFuelRawValue = FuelKind.diesel.rawValue
    @AppStorage("NaviApex.mapFuelStationLimit") private var mapFuelStationLimit = 5
    private let keyStore = FuelAPIKeyStore()

    init() { _isSaved = State(initialValue: FuelAPIKeyStore().hasKey) }

    var body: some View {
        NavigationStack {
            ZStack {
                ApexGlassBackdrop()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        intro
                        preferredFuelSection
                        keySection
                        statusSection
                        informationSection
                        versionSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("Ustawienia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Gotowe") { dismiss() }
                        .foregroundStyle(ApexGlassPalette.accent)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .alert("Klucz zapisany", isPresented: Binding(
                get: { message != nil }, set: { if !$0 { message = nil } }
            )) {
                Button("OK", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .alert("Nie udało się wykonać operacji", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
        .tint(ApexGlassPalette.accent)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("CENTRUM KONTROLI")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(2.1)
                .foregroundStyle(ApexGlassPalette.accent)
            Text("Ustawienia paliwa")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Zarządzaj połączeniem z danymi cen paliw.")
                .font(.system(size: 13))
                .foregroundStyle(ApexGlassPalette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7)
    }

    private var preferredFuelSection: some View {
        ApexGlassCard {
            VStack(alignment: .leading, spacing: 13) {
                sectionHeading("Paliwo na mapie", subtitle: "Wybierz cenę wyświetlaną przy stacjach", symbol: "fuelpump.fill")
                Picker("Rodzaj paliwa", selection: $preferredFuelRawValue) {
                    Text("Diesel").tag(FuelKind.diesel.rawValue)
                    Text("Super E5").tag(FuelKind.e5.rawValue)
                    Text("Super E10").tag(FuelKind.e10.rawValue)
                }
                .pickerStyle(.segmented)
                .tint(ApexGlassPalette.accent)
                Text("Na mapie pokażemy cenę wybranego paliwa. Stacje bez tej ceny nie będą oznaczane.")
                    .font(.system(size: 11))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Rectangle().fill(.white.opacity(0.09)).frame(height: 1)
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Liczba stacji na mapie")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("Pokazuj najtańsze stacje")
                            .font(.system(size: 10))
                            .foregroundStyle(ApexGlassPalette.textSecondary)
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        ForEach([3, 5, 10], id: \.self) { count in
                            Button {
                                mapFuelStationLimit = count
                            } label: {
                                Text("\(count)")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundStyle(mapFuelStationLimit == count ? Color.black : ApexGlassPalette.textSecondary)
                                    .frame(width: 27, height: 23)
                                    .background {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(mapFuelStationLimit == count ? ApexGlassPalette.accent : Color.white.opacity(0.055))
                                    }
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .stroke(.white.opacity(mapFuelStationLimit == count ? 0.22 : 0.09), lineWidth: 0.7)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Pokaż najtańsze \(count) stacje")
                            .accessibilityAddTraits(mapFuelStationLimit == count ? .isSelected : [])
                        }
                    }
                }
            }
        }
    }

    private var keySection: some View {
        ApexGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionHeading("Klucz API", subtitle: "Tankerkönig", symbol: "key.horizontal.fill")
                SecureField("Wklej osobisty klucz API", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .font(.system(size: 14, weight: .medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.white.opacity(0.12), lineWidth: 1))

                Button(action: saveKey) {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                        Text("Zapisz bezpiecznie")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.9))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            colors: [ApexGlassPalette.accentSoft, ApexGlassPalette.accent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)

                Text("Klucz pozostaje na tym iPhonie w systemowym Pęku kluczy. Nie trafia do kodu aplikacji ani na GitHuba.")
                    .font(.system(size: 11))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var statusSection: some View {
        ApexGlassCard {
            VStack(alignment: .leading, spacing: 13) {
                sectionHeading("Połączenie", subtitle: "Status zabezpieczenia", symbol: "shield.lefthalf.filled")
                HStack(spacing: 11) {
                    Image(systemName: isSaved ? "checkmark.shield.fill" : "key.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSaved ? .green : ApexGlassPalette.accent)
                        .frame(width: 30, height: 30)
                        .background((isSaved ? Color.green : ApexGlassPalette.accent).opacity(0.13), in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text(isSaved ? "Klucz jest zapisany" : "Brak klucza API")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(isSaved ? "Gotowy do wyszukiwania cen paliw." : "Dodaj klucz, aby pobierać ceny stacji.")
                            .font(.system(size: 11))
                            .foregroundStyle(ApexGlassPalette.textSecondary)
                    }
                    Spacer()
                    if isSaved {
                        Circle().fill(Color.green).frame(width: 7, height: 7)
                    }
                }
                if isSaved {
                    Button(role: .destructive, action: deleteKey) {
                        Label("Usuń zapisany klucz", systemImage: "trash")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.red.opacity(0.9))
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private var informationSection: some View {
        ApexGlassCard {
            VStack(alignment: .leading, spacing: 13) {
                sectionHeading("Informacje", subtitle: "Źródło danych", symbol: "info.circle.fill")
                Text("Ceny pobierane są dopiero po naciśnięciu przycisku wyszukiwania. Usługa ogranicza częstotliwość zapytań, a aktualność cen zależy od danych przekazanych przez stacje.")
                    .font(.system(size: 12))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Link(destination: URL(string: "https://creativecommons.tankerkoenig.de/swagger/")!) {
                    linkRow("Dokumentacja API", symbol: "doc.text")
                }
                Rectangle().fill(.white.opacity(0.09)).frame(height: 1)
                Link(destination: URL(string: "https://onboarding.tankerkoenig.de/geschaeftsbedingungen")!) {
                    linkRow("Warunki korzystania", symbol: "arrow.up.right.square")
                }
            }
        }
    }

    private var versionSection: some View {
        ApexGlassCard {
            VStack(alignment: .leading, spacing: 11) {
                sectionHeading("Navi Apex", subtitle: "Informacje o aplikacji", symbol: "sparkles")
                HStack {
                    Text("Wersja")
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                        .foregroundStyle(ApexGlassPalette.accent)
                }
                .font(.system(size: 12, weight: .medium))
                HStack {
                    Text("Kompilacja")
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—")
                        .foregroundStyle(ApexGlassPalette.textSecondary)
                }
                .font(.system(size: 12, weight: .medium))
                Text("Dane cen paliw: Tankerkönig / MTS-K · CC BY 4.0")
                    .font(.system(size: 10))
                    .foregroundStyle(ApexGlassPalette.textSecondary)
            }
        }
    }

    private func sectionHeading(_ title: String, subtitle: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(ApexGlassPalette.accent)
                .frame(width: 24, height: 24)
                .background(ApexGlassPalette.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                Text(subtitle).font(.system(size: 10)).foregroundStyle(ApexGlassPalette.textSecondary)
            }
            Spacer()
        }
    }

    private func linkRow(_ title: String, symbol: String) -> some View {
        HStack {
            Label(title, systemImage: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ApexGlassPalette.accentSoft)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(ApexGlassPalette.textSecondary)
        }
    }

    private func saveKey() {
        let value = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard UUID(uuidString: value) != nil else {
            errorMessage = "Klucz Tankerkönig powinien mieć format UUID. Sprawdź, czy został skopiowany w całości."
            return
        }
        do {
            try keyStore.save(value)
            apiKey = ""
            isSaved = true
            message = "Klucz został bezpiecznie zapisany na tym iPhonie."
        } catch { errorMessage = error.localizedDescription }
    }

    private func deleteKey() {
        do {
            try keyStore.delete()
            apiKey = ""
            isSaved = false
            message = "Zapisany klucz został usunięty z tego iPhone’a."
        } catch { errorMessage = error.localizedDescription }
    }
}
