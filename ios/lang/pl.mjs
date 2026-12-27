// Texte, die nur die iPhone-App sagt. Alles andere steht in js/lang/pl.js. Prüfen mit: node tools/ios-lang.mjs
export default {
  free: [],
  text: {
    // ---------- Reminders: Mitteilungen ----------
    'Zeit fürs Kopfrechnen': 'Czas na liczenie w pamięci',
    'Kurze Runde?': 'Krótka rundka?',
    'Kopfkapital': 'Kopfkapital',
    'Fünf Minuten Kopfrechnen – dein Kopfkapital wartet.': 'Pięć minut liczenia – kapitał w twojej głowie czeka.',
    'Prozente, Zinsen, Devisen: Eine kurze Lektion hält dich fit.': 'Procenty, odsetki, waluty: krótka lekcja utrzyma cię w formie.',
    'Taler freut sich auf eine Runde mit dir!': 'Taler już czeka na rundkę z tobą!',
    'Ein paar Aufgaben am Tag machen den Unterschied.': 'Kilka zadań dziennie robi różnicę.',
    'Dreisatz oder Zinsrechnung? Heute ist ein guter Tag zum Üben.': 'Proporcje czy odsetki? Dziś jest dobry dzień na ćwiczenia.',
    'Bleib im Kopf beweglich – eine Lektion dauert nur ein paar Minuten.': 'Rozruszaj głowę – jedna lekcja to tylko kilka minut.',
    'Kleine Übung, große Wirkung: Rechne heute eine Lektion.': 'Mały trening, duży efekt: zrób dziś jedną lekcję.',
    'Dein Tagesziel wartet. Los geht’s!': 'Cel dnia czeka. Zaczynamy!',
    'Kopfkapital braucht deinen Mac': 'Kopfkapital potrzebuje Maca',
    'Die Installation ist abgelaufen. Spiel die App am Mac neu auf – dein Fortschritt bleibt erhalten.': 'Instalacja wygasła. Zainstaluj aplikację ponownie z Maca – postępy zostaną zachowane.',
    'Kopfkapital läuft heute ab': 'Kopfkapital wygasa dziś',
    'Kopfkapital läuft morgen ab': 'Kopfkapital wygasa jutro',
    'Schließ dein iPhone an den Mac an und spiel die App neu auf – dein Fortschritt bleibt erhalten.': 'Podłącz iPhone’a do Maca i zainstaluj aplikację ponownie – postępy zostaną zachowane.',
    'Fast geschafft!': 'Już prawie!',
    'Noch # XP bis zu deinem Tagesziel – eine kurze Lektion genügt.': 'Do celu dnia brakuje {1} XP – wystarczy krótka lekcja.',
    'Bleib dran!': 'Tak trzymaj!',
    '# Tage in Folge': '{1} {1:dzień|dni|dni} z rzędu',
    'Gestern ging’s los – lerne heute weiter, damit deine Serie wächst.': 'Wczoraj był początek – zrób dziś kolejną lekcję, a passa urośnie.',
    'Halte deine Serie! Ein paar Minuten Kopfrechnen genügen.': 'Utrzymaj passę! Wystarczy kilka minut liczenia w pamięci.',
    'Deine Serie: # Tage': 'Twoja passa: {1} {1:dzień|dni|dni}',
    'Mach heute weiter, damit sie wächst!': 'Zrób dziś kolejną lekcję, żeby rosła!',
    'Lange nicht gesehen': 'Dawno cię nie było',
    'Taler vermisst dich! Eine kurze Lektion bringt dich wieder in Schwung.': 'Taler tęskni za tobą! Krótka lekcja pomoże ci wrócić do formy.',

    // ---------- Reminders: Laufzeit der Installation (Kachel im Profil) ----------
    'Installation abgelaufen': 'Instalacja wygasła',
    'Läuft heute um %a ab': 'Wygasa dziś o %a',
    'Läuft morgen um %a ab': 'Wygasa jutro o %a',
    'Läuft in # Tagen ab': 'Wygasa za {1} {1:dzień|dni|dni}',

    // ---------- CardView: Beispiel auf der Lernkarte (VoiceOver) ----------
    'Beispiel: %a': 'Przykład: %a',
    'Schritt #: %a': 'Krok {1}: %a',

    // ---------- CustomTrainingView, KnowView: auf- und zuklappen (VoiceOver) ----------
    'aufgeklappt': 'rozwinięte',
    'zugeklappt': 'zwinięte',
    'Zuklappen': 'Zwiń',
    'Aufklappen': 'Rozwiń',
    // Suchtext der Vorführ-Szene
    'Zins': 'odsetki',

    // ---------- KopfkapitalApp: Hinweise und Kopfzeile ----------
    'Die App läuft heute ab – siehe Profil': 'Aplikacja wygasa dziś – zobacz Profil',
    'Die App läuft morgen ab – siehe Profil': 'Aplikacja wygasa jutro – zobacz Profil',
    'Lernserie: # Tage': 'Passa: {1} {1:dzień|dni|dni}',

    // ---------- LearnView: Lernpfad (VoiceOver) ----------
    'Einheit #: %a': 'Rozdział {1}: %a',
    'aktuell': 'tu jesteś',

    // ---------- LessonView: Lektion (VoiceOver) ----------
    '# Prozent': '{1} procent',
    'Punkte: #': 'Punkty: {1}',
    'leer': 'puste pole',
    'richtig': 'poprawna odpowiedź',
    'falsch': 'błędna odpowiedź',
    'Erst eine Antwort eingeben': 'Najpierw wpisz odpowiedź',

    // ---------- OnboardingView ----------
    'Ich habe schon einen Sicherungscode': 'Mam już kod kopii zapasowej',

    // ---------- ProfileView ----------
    'Abgleich mit der Web-App': 'Synchronizacja z wersją webową',
    'Installation': 'Instalacja',
    'Alle Lektionen, XP, Serien und Erfolge werden gelöscht – auch die Kopie, die eine Neuinstallation übersteht, und der Stand in der Web-App. Das lässt sich nicht rückgängig machen.': 'Wszystkie lekcje, XP, passy i osiągnięcia zostaną usunięte – także kopia, która przetrwałaby ponowną instalację, oraz postępy w wersji webowej. Tego nie da się cofnąć.',
    'Alle Lektionen, XP, Serien und Erfolge werden gelöscht – auch die Kopie, die eine Neuinstallation übersteht. Das lässt sich nicht rückgängig machen.': 'Wszystkie lekcje, XP, passy i osiągnięcia zostaną usunięte – także kopia, która przetrwałaby ponowną instalację. Tego nie da się cofnąć.',
    'Mitteilungen sind aus': 'Powiadomienia są wyłączone',
    'Einstellungen öffnen': 'Otwórz Ustawienia',
    'Erlaube Mitteilungen für Kopfkapital in den iPhone-Einstellungen, damit die Erinnerung ankommt.': 'Aby przypomnienia przychodziły, zezwól aplikacji Kopfkapital na powiadomienia w Ustawieniach iPhone’a.',
    'Tägliche Erinnerung': 'Codzienne przypomnienie',
    'Uhrzeit': 'Godzina',
    'Erinnerung um %a': 'Przypomnienie o %a',
    'Dein Fortschritt wird auf diesem iPhone gespeichert. Auch wenn du die App löschst und hier neu installierst, ist er normalerweise wieder da.': 'Twoje postępy są zapisywane na tym iPhonie. Zwykle wracają nawet po usunięciu aplikacji i ponownym zainstalowaniu jej tutaj.',
    'Mein Sicherungscode für Kopfkapital': 'Mój kod kopii zapasowej z aplikacji Kopfkapital',
    'Gültig bis %a. Danach startet die App erst wieder, wenn du sie vom Mac neu aufspielst – einfach darüber, ohne sie vorher zu löschen. Dein Fortschritt bleibt dabei erhalten.': 'Ważna do %a. Potem aplikacja uruchomi się dopiero, gdy ponownie zainstalujesz ją z Maca – nie usuwaj jej wcześniej, wystarczy nadpisać obecną. Twoje postępy zostaną zachowane.',
    // Achse des Wochendiagramms (VoiceOver)
    'Tag': 'Dzień',

    // ---------- QuestsView, ResultViews: Knopf zum Schließen ----------
    'Fertig': 'Gotowe',

    // ---------- StatsView ----------
    // Achsen der Diagramme (VoiceOver)
    'Minuten': 'Minuty',
    'Antwortzeit': 'Czas odpowiedzi',
    'Basis': 'Linia bazowa',
    // Verbesserung, Anfang gegen jetzt (VoiceOver)
    'besser geworden': 'lepiej niż na początku',
    'schwächer geworden': 'słabiej niż na początku',
    'gleich geblieben': 'bez zmian',
    'Ø %a pro Aufgabe': 'Ø %a na zadanie',

    // ---------- Store: Lernstand aus der Kopie wiederhergestellt ----------
    'Willkommen zurück – dein Fortschritt ist wieder da': 'Witaj z powrotem – twoje postępy wróciły',

    // ---------- SyncView: Abgleich mit der Web-App ----------
    'Dein Fortschritt bleibt auf diesem iPhone. Er wird nur nicht mehr mit der Web-App abgeglichen.': 'Twoje postępy zostaną na tym iPhonie. Po prostu nie będą już synchronizowane z wersją webową.',
    'Lerne hier und in der Web-App mit demselben Lernstand. Einmal einrichten, danach läuft es von selbst.': 'Ucz się tutaj i w wersji webowej – postępy są wspólne. Wystarczy raz skonfigurować, potem wszystko działa samo.',
    'Schlüssel kopiert – füge ihn in der Web-App ein': 'Klucz skopiowany – wklej go w wersji webowej',
    'Hast du den Abgleich in der Web-App schon eingerichtet? Dann kopiere dort im Profil den Schlüssel. Sonst erstelle ihn bei GitHub: „gist“ ist schon angekreuzt. Wähle bei „Expiration“ „No expiration“ und tippe unten auf „Generate token“.': 'Synchronizacja w wersji webowej jest już włączona? Skopiuj klucz z profilu w tej wersji. Jeśli nie, utwórz go na GitHubie: „gist” jest już zaznaczone. Przy „Expiration” wybierz „No expiration” i na dole stuknij w „Generate token”.',
    'Der Schlüssel bleibt auf diesem iPhone. Der Lernstand liegt als nicht gelistete Datei bei GitHub: Man findet sie nicht über die Suche, aber wer den genauen Link hat, könnte sie lesen. Sie enthält nur deinen Lernfortschritt.': 'Klucz pozostaje na tym iPhonie. Postępy są zapisane na GitHubie jako plik niewidoczny na listach: nie da się go znaleźć przez wyszukiwarkę, ale osoba z dokładnym linkiem mogłaby go odczytać. Zawiera tylko twoje postępy w nauce.',

    // ---------- TrainView: Themen (VoiceOver) ----------
    '%a, zuletzt # Prozent richtig': '%a, ostatnio {1} procent poprawnych',
    '%a, noch keine Antworten': '%a, jeszcze bez odpowiedzi',
    'Zum Üben antippen': 'Stuknij, aby ćwiczyć',
  },
};
