# Navi Apex — funkcje do przeniesienia ze starej aplikacji

Ten dokument jest listą wymagań i funkcji do zachowania podczas budowy nowej, natywnej Navi Apex na iPhone'a. Został przygotowany na podstawie modułów i ustawień starej gałęzi `main` oraz wcześniejszych wymagań użytkownika.

**Ważne:** obecność funkcji w starym kodzie nie oznacza, że działała bez błędów ani że jest już wdrożona w nowej aplikacji. Każdy moduł trzeba odtworzyć, sprawdzić źródło danych i przetestować. To jest backlog funkcjonalny, nie deklaracja gotowości.

## P0 — nawigacja samochodowa i bezpieczeństwo jazdy

- Nawigacja zakręt po zakręcie z polskim lektorem.
- Przeliczanie trasy po zjechaniu z wyznaczonej drogi.
- ETA, pozostały dystans i czas do celu.
- Ograniczenia prędkości, aktualna prędkość i opcjonalne ostrzeżenie o przekroczeniu limitu z konfigurowalnym marginesem km/h.
- Działanie podczas jazdy z wygaszonym ekranem i poprawna obsługa lokalizacji w tle.
- Prowadzenie przez ronda, zjazdy i rozjazdy; czytelne wskazówki pasów ruchu i schemat manewru tam, gdzie dane mapowe na to pozwalają.
- Ostrzeżenia o fotoradarach z odległością, odliczaniem, dźwiękiem i wibracją; osobne ustawienia dla typów kamer.
- Delikatna, cienka linia trasy bez ciężkiego obramowania.
- Stabilne śledzenie samochodu, ręczne przesuwanie mapy, szybki powrót do pozycji i kadrowanie całej trasy.
- Preferencje trasy: unikaj autostrad i dróg płatnych.
- Tryby podróży: samochód, rower i pieszo (jeżeli potwierdzi je nowy silnik routingu).

## P0 — kamery, fotoradary i kontrole

Źródła do rozważenia: dane OpenStreetMap oraz legalnie i stabilnie dostępne źródła zgłoszeń. Każdy typ musi mieć własną kategorię, ikonę, ustawienie widoczności i reguły alertów.

1. Fotoradary stacjonarne.
2. Odcinkowy pomiar prędkości — pokazywać tylko tam, gdzie istnieją wiarygodne dane początku i końca odcinka.
3. Kamery na czerwonym świetle.
4. Kamery łączące kontrolę prędkości i czerwonego światła.
5. Kamery pozorne.
6. Kamery wykrywające używanie telefonu.
7. Kamery kontroli pasa autobusowego.
8. Kamery kontroli pasów bezpieczeństwa.
9. Czytniki tablic rejestracyjnych (ANPR/ALPR).
10. Monitoring drogowy/CCTV — widoczny na mapie, bez komunikatów głosowych, jeśli nie ma potwierdzonego powodu do alertu.
11. Mobilne kontrole prędkości / patrole z mobilnym radarem — jako zgłoszenia, jeśli źródło dostarcza taki typ.

Ustawienia kamer do zachowania:
- osobne przełączniki kategorii;
- ostrzeżenia wizualne, dźwiękowe i haptyczne;
- główne włączenie/wyłączenie ostrzeżeń;
- alert o przekroczeniu limitu i konfigurowalny margines prędkości;
- kierunek obowiązywania kamery, jeśli dane go zawierają — nie ostrzegać kierowcy jadącego w przeciwnym kierunku.

## P0 — zgłoszenia społecznościowe / Waze

Stary projekt miał moduły `Waze.swift`, `WazeLive.swift`, `WazeWeb.swift`, `WazeHistory.swift` i `WazeCameras.swift`. Nowa aplikacja ma zachować funkcjonalny zakres zgłoszeń, ale integrację należy zbudować od nowa i używać wyłącznie źródeł oraz metod zgodnych z ich warunkami. Nie zakładamy, że nieoficjalne endpointy Waze są stabilne lub dozwolone do produkcji.

Kategorie zgłoszeń:
- policja: widoczny patrol, ukryty patrol, mobilna kontrola;
- wypadek / kolizja;
- zagrożenia na drodze: dziura, przeszkoda, uszkodzony pojazd na jezdni lub poboczu, zwierzę, plama oleju, śliska nawierzchnia, awaria sygnalizacji, zablokowany pas;
- pogoda: mgła, grad, zalanie, intensywny śnieg i inne zagrożenia pogodowe;
- roboty drogowe;
- zamknięcia dróg;
- korki i zatory o różnym natężeniu.

Wymagania UX i zachowania:
- zgłoszenia jako płaskie, nowoczesne ikony 2D na mapie, a nie kolorowe kółka;
- po dotknięciu ikony szczegóły: rodzaj, opis, ulica, kierunek, czas zgłoszenia, potwierdzenia i wiarygodność — tylko pola rzeczywiście otrzymane ze źródła;
- alerty na trasie z odległością i krótkim komunikatem głosowym;
- osobne przełączniki kategorii, widoczności na mapie i głosu;
- możliwość utrzymania ostrzeżeń podczas aktywnej jazdy;
- filtr wieku zgłoszenia;
- odświeżanie i cache z ochroną przed nadmiernymi zapytaniami;
- deduplikacja zgłoszeń i łączenie z kamerami z OSM bez podwójnych ikon;
- historia zgłoszeń policyjnych zapisywana lokalnie;
- mapa ciepła zgłoszeń policji oraz wskaźnik ryzyka policji podczas jazdy;
- alerty o samolotach/śmigłowcach policyjnych jako osobny, opcjonalny moduł oparty na wiarygodnych danych ADS-B (stary kod odwoływał się do adsb.lol).

## P0 — moje auto / stan samochodu

To ważny moduł, nie tylko mała ikonka na mapie. Zachować pełny panel „Moje auto” oraz skrót statusu na mapie.

Dane samochodu:
- nazwa/model pojazdu;
- rodzaj napędu/paliwa: diesel, benzyna E5/E10, LPG, hybryda, elektryczny;
- pojemność baku;
- ilość paliwa pozostała w baku;
- średnie spalanie l/100 km;
- aktualny przebieg licznika;
- przebieg automatycznie zwiększany o dystans przejechany podczas aktywnej nawigacji (z możliwością ręcznej korekty).

Stan techniczny i terminy:
- OC/AC — data końca ochrony i odliczanie dni;
- przegląd techniczny/TÜV — data ważności i odliczanie;
- olej silnikowy;
- filtr oleju;
- filtr powietrza;
- filtr paliwa;
- filtr kabinowy;
- klocki hamulcowe;
- rozrząd;
- możliwość dodawania, edycji i usuwania własnych elementów serwisowych;
- dla każdego elementu: interwał kilometrów, opcjonalny interwał miesięcy, data i przebieg ostatniej wymiany;
- pozostałe kilometry/miesiące, pasek zużycia oraz status: OK / wkrótce / po terminie;
- na skrócie mapy pokazywać najpilniejszą rzecz do wykonania.

Strefy środowiskowe:
- ustawienie zielonej plakietki/Umweltplakette;
- uwzględnienie stref Umweltzone w Niemczech przy planowaniu trasy;
- pojazd elektryczny traktowany zgodnie z regułami strefy.

## P0 — paliwo i stacje

- Ceny paliw w Niemczech ze źródła Tankerkönig (wymaga własnego klucza API; warunki i dostępność źródła trzeba ponownie sprawdzić przed wdrożeniem).
- Typ paliwa do filtrowania: Diesel, Super E5, Super E10; dane auta obejmują też LPG, hybrydę i elektryczny napęd.
- Stacje z ceną, nazwą, adresem, odległością i statusem otwarcia, jeśli źródło je dostarcza.
- Wyszukiwanie stacji w okolicy mapy oraz stacji wzdłuż trasy.
- Sortowanie i wybór najtańszych stacji; ustawienie liczby pokazywanych stacji.
- Odświeżanie po czasie lub po istotnym przesunięciu mapy; cache i obsługa błędów.
- Podpowiedź tankowania przy rezerwie; obliczać sensowność tankowania z ilości paliwa, pojemności baku i spalania.
- Wskazywać tańszą stację na trasie, gdy ma to rzeczywiste znaczenie; nie zasypywać kierowcy kartami.
- Gdy nie ma ceny, można pokazać samą stację z danych mapowych, wyraźnie bez sugerowania, że cena jest znana.

## P1 — mapa, pogoda i miejsca

- Pogoda na mapie: temperatura, warunki, odczuwalna temperatura, wilgotność, wiatr i porywy, opady, prognoza godzinowa, wschód i zachód słońca.
- Radar opadów DWD jako osobna warstwa, jeśli dostępne źródło działa i pozwala na takie użycie.
- Widok satelitarny.
- Cieniowanie terenu.
- Linie transportu publicznego/kolei.
- Ruch drogowy, jeśli będzie dostępne odpowiednie źródło.
- Dom, praca, ulubione i ostatnie miejsca.
- Zapisywanie miejsca parkowania i prowadzenie z powrotem do auta.
- Podgląd kamer drogowych/autostradowych na żywo, jeśli źródło publikuje obrazy.
- Tryb korzystania z danych otwartych bez Google, o ile zapewnimy alternatywę dla wyszukiwania, geokodowania i tras.

## P1 — ustawienia i komfort

- Język aplikacji i lektora: polski, niemiecki, angielski.
- Jednostki automatyczne / kilometry / mile.
- Motyw systemowy, jasny, ciemny i czarny.
- Głos nawigacji, głośność/wyciszenie, haptyka.
- Intensywność i styl animacji.
- Unikanie autostrad i opłat.
- Osobne ustawienia kamer, Waze, pogody, radaru i warstw mapy.
- Zachowanie prywatności: klucze API i dane samochodu przechowywać bezpiecznie; lokalizację wysyłać tylko wtedy, gdy jest to niezbędne i jasno opisane.

## Wymagania wizualne zachowane z poprzednich ustaleń

- Trasa cienka, subtelna, bez grubego obramowania.
- Ikony zdarzeń płaskie, nowoczesne i jednoznaczne: policja, kamera, wypadek, roboty, korek, auto na poboczu i inne typy.
- Mały panel ostrzegawczy u góry z odległością, np. „Fotoradar za 1 km”.
- Mapa ma śledzić pojazd płynnie, ale nie może walczyć z gestami użytkownika.
- Przyciski i panele nie mogą zasłaniać ważnej części mapy ani skakać przy aktualizacji danych.

## Kolejność przenoszenia

1. Nawigacja, GPS, kamera mapy i płynność.
2. Kamery/fotoradary oraz system alertów.
3. Zgłoszenia drogowe i policyjne.
4. Panel „Moje auto” i automatyczny przebieg.
5. Ceny paliw i podpowiedzi tankowania.
6. Pogoda, radar, warstwy mapy, miejsca i pozostałe dodatki.

## Zasada wdrożenia

Każdą funkcję przenosimy jako osobny moduł z testami. Nie kopiujemy bez sprawdzenia starego kodu ani nie zakładamy, że dawne API nadal działa. Priorytetem jest stabilność, płynność i bezpieczeństwo podczas rzeczywistej jazdy.
