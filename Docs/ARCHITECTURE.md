# Navi Apex — architektura natywnej aplikacji iOS

Status: **proponowana architektura / fundament projektu**  
Platforma: **iPhone, natywne iOS**  
Zasada: własna logika nawigacji i własny interfejs; sprawdzone biblioteki wykorzystujemy jako komponenty, nie jako gotową aplikację.

## 1. Decyzje architektoniczne

| Obszar | Wybór | Odpowiedzialność |
|---|---|---|
| Aplikacja | Swift 6 toolchain (Swift 5 language mode for the initial compatibility baseline), SwiftUI | Ekrany, stan aplikacji, nawigacja po ekranach |
| Renderowanie mapy | MapLibre Native for iOS | Mapa wektorowa, style, warstwy, kamera, symbole |
| Dane geograficzne | OpenStreetMap + dostawca kafli/wektorów | Drogi, ulice, miejsca; wymagane atrybucje i zgodność z licencjami |
| Wyznaczanie tras | Valhalla za własnym API | Trasy samochodowe, piesze i rowerowe, manewry, warianty |
| Lokalizacja | Core Location | GPS, kurs, dokładność, aktualizacje podczas aktywnej nawigacji |
| Prowadzenie | Własny NavigationCore | Dopasowanie do trasy, postęp, wykrywanie manewrów, zjazd z trasy, rerouting |
| Głos | AVSpeechSynthesizer za interfejsem SpeechOutput | Polskie komunikaty, kolejka, priorytety, wyciszanie |
| Dane lokalne | SwiftData | Ulubione, ostatnie cele, ustawienia, cache zgłoszeń |
| Backend | Własne API (technologia do wyboru po prototypie) | Proxy do routingu, zgłoszenia, synchronizacja, ceny paliw |

## 2. Granice modułów

- **AppShell** — uruchomienie aplikacji, cykl życia, konfiguracja zależności.
- **MapFeature** — widok mapy i adapter MapLibre. Nie zawiera logiki nawigacji.
- **LocationService** — pojedyncze źródło aktualnej lokalizacji i jakości GPS.
- **Routing** — modele domenowe oraz protokół `RouteProvider`; implementacja `ValhallaRouteProvider` komunikuje się z API.
- **NavigationCore** — niezależny od UI silnik sesji nawigacyjnej.
- **Guidance** — przygotowanie komunikatów i obsługa mowy.
- **Reports** — zgłoszenia policji, fotoradarów, wypadków i zagrożeń.
- **Fuel** — ceny paliw, typ paliwa, stacje i stacje na trasie.
- **Places** — wyszukiwanie i szczegóły miejsc.
- **Persistence** — SwiftData i cache.
- **DesignSystem** — kolory, typografia, komponenty i animacje Navi Apex.

Moduły komunikują się przez protokoły i typy domenowe. Widoki SwiftUI nie wykonują zapytań sieciowych ani nie liczą postępu na trasie.

## 3. Przepływ danych podczas jazdy

1. Core Location dostarcza próbkę lokalizacji wraz z dokładnością, kursem i prędkością.
2. LocationService filtruje ewidentnie błędne próbki i publikuje stan lokalizacji.
3. NavigationCore dopasowuje pozycję do geometrii aktywnej trasy i oblicza postęp.
4. Guidance sprawdza następny manewr, odległość i reguły anty-powtórzeń.
5. MapFeature otrzymuje gotowy stan kamery, pozycję i geometrię trasy do narysowania.
6. Gdy kierowca opuści trasę, NavigationCore zleca nową trasę przez RouteProvider.
7. UI tylko prezentuje stan — nie steruje obliczeniami w pętli renderowania.

## 4. Zasady wydajności i niezawodności

- Brak ciężkich obliczeń, parsowania JSON i operacji dyskowych na głównym wątku.
- Aktualizacje GPS, routingu i renderowania mają osobne granice odpowiedzialności.
- Ograniczamy częstotliwość aktualizacji UI; nie przebudowujemy całego ekranu przy każdej próbce GPS.
- Kamera mapy używa interpolacji i histerezy, aby nie drgała przy małych zmianach kursu.
- Rerouting ma debounce, próg odchylenia i ochronę przed wielokrotnym równoległym żądaniem.
- Cache ostatniej trasy i ostatnich danych mapy; błędy sieci nie mogą zawieszać sesji.
- Aktywna nawigacja może wymagać background location. Włączamy je wyłącznie dla świadomie rozpoczętej sesji i zgodnie z zasadami iOS.
- Telemetria diagnostyczna mierzy opóźnienia GPS → NavigationCore → UI, liczbę reroutingów i błędy bez zapisywania zbędnych danych lokalizacyjnych.

## 5. Dane mapowe, ruch i licencje

MapLibre jest rendererem, nie dostawcą danych mapy ani silnikiem tras. OSM jest źródłem danych mapowych, a kafle/wektory i geokodowanie muszą pochodzić z wybranego dostawcy lub naszej infrastruktury. Nie używamy publicznych serwerów kafli OSM jako produkcyjnego backendu aplikacji.

Valhalla jest silnikiem routingu, ale nie dostarcza automatycznie wiarygodnych danych o korkach, zamknięciach dróg ani zgłoszeń społeczności. Te źródła będą osobnymi adapterami i zostaną dodane po stabilnym prototypie nawigacji.

Przed publikacją sprawdzamy atrybucję OpenStreetMap, licencje danych i warunki każdego dostawcy kafli, geokodowania, ruchu oraz paliwa.

## 6. Etapy realizacji

### Etap 0 — fundament (teraz)
- Uporządkować natywny projekt i target iPhone.
- Dodać MapLibre przez Swift Package Manager.
- Zbudować ekran mapy bez nawigacji: mapa, kamera, gesty, kontrola stanu.
- Dodać LocationService z jawnymi stanami uprawnień i dokładności.
- Dodać testy jednostkowe dla modeli lokalizacji i testy integracyjne adaptera mapy.

### Etap 1 — trasa
- RouteProvider + klient API Valhalla.
- Podgląd trasy, warianty i preferencje: unikaj autostrad / opłat.
- Rysowanie geometrii trasy i dopasowanie kamery.

### Etap 2 — aktywna nawigacja
- NavigationCore, postęp, wykrywanie manewrów i zjazdu z trasy.
- Rerouting z ochroną przed fałszywymi alarmami.
- Komunikaty głosowe po polsku i tryb pracy z wygaszonym ekranem.

### Etap 3 — dane własne
- Zgłoszenia i kamery.
- Ceny paliw i stacje na trasie.
- Ruch drogowy, jeśli pozyskamy odpowiednie, legalne źródło danych.

## 7. Kryteria akceptacji fundamentu

- Mapa płynnie reaguje na przesuwanie, zoom i obrót.
- Brak blokowania głównego wątku podczas pobierania lub aktualizacji lokalizacji.
- Brak wyskakujących w kółko komunikatów o GPS; stan uprawnień prezentowany tylko wtedy, gdy jest to potrzebne.
- Utrata sieci nie powoduje zamknięcia aplikacji ani zawieszenia mapy.
- Brak aktywnego śledzenia lokalizacji po zakończeniu sesji nawigacyjnej.
- Logika lokalizacji jest testowalna na symulowanych śladach GPS.

## 8. Otwarte decyzje przed wdrożeniem produkcyjnym

- Dostawca kafli/wektorów i geokodowania (koszt, limity, offline, licencja).
- Hosting Valhalla i aktualizacja grafu drogowego.
- Źródło danych o ruchu i zdarzeniach drogowych.
- Zakres map offline i sposób pobierania regionów.
- Minimalna wspierana wersja iOS po pierwszym prototypie.

## 9. Ważne ograniczenie

To jest architektura i plan techniczny, nie deklaracja, że nawigacja już działa. Każdy etap musi przejść build na urządzenie i testy jazdy w rzeczywistych warunkach, zanim uznamy go za gotowy.
