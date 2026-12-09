# Navi Apex — katalog funkcji do przeniesienia ze starej aplikacji

Status: **zakres funkcjonalny zapisany dla nowej, natywnej aplikacji iPhone**  
Wersja docelowa pierwszego pakietu funkcji: **1.1**  
Zasada: to jest lista wymagań i plan wdrożenia. Funkcje nie są uznawane za działające, dopóki nie zostaną zaimplementowane i przetestowane.

## 1. System fotoradarów i zgłoszeń drogowych

### Kamery i kontrole
- Fotoradary stacjonarne.
- Kamery na czerwonym świetle.
- Odcinkowy pomiar prędkości — wyraźne oznaczenie początku i końca odcinka.
- Fotoradary mobilne.
- Zgłoszenia policji / kontroli drogowej.
- Inne typy kamer i kontroli tylko wtedy, gdy źródło danych pozwala je wiarygodnie rozróżnić.

### Zdarzenia społecznościowe
- Wypadek.
- Niebezpieczeństwo na drodze / przeszkoda.
- Roboty drogowe i utrudnienia.
- Inne zgłoszenia dodane przez kierowców, z kategorią, pozycją i czasem zgłoszenia.

### Zachowanie na mapie i alerty
- Czytelne, odróżnialne ikony na mapie; po dotknięciu markera karta pokazuje dokładny typ zdarzenia, szczegóły i wiek zgłoszenia.
- Ostrzeganie głosowe i opcjonalnie wibracją.
- Osobne włączniki kategorii zgłoszeń oraz możliwość wyciszenia głosu.
- Ustawienie wyprzedzenia alertu i tolerancji ostrzeżenia o przekroczeniu prędkości.
- Maksymalny wiek zgłoszenia; stare i niewiarygodne zgłoszenia wygasają.
- Historia zgłoszeń i — jako osobna warstwa — mapa/heatmapa ryzyka kontroli policji.
- Zgłoszenia muszą być oznaczone źródłem i czasem aktualizacji. Nie pokazujemy niepotwierdzonych danych jako pewnych.

## 2. Ceny paliw i stacje

- Integracja z legalnym i aktualnym źródłem cen, do sprawdzenia adapter Tankerkönig / MTS-K.
- Obsługa rodzajów paliwa, m.in. Super E5, E10 i Diesel, zależnie od dostępności danych.
- Lista i mapa stacji z ceną, odległością oraz czasem aktualizacji.
- Sortowanie: najtańsza, najbliższa, najlepsza po drodze.
- Wyszukiwanie stacji w pobliżu i wzdłuż aktywnej trasy.
- Filtr rodzaju paliwa i możliwość wskazania preferowanych stacji.
- Pokazywanie daty/godziny ceny; nieaktualna cena musi być wyraźnie oznaczona.
- Alert o tańszej stacji na trasie — opcjonalny i konfigurowalny.

## 3. Stan samochodu / profil pojazdu

### Dane ustawiane przez użytkownika
- Nazwa pojazdu i profil samochodu.
- Rodzaj paliwa.
- Pojemność baku.
- Aktualny szacowany poziom paliwa / ilość paliwa w baku.
- Średnie spalanie.
- Aktualny przebieg (opcjonalnie).

### Obliczenia i funkcje
- Szacowany zasięg na pozostałym paliwie.
- Szacowany koszt tankowania do pełna na podstawie wybranej stacji i bieżącej ceny.
- Szacunkowy koszt i ilość paliwa potrzebnego na trasę.
- Aktualizacja poziomu paliwa po tankowaniu; historia tankowań może korygować średnie spalanie.
- Ostrzeżenie o niskim poziomie paliwa oraz sugestia stacji na trasie — tylko gdy użytkownik włączy tę funkcję.
- Wyraźne rozróżnienie danych wpisanych ręcznie od danych obliczonych. Bez integracji z autem nie udajemy odczytu z komputera pokładowego.

## 4. Nawigacja i prowadzenie

- Nawigacja samochodowa zakręt po zakręcie z komunikatami głosowymi po polsku.
- Wyciszanie / wznawianie lektora i regulacja głośności komunikatów.
- Ograniczenia prędkości na drodze i czytelne ostrzeżenie o przekroczeniu.
- Preferencje trasy: unikaj autostrad, unikaj dróg płatnych; później także inne opcje, jeśli router je obsłuży.
- Alternatywne warianty trasy, ETA, dystans i przewidywane koszty.
- Wykrywanie zjazdu z trasy i automatyczne przeliczanie bez zapętlania komunikatów.
- Stabilne prowadzenie w tle podczas aktywnej nawigacji.
- Tryby samochód / rower / pieszo tylko w zakresie faktycznie obsługiwanym przez silnik tras.

## 5. Ustawienia i prywatność

- Osobne ustawienia dla kategorii kamer, zdarzeń, dźwięku i wibracji.
- Włączanie/wyłączanie ostrzeżeń o przekroczeniu prędkości oraz ustawienie tolerancji.
- Ustawienie maksymalnego wieku zgłoszeń i widoczności warstw.
- Historia zgłoszeń i możliwość jej wyczyszczenia.
- Kontrola lokalizacji: śledzenie tylko podczas używania funkcji, które go wymagają; zatrzymanie po zakończeniu nawigacji.
- Przejrzysta informacja, skąd pochodzą ceny paliw, zgłoszenia i ograniczenia prędkości.

## 6. Plan realizacji wersji 1.1

Kolejność prac — bez dokładania wszystkiego naraz:

1. **Modele danych i ustawienia** — typy zgłoszeń, profil samochodu, preferencje paliwowe, trwały zapis ustawień.
2. **Warstwa zgłoszeń na mapie** — ikony, klastry, karta szczegółów, wiek i źródło zgłoszenia.
3. **Alerty** — reguły odległości, anty-powtórzenia, głos/wibracja i wyciszenie.
4. **Profil samochodu** — bak, poziom paliwa, spalanie, zasięg i tankowanie.
5. **Ceny paliw** — adapter źródła, świeżość danych, wyszukiwanie w pobliżu i wzdłuż trasy.
6. **Integracja z nawigacją** — alerty na trasie, stacje po drodze i testy wydajności.

## 7. Kryteria jakości

- Moduły Reports, Fuel i Vehicle nie mogą blokować renderowania mapy ani aktualizacji GPS.
- Każde zgłoszenie ma typ, pozycję, czas i źródło.
- Alerty nie powtarzają się bez potrzeby i nie zasłaniają wskazówek nawigacyjnych.
- Ceny paliw pokazują czas aktualizacji i nie są przedstawiane jako aktualne, jeśli są stare.
- Zasięg i koszt paliwa są opisane jako szacunki.
- Brak sieci nie może zawiesić aplikacji; ostatnie dane mogą być pokazane z oznaczeniem ich wieku.
- Każdy etap przechodzi build oraz test na prawdziwym iPhonie.

## 8. Ważne ograniczenia danych

Dane o fotoradarach, policji, ograniczeniach prędkości, ruchu i cenach paliw wymagają osobnych, legalnych i odpowiednio aktualnych źródeł. Sama mapa OSM ani silnik Valhalla nie zapewniają kompletnego, aktualnego systemu Waze. Źródła, licencje, limity i zasady użycia muszą zostać sprawdzone przed wdrożeniem produkcyjnym.
