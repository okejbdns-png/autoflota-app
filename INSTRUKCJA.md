# AutoFlota 2.1 — instrukcja

## 0. Najpierw: zabezpiecz bazę (2 minuty, aplikacja działa dalej)

Mail z Firebase dotyczy reguł testowych, które wygasają po 30 dniach. Zastąp je regułami bez daty wygaśnięcia, które dopuszczają wyłącznie Twoją rodzinę. Dane zostają nietknięte, a obecna aplikacja działa bez zmian.

1. Otwórz <https://console.firebase.google.com> → projekt → **Kompilacja → Firestore Database → zakładka Reguły**.
2. Usuń całą zawartość edytora i wklej treść pliku `firestore.rules` z tej paczki.
3. Zamień **dwa razy** napis `TWOJ_KLUCZ_RODZINY` na swój klucz rodziny (zostaw apostrofy). To dokładnie ta sama linijka, która jest w pliku `family_key.txt` w Twoim dotychczasowym repozytorium.
4. Kliknij **Opublikuj**.
5. Otwórz dotychczasową aplikację i dodaj lub zmień cokolwiek. Brak czerwonej karty „Problem z synchronizacją” oznacza, że wszystko działa. Jeśli jest czerwona, w kluczu w regułach jest literówka (porównaj znak po znaku).

Te reguły nie wygasają, nie pozwalają nikomu przeglądać bazy bez znajomości klucza i nie dopuszczają zapisów poza pięcioma kolekcjami aplikacji.

## 1. Co nowego w wersji 2.1

- **Klucz rodziny nie jest już wbudowany w aplikację ani trzymany na GitHubie.** Wpisujesz go raz na każdym telefonie (wklejasz). Dzięki temu sam plik APK nie jest tajny i można go bezpiecznie publikować.
- **Aktualizacje w aplikacji:** po wydaniu nowej wersji telefony pokażą baner „Dostępna nowa wersja” i zaktualizują się jednym dotknięciem, bez odinstalowywania i bez przesyłania plików.
- **Stały podpis aplikacji:** Android pozwala dzięki niemu instalować nowe wersje „na wierzch”, a obcy plik nie zaktualizuje Twojej aplikacji.
- **Kopia zapasowa danych** w Ustawieniach (tekst JSON do schowka i przywracanie), niezależna od Firebase.
- **Zmiana klucza rodziny** z przeniesieniem danych (np. po zgubieniu telefonu) oraz odłączanie telefonu.
- Wyłączone kopie danych aplikacji do chmury Androida i ruch nieszyfrowany.
- **Marka i numer części są wyraźnie rozdzielone:** marka w kolorowej plakietce, numer osobno czcionką o stałej szerokości.
- **Filtr części po aucie i po kategorii jednocześnie** (też w historii serwisów), np. „to auto + tylko filtr oleju”.
- **Powiadomienia codziennie w ostatnim tygodniu** oraz wybór dowolnych dni (7, 6, 5, 4, 3, 2, 1, w dniu terminu, a także 10, 14, 21, 30, 60).
- **Duży alert na ekranie** z przyciskami „OK” i „Przypomnij później” (tego samego dnia o wybranej godzinie, domyślnie 18:00), także nad ekranem blokady. Można go wyłączyć i zostawić same powiadomienia. Ustawienia są osobne na każdym telefonie.
- **Szacowany przebieg:** aplikacja liczy bieżący przebieg z ostatniego odczytu i średniego rocznego przebiegu (wpisanego przez Ciebie, wyliczonego z historii albo z rocznika). Na tej podstawie liczą się też terminy serwisów po kilometrach.
- Cały wygląd i wszystkie funkcje z poprzedniej wersji zostają bez zmian.

## 2. Przejście na wersję 2.1 (jednorazowo, ok. 30 minut)

Zrób to w **nowym** repozytorium. Dotychczasowe zostaw na razie, a po zakończeniu przejścia usuń (zawiera Twój klucz i plik Firebase).

1. **Nowe repozytorium.** Na <https://github.com> wybierz *New repository*, nazwij je np. `autoflota-app` i zaznacz **Public**. Publiczne jest potrzebne, żeby telefony mogły pobierać aktualizacje. Nie ma w nim żadnych sekretów.
2. **Wgraj pliki.** Rozpakuj ZIP i wgraj całą zawartość (łącznie z folderem `.github`) przez *uploading an existing file*. **Nie wgrywaj** `google-services.json`. Jeśli folder `.github` się nie wgrał, utwórz plik `.github/workflows/build.yml` i wklej do niego zawartość `KOPIA_build.yml`.
3. **Dodaj dwa sekrety:** w repozytorium *Settings → Secrets and variables → Actions → New repository secret*:
   - `GOOGLE_SERVICES_JSON`: otwórz plik `google-services.json` (z konsoli Firebase: *Ustawienia projektu → Twoje aplikacje → pobierz*, albo ze starego repozytorium) w Notatniku i wklej **całą** zawartość.
   - `SIGNING_PASSPHRASE`: dowolne hasło, **min. 20 znaków**, najlepiej losowe. Zapisz je w bezpiecznym miejscu i **nigdy nie zmieniaj**. Szyfruje ono klucz podpisu aplikacji.
4. **Uruchom budowę:** zakładka *Actions → Zbuduj i wydaj aplikację → Run workflow*. Trwa kilkanaście minut. Przy pierwszym uruchomieniu powstanie stały klucz podpisu zapisany **zaszyfrowany** w folderze `signing` (nie usuwaj go).
5. **Pobierz aplikację:** na stronie repozytorium po prawej, w *Releases*, otwórz wydanie i pobierz **`AutoFlota.apk`**. Zachowaj kopię tego pliku.

Jeśli budowa kończy się czerwonym ✗, wklej mi ostatnie linie logu z kroku, który zawiódł.

## 3. Co z Twoimi danymi?

**Niczego nie przepisujesz i nie przenosisz.** Wszystkie auta, części, serwisy i tankowania leżą w chmurze Firebase pod Twoim kluczem rodziny. Nowa wersja nie zmienia ich formatu, tylko dodaje opcjonalne pola (roczny przebieg i data odczytu przebiegu). Wystarczy, że na ekranie „Połącz z rodziną” wpiszesz **ten sam klucz**, którego używasz dziś (z pliku `family_key.txt` w starym repozytorium). Dane pojawią się od razu. Wersja z nowymi funkcjami niczego nie usuwa ani nie nadpisuje.

Dla pewności po pierwszym połączeniu zrób kopię: *Ustawienia → Kopiuj pełną kopię zapasową* i wklej ją do notatki, maila lub na Dysk.

## 4. Instalacja na telefonach (jedyny raz „od zera”)

Poprzednia wersja była podpisana kluczem tymczasowym, więc **ten jeden raz** trzeba ją odinstalować. Dane w chmurze zostają.

1. Odinstaluj starą aplikację AutoFlota.
2. Zainstaluj `AutoFlota.apk` (zezwól na instalację z tego źródła) i zezwól na powiadomienia.
3. Na ekranie „Połącz z rodziną” wklej **ten sam klucz rodziny**, którego używałeś dotąd. Dane pojawią się od razu.
4. Na pozostałych telefonach: na pierwszym skopiuj klucz (*Ustawienia → Klucz rodziny → dotknij*) i wyślij go domownikom komunikatorem. Dla każdego telefonu to jednorazowe wklejenie.
5. Ustaw w telefonie *Aplikacje → AutoFlota → Bateria → „Bez ograniczeń”*, żeby powiadomienia przychodziły przy zamkniętej aplikacji.

## 5. Aktualizacje od teraz

Gdy dostaniesz ode mnie nową wersję kodu: wgraj zmienione pliki do repozytorium i uruchom *Run workflow*. Po kilkunastu minutach na każdym telefonie pojawi się baner **„Dostępna nowa wersja”**. Dotknięcie „Zaktualizuj” pobiera i instaluje aplikację. Przy pierwszej aktualizacji Android poprosi o zgodę „Zezwalaj z tego źródła”. Ręcznie sprawdzisz to w *Ustawienia → Aplikacja → Wersja*.

Wersja zawsze rośnie sama (numer budowy), a dane i ustawienia zostają.

## 6. Bezpieczeństwo — krótko i uczciwie

- **Brak logowania** oznacza, że ochroną jest tajność długiego, losowego klucza rodziny (36 znaków to praktycznie niemożliwe do odgadnięcia). Reguły bazy wpuszczają tylko ten klucz i tylko do pięciu kolekcji aplikacji.
- **Czy klucz „idzie do internetu”?** Nie jest nigdzie publikowany. Ale jest częścią ścieżki zapytań do bazy, więc każde zapytanie niesie go na serwery Google (zaszyfrowane TLS), a Ty widzisz go w konsoli Firebase. To nieodłączne od tego modelu. W tej wersji klucza nie ma już w pliku APK ani w GitHubie, więc wyciek aplikacji nie ujawnia danych.
- **Zgubiony lub sprzedany telefon:** zmień klucz (*Ustawienia → Zmień klucz rodziny*), a w regułach Firebase usuń stary. Telefon traci dostęp. Ustaw blokadę ekranu na wszystkich telefonach, bo aplikacja nie ma własnego PIN-u.
- **Czego nie da się zrobić bez logowania:** osobnych uprawnień dla każdego domownika. Każdy z kluczem widzi i edytuje wszystko.
- **Dożywotność bazy:** reguły nie wygasają, a plan darmowy Firebase nie ma terminu ważności. Niezależnym zabezpieczeniem jest kopia zapasowa. Zrób ją od czasu do czasu: *Ustawienia → Kopiuj pełną kopię zapasową* i wklej do notatki lub maila. Zabezpiecz konto Google właściciela projektu dwuetapową weryfikacją.

## Jak korzystać

Dolne menu ma pięć zakładek: **Flota**, **Terminy**, **Części**, **Serwis**, **Ustawienia**. W nagłówku jest przycisk **+** (szybkie dodawanie), dzwonek z liczbą pilnych spraw i przełącznik jasny/ciemny motyw. Obok nazwy rodziny widać status synchronizacji (Online / Offline / Zapisywanie).

| Co | Gdzie |
|---|---|
| Dodanie auta (rejestracja, marka, model, rok, VIN, OC/AC/PT/UDT, przebieg, uwagi) | **Flota** → „Dodaj samochód”. Pusta data dokumentu oznacza, że auto go nie ma (np. brak AC), więc nie ma przypomnień. |
| Karta pojazdu | **Flota** → „Karta auta i części”. Cztery zakładki: Terminy, Części, Serwisy, Paliwo. |
| Aktualizacja przebiegu | Dotknij kafelka „Aktualny przebieg” na karcie auta |
| Interwały (km i/lub miesiące) | Karta auta → Terminy → „Dodaj interwał”. Zapis serwisu z tą kategorią sam go aktualizuje. |
| Części pasujące do auta | Zakładka **Części** (lub karta auta): auto → kategoria → marka → numer → uwagi. Brakującą kategorię lub markę wpisujesz sam i zapisuje się dla całej rodziny. |
| Serwis | Zakładka **Serwis** (lub przycisk „Serwis” na karcie auta): auto → dane serwisu → „Dodaj” pozycję: kategoria → część „Marka Numer” z listy pasującej do auta (lub dopisanie nowej) → cena. Suma kosztów liczy się sama. |
| Przegląd / UDT w serwisie | Kategorie „Przegląd techniczny” i „UDT” pytają o nowy termin i aktualizują dane auta, jeśli nowa data jest późniejsza. |
| Powtórzenie serwisu | Szczegóły serwisu → ikona „Powtórz jako nowy serwis” (kopiuje pozycje z dzisiejszą datą) |
| Tankowania i spalanie | Karta auta → Paliwo (lub „+” → Dodaj tankowanie). Spalanie liczy się metodą od pełnego do pełnego baku. |
| Filtrowanie części | Zakładka **Części**: filtr auta (przyciski z tablicami) i przycisk **Kategoria** (np. tylko „Filtr oleju”). Można łączyć oba filtry i wyszukiwarkę. Ta sama zasada działa w zakładce **Serwis**. |
| Szacowany przebieg | Dane auta → „Średni przebieg roczny”. Przycisk kalkulatora liczy go z rocznika i przebiegu (np. 330 000 km przez 17 lat ≈ 19 411, zaokrąglone do 19 500). Zostaw puste, a aplikacja policzy to z historii. Na karcie auta przebieg pokaże się jako „≈ …”. Dotknij go, aby wpisać rzeczywisty odczyt. |
| Powiadomienia | **Ustawienia → Powiadomienia o terminach**: wybierz dni przed terminem lub „Codziennie w ostatnim tygodniu”, godzinę i przypominanie po terminie |
| Duże alerty na ekranie | **Ustawienia → Duże alerty na ekranie**: włącz/wyłącz, od ilu dni przed terminem, godzina „Przypomnij później”, zgoda na ekran blokady, test |
| Odnowienie OC/AC/PT/UDT | Zakładka **Terminy** (Centrum Odnowień): terminy pogrupowane od najpilniejszych, przycisk **Odnów** |
| Statystyki kosztów | Zakładka **Serwis** → „Statystyki kosztów”: wykres miesięczny, podział na kategorie, koszt na km, porównanie aut |
| Wyszukiwanie aut, części i usług | Pole wyszukiwania na zakładce **Flota** (szuka wszędzie); zakładki Części i Serwis mają własne filtry |
| Eksport do Excela | **Ustawienia** → „Kopiuj historię serwisów (CSV)” lub „Kopiuj tankowania (CSV)” i wklej do arkusza |
| Motyw, kolor akcentu, powiadomienia (ile dni przed, godzina) | **Ustawienia** |

Kolory terminów: zielony (ponad 30 dni), żółty (do 30 dni), pomarańczowy (do 7 dni), czerwony (po terminie). Czerwony baner na Flocie i licznik przy dzwonku dotyczą terminów do 7 dni i przeterminowanych.

## Uwagi techniczne

- **Duży alert na ekranie blokady:** Android 14 i nowszy domyślnie blokuje alerty na pełnym ekranie dla aplikacji spoza Google Play. W *Ustawienia → Duże alerty na ekranie* dotknij „Alert na ekranie blokady” i zezwól aplikacji. Bez zgody dostaniesz zwykłe powiadomienie, a duży alert pokaże się po otwarciu aplikacji. Sprawdź to przyciskiem „Testowy duży alert”.
- **Szacowany przebieg** jest przybliżeniem. Zatwierdzaj go od czasu do czasu, wpisując rzeczywisty odczyt, a daty serwisów liczone z kilometrów będą dokładniejsze.

- **Powiadomienia** to alarmy systemowe planowane lokalnie na ok. 120 dni do przodu. Co ok. 3 godziny aplikacja budzi się w tle, pobiera aktualne dane i poprawia alarmy (np. gdy ktoś odnowił OC). Wymaga to zezwolenia na pracę w tle (krok 4.5).
- **Synchronizacja** jest ciągła i automatyczna, działa też offline. Ikona statusu w nagłówku pokazuje Online / Offline / Zapisywanie.
- **Kopia zapasowa:** przywrócenie dopisuje i nadpisuje wpisy o tych samych identyfikatorach, ale niczego nie usuwa.
- **Rozwiązywanie problemów:**
  - Komunikat „Baza odmówiła dostępu” przy łączeniu: klucz jest błędny albo nie ma go w regułach Firebase.
  - Czerwona karta „Problem z synchronizacją”: zwykle reguły (krok 0) lub brak internetu.
  - „Aplikacja nie została skonfigurowana”: brak sekretu `GOOGLE_SERVICES_JSON` przy budowaniu.
  - Aktualizacja kończy się błędem „aplikacja nie została zainstalowana”: wydanie było podpisane innym kluczem. Nie usuwaj folderu `signing` i nie zmieniaj `SIGNING_PASSPHRASE`.
  - Budowa zgłasza „Resource not accessible by integration”: w repozytorium *Settings → Actions → General → Workflow permissions* wybierz „Read and write permissions”.
