import SwiftUI

struct FuelSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = ""
    @State private var isSaved: Bool
    @State private var message: String?
    @State private var errorMessage: String?

    private let keyStore = FuelAPIKeyStore()

    init() {
        _isSaved = State(initialValue: FuelAPIKeyStore().hasKey)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Wklej osobisty klucz API", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)

                    Button("Zapisz klucz") {
                        saveKey()
                    }
                    .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text("Tankerkönig")
                } footer: {
                    Text("Klucz API jest przechowywany lokalnie w Pęku kluczy iPhone’a. Nie zapisujemy go w kodzie aplikacji ani na GitHubie.")
                }

                Section {
                    HStack(spacing: 10) {
                        Image(systemName: isSaved ? "checkmark.shield.fill" : "key")
                            .foregroundStyle(isSaved ? .green : .secondary)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(isSaved ? "Klucz zapisany" : "Brak zapisanego klucza")
                                .font(.subheadline.weight(.semibold))
                            Text(isSaved ? "Wartość klucza jest ukryta i zabezpieczona w Pęku kluczy." : "Dodaj swój klucz, aby później włączyć pobieranie cen paliw.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if isSaved {
                        Button("Usuń zapisany klucz", role: .destructive) {
                            deleteKey()
                        }
                    }
                } header: {
                    Text("Status")
                }

                Section {
                    Text("Ceny paliw będą pobierane bezpośrednio z Tankerkönig po uruchomieniu wyszukiwania stacji. Ten ekran na razie odpowiada wyłącznie za bezpieczne zapisanie klucza.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Link("Informacje o API Tankerkönig", destination: URL(string: "https://creativecommons.tankerkoenig.de/swagger/")!)
                }
            }
            .navigationTitle("Ceny paliw")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Gotowe") { dismiss() }
                }
            }
            .alert("Klucz zapisany", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("OK", role: .cancel) { message = nil }
            } message: {
                Text(message ?? "")
            }
            .alert("Nie udało się wykonać operacji", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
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
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteKey() {
        do {
            try keyStore.delete()
            apiKey = ""
            isSaved = false
            message = "Zapisany klucz został usunięty z tego iPhone’a."
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
