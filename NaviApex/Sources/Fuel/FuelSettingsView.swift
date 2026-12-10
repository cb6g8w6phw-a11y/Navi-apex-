import SwiftUI

struct FuelSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = ""
    @State private var isSaved: Bool
    @State private var message: String?
    @State private var errorMessage: String?
    private let keyStore = FuelAPIKeyStore()

    init() { _isSaved = State(initialValue: FuelAPIKeyStore().hasKey) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Wklej osobisty klucz API", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                    Button("Zapisz klucz", action: saveKey)
                        .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text("Tankerkönig")
                } footer: {
                    Text("Klucz API jest przechowywany lokalnie w Pęku kluczy iPhone’a. Nie zapisujemy go w kodzie aplikacji ani na GitHubie.")
                }

                Section("Status") {
                    HStack(spacing: 10) {
                        Image(systemName: isSaved ? "checkmark.shield.fill" : "key")
                            .foregroundStyle(isSaved ? .green : .secondary)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(isSaved ? "Klucz zapisany" : "Brak zapisanego klucza")
                                .font(.subheadline.weight(.semibold))
                            Text(isSaved ? "Wartość klucza jest ukryta i zabezpieczona w Pęku kluczy." : "Dodaj swój klucz, aby włączyć pobieranie cen paliw.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if isSaved {
                        Button("Usuń zapisany klucz", role: .destructive, action: deleteKey)
                    }
                }

                Section {
                    Text("Ceny są pobierane na żądanie po naciśnięciu przycisku wyszukiwania. Tankerkönig ogranicza częstotliwość zapytań.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Link("Dokumentacja API Tankerkönig", destination: URL(string: "https://creativecommons.tankerkoenig.de/swagger/")!)
                    Link("Warunki korzystania z API", destination: URL(string: "https://onboarding.tankerkoenig.de/geschaeftsbedingungen")!)
                }

                Section {
                    LabeledContent("Wersja aplikacji", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                    LabeledContent("Numer kompilacji", value: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—")
                    Text("Dane cen paliw: Tankerkönig / MTS-K, licencja CC BY 4.0.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ustawienia paliwa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Gotowe") { dismiss() }
                }
            }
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
        .tint(Color(red: 0.55, green: 0.95, blue: 0.78))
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
