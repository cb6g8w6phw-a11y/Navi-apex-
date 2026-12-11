import SwiftUI

struct RoutingSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = ""
    @State private var isSaved: Bool
    @State private var tomTomApiKey = ""
    @State private var isTomTomSaved: Bool
    @State private var message: String?
    @State private var errorMessage: String?
    private let keyStore = RoutingAPIKeyStore()
    private let tomTomKeyStore = TomTomAPIKeyStore()

    init() {
        _isSaved = State(initialValue: RoutingAPIKeyStore().hasKey)
        _isTomTomSaved = State(initialValue: TomTomAPIKeyStore().hasKey)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ApexGlassBackdrop()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("NAWIGACJA ONLINE")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(2.1)
                                .foregroundStyle(ApexGlassPalette.accent)
                            Text("Silnik tras")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("OpenRouteService wyznacza trasy samochodowe i instrukcje po polsku. Darmowy plan ma limity zapytań.")
                                .font(.system(size: 13))
                                .foregroundStyle(ApexGlassPalette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        ApexGlassCard {
                            VStack(alignment: .leading, spacing: 13) {
                                HStack(spacing: 10) {
                                    Image(systemName: "key.horizontal.fill")
                                        .foregroundStyle(ApexGlassPalette.accentSoft)
                                    Text("Darmowy klucz API")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                Link(destination: URL(string: "https://account.heigit.org/")!) {
                                    HStack {
                                        Image(systemName: "person.badge.key.fill")
                                        Text("Utwórz darmowe konto HeiGIT")
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(ApexGlassPalette.accentSoft)
                                    .padding(13)
                                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
                                }
                                Text("Po rejestracji otwórz panel API Keys, utwórz klucz do OpenRouteService i wklej go poniżej.")
                                    .font(.system(size: 11))
                                    .foregroundStyle(ApexGlassPalette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                SecureField("Wklej klucz API", text: $apiKey)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .keyboardType(.asciiCapable)
                                    .font(.system(size: 13, weight: .medium))
                                    .padding(14)
                                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
                                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(.white.opacity(0.12), lineWidth: 1))
                                Button(action: saveKey) {
                                    Label("Zapisz klucz na iPhonie", systemImage: "lock.fill")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Color.black.opacity(0.9))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(ApexGlassPalette.accentSoft, in: RoundedRectangle(cornerRadius: 14))
                                }
                                .buttonStyle(.plain)
                                .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .opacity(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
                                if isSaved {
                                    Button(role: .destructive, action: deleteKey) {
                                        Label("Usuń zapisany klucz", systemImage: "trash")
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                                    .tint(.red)
                                }
                            }
                        }

                        ApexGlassCard {
                            VStack(alignment: .leading, spacing: 13) {
                                HStack(spacing: 10) {
                                    Image(systemName: "car.side.fill")
                                        .foregroundStyle(ApexGlassPalette.accentSoft)
                                    Text("TomTom — ruch drogowy")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                Text("Klucz TomTom będzie używany do pobierania aktualnych korków, wypadków, robót drogowych i innych utrudnień. Wklej go tutaj — nie wysyłaj go w czacie.")
                                    .font(.system(size: 11))
                                    .foregroundStyle(ApexGlassPalette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Link(destination: URL(string: "https://developer.tomtom.com/")!) {
                                    HStack {
                                        Image(systemName: "globe")
                                        Text("Panel TomTom Developer")
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(ApexGlassPalette.accentSoft)
                                    .padding(13)
                                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
                                }
                                SecureField("Wklej klucz TomTom API", text: $tomTomApiKey)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .keyboardType(.asciiCapable)
                                    .font(.system(size: 13, weight: .medium))
                                    .padding(14)
                                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
                                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(.white.opacity(0.12), lineWidth: 1))
                                Button(action: saveTomTomKey) {
                                    Label("Zapisz klucz TomTom na iPhonie", systemImage: "lock.fill")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Color.black.opacity(0.9))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(ApexGlassPalette.accentSoft, in: RoundedRectangle(cornerRadius: 14))
                                }
                                .buttonStyle(.plain)
                                .disabled(tomTomApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .opacity(tomTomApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
                                if isTomTomSaved {
                                    Button(role: .destructive, action: deleteTomTomKey) {
                                        Label("Usuń klucz TomTom", systemImage: "trash")
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                                    .tint(.red)
                                }
                                Label(isTomTomSaved ? "Klucz TomTom zapisany" : "Brak klucza TomTom", systemImage: isTomTomSaved ? "checkmark.shield.fill" : "info.circle.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(isTomTomSaved ? .green : ApexGlassPalette.textSecondary)
                                Text("Klucz jest przechowywany lokalnie w systemowym Pęku kluczy i nie trafia do kodu aplikacji. Sam zapis klucza przygotowuje integrację — pobieranie zdarzeń TomTom podłączymy w następnym kroku.")
                                    .font(.system(size: 10))
                                    .foregroundStyle(ApexGlassPalette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        ApexGlassCard {
                            VStack(alignment: .leading, spacing: 9) {
                                Label(isSaved ? "Klucz zapisany" : "Tryb tymczasowy", systemImage: isSaved ? "checkmark.shield.fill" : "info.circle.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(isSaved ? .green : ApexGlassPalette.accentSoft)
                                Text(isSaved
                                     ? "Trasy samochodowe będą wyznaczane przez OpenRouteService. Klucz jest przechowywany lokalnie w systemowym Pęku kluczy."
                                     : "Do czasu dodania klucza aplikacja nadal korzysta z obecnego publicznego serwera Valhalla. Po zapisaniu klucza przełączy się na OpenRouteService.")
                                    .font(.system(size: 11))
                                    .foregroundStyle(ApexGlassPalette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Nawigacja online")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Gotowe") { dismiss() }
                        .foregroundStyle(ApexGlassPalette.accent)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .alert("Klucz zapisany", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .alert("Nie udało się zapisać klucza", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
        .tint(ApexGlassPalette.accent)
    }

    private func saveKey() {
        do {
            try keyStore.save(apiKey)
            apiKey = ""
            isSaved = true
            message = "Klucz został zapisany bezpiecznie na tym iPhonie."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteKey() {
        do {
            try keyStore.delete()
            isSaved = false
            message = "Klucz został usunięty. Aplikacja wróci do tymczasowego serwera Valhalla."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveTomTomKey() {
        do {
            try tomTomKeyStore.save(tomTomApiKey)
            tomTomApiKey = ""
            isTomTomSaved = true
            message = "Klucz TomTom został bezpiecznie zapisany na tym iPhonie."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteTomTomKey() {
        do {
            try tomTomKeyStore.delete()
            isTomTomSaved = false
            message = "Klucz TomTom został usunięty z Pęku kluczy."
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
