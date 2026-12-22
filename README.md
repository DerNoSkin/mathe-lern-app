# Kopfkapital – Kopfrechnen für Bankkaufleute

Eine Lern-App fürs iPhone im Stil von Duolingo: jeden Tag ein paar Minuten Kopfrechnen, Schritt für Schritt aufbauend – von den Grundrechenarten über Prozent- und Zinsrechnung bis zu Devisen und Krediten. Alle Aufgaben sind **Kopfrechenaufgaben** mit „glatten“ Zahlen, wie sie am Bankschalter und in der Prüfung vorkommen.

Es gibt die App in zwei Fassungen mit denselben Lerninhalten:

- **Native iPhone-App** (Swift/SwiftUI, Ordner [`ios/`](ios)) – wird mit Xcode auf das eigene iPhone gespielt, kostenlos mit einer normalen Apple-ID. Anleitung unten unter [iPhone-App installieren](#iphone-app-installieren).
- **Web-App (PWA)** – läuft in Safari, lässt sich auf den Home-Bildschirm legen und funktioniert offline.

<p>
<img src="ios/screenshots/path.jpg" width="190" alt="Lernpfad">
<img src="ios/screenshots/lesson.jpg" width="190" alt="Lektion mit Ziffernblock">
<img src="ios/screenshots/feedback.jpg" width="190" alt="Rückmeldung mit Lösungsweg">
<img src="ios/screenshots/stats-charts.jpg" width="190" alt="Statistik mit Lernzeit und Trefferquote">
</p>

## Was die App kann

- **Lernpfad** mit 11 Einheiten und 41 Fertigkeiten. Jede Fertigkeit hat 3 Stufen, die Aufgaben werden langsam schwieriger. Am Ende jeder Einheit wartet ein **Tresor** mit gemischter Wiederholung.
- **Lernkarten**: Vor jeder neuen Fertigkeit erklärt eine Karte den Rechenweg mit Beispiel und Profi-Trick.
- **Lösungswege**: Nach jeder Antwort lässt sich der Rechenweg aufklappen; bei Fehlern wird er automatisch gezeigt.
- **Fehler werden wiederholt**: Eine falsch gelöste Aufgabe kommt am Ende der Lektion als neue, ähnliche Aufgabe zurück.
- **Aufgabentypen**: Ergebnis eintippen (eigene Zifferntastatur mit Komma), Auswahl aus vier Antworten, „Stimmt das?“.
- **Motivation**: XP, Tagesziel (10/20/30/50 XP), Lernserie über Tage, 13 Erfolge, Serie „richtig in Folge“.
- **Training**: Tagestraining (Schwächen kommen öfter dran), Blitzrunde (60 Sekunden), gezieltes Üben jeder Fertigkeit mit Trefferquote. In der iPhone-App zählen dafür die letzten Antworten: Wer besser wird, sieht das sofort.
- **Wissen**: Spickzettel mit den wichtigsten Formeln und alle Lernkarten zum Nachschlagen.
- **Einstufungstest**: Wer Vorkenntnisse hat, springt direkt zu einer späteren Einheit (höchstens 2 Fehler).
- **Fortschritt wird gespeichert** (auf dem Gerät, im Claude-Artefakt zusätzlich im Konto). Mit dem **Sicherungscode** lässt er sich auf ein anderes Gerät übertragen.
- Helles und dunkles Design (folgt der iPhone-Einstellung), Töne abschaltbar.

### Lerninhalte

| Einheit | Fertigkeiten |
| --- | --- |
| 1 Grundlagen | Addieren, Subtrahieren, Multiplizieren, Dividieren |
| 2 Rechentricks | Verdoppeln & Halbieren, Mal 5/25/50, Mal 9/11/99, Überschlagen |
| 3 Euro & Cent | Beträge addieren, Wechselgeld, Kommazahlen malnehmen, Beträge teilen |
| 4 Dreisatz & Verteilung | Dreisatz, umgekehrter Dreisatz, Durchschnitt, Verteilungsrechnung |
| 5 Prozent-Grundlagen | Brüche & Prozent, 10 %/5 %/1 %, Prozentwert |
| 6 Prozent-Profi | Prozentsatz, Grundwert, Aufschlag/Rabatt/MwSt., Prozentpunkte |
| 7 Zinsrechnung | Jahres-, Monats- und Tageszinsen, Zinstage (30/360) |
| 8 Zinsprofi | Zinszahl & Zinsteiler, Zinssatz, Kapital und Laufzeit gesucht |
| 9 Sparen & Anlegen | Zinseszins, 72er-Regel & Realzins, Aktien, Anleihen |
| 10 Devisen | Euro ↔ Fremdwährung, Geld- und Briefkurs |
| 11 Kredite | Raten & Sparpläne, Annuitätendarlehen, Beleihung & Eigenkapital |

## iPhone-App installieren

Die native App liegt in `ios/`. Du brauchst einen **Mac mit Xcode** (kostenlos im Mac App Store, Version 15 oder neuer – sie muss zur iOS-Version deines iPhones passen) und eine **normale Apple-ID**. Das kostenpflichtige Entwicklerprogramm ist nicht nötig.

**Einmal vorbereiten:**

1. Xcode installieren, einmal öffnen und die Komponenten installieren lassen.
2. **Xcode → Einstellungen → Accounts** → „+“ → **Apple-ID** → mit deiner Apple-ID anmelden.
3. iPhone per Kabel anschließen, entsperren und „Diesem Computer vertrauen“ bestätigen.
4. Auf dem iPhone den **Entwicklermodus** einschalten: *Einstellungen → Datenschutz & Sicherheit → Entwicklermodus* (erscheint, sobald das iPhone einmal mit Xcode verbunden war) → einschalten, das iPhone startet neu.
5. Repository auf den Mac holen (Branch `claude/eager-gauss-2s78ci`).

**Installieren mit dem Skript (am einfachsten):**

```bash
cd ios && ./install-iphone.sh
```

Das Skript sucht das iPhone und dein persönliches Team, baut die App, signiert sie mit deiner Apple-ID, installiert und startet sie. Am Ende steht, bis wann die App läuft. Fragt der Mac dabei, ob „codesign“ auf den Schlüsselbund zugreifen darf, gib dein Mac-Passwort ein und wähle „Immer erlauben“. Geht etwas schief, sagt das Skript, was zu tun ist. Falls Apple die Bundle-ID ablehnt: `BUNDLE_ID=de.kopfkapital.app.k7q2.meins ./install-iphone.sh`.

**Oder von Hand in Xcode:**

1. **`ios/Kopfkapital.xcodeproj`** in Xcode öffnen.
2. Links das Projekt **Kopfkapital** anklicken → Ziel **Kopfkapital** → Reiter **Signing & Capabilities** → bei **Team** dein „(Persönliches Team)“ wählen.
   Meldet Xcode, dass die Bundle-ID schon vergeben ist, hänge bei *Bundle Identifier* ein paar eigene Buchstaben an (z. B. `de.kopfkapital.app.k7q2xy`).
3. Oben dein iPhone als Ziel wählen und auf **▶︎ (Run)** klicken.

**Beim ersten Start** muss das iPhone deiner Apple-ID vertrauen: *Einstellungen → Allgemein → VPN & Geräteverwaltung* → deine Apple-ID → **Vertrauen**. Danach startet Kopfkapital wie jede andere App.

**Von Claude installieren lassen:** In der Claude-Desktop-App unter *Einstellungen → Claude Code → Remote Control* einen leeren Ordner auf dem Mac freigeben (nicht den ganzen Benutzerordner) und Claude Bescheid geben. Claude holt den Code in diesen Ordner und führt das Skript aus. Die Schritte 1–4 oben musst du vorher selbst erledigen.

**Wichtig bei der kostenlosen Apple-ID:** Apple lässt so installierte Apps nur **7 Tage** laufen. Danach öffnet sich die App nicht mehr – einfach das iPhone wieder anschließen und das Skript noch einmal starten (oder in Xcode erneut auf ▶︎ klicken). Bis wann die App läuft, steht im **Profil unter „Installation“**; am letzten und vorletzten Tag weist sie beim Öffnen darauf hin, bei eingeschalteter Erinnerung auch als Mitteilung. **Der Lernfortschritt bleibt erhalten** (er liegt auf dem iPhone und wird beim Neuinstallieren nicht gelöscht) – die App also nicht vorher löschen. Zur Sicherheit gibt es unter *Profil → Sicherung* den Sicherungscode.

Was die iPhone-App zusätzlich kann:

- **Tägliche Erinnerung** als Mitteilung zur gewünschten Uhrzeit (Profil → Einstellungen), mit Hinweis auf die laufende Serie und auf den Ablauf der Installation.
- **Vibration** bei richtigen und falschen Antworten (abschaltbar), Töne respektieren den Lautlos-Schalter.
- **Statistik** als eigener Tab: Lernzeit, Trefferquote und Antworttempo für 7 Tage, 30 Tage oder insgesamt, jeweils mit Vergleich zum Zeitraum davor; deine Verbesserung seit den ersten Aufgaben, Stärken und Schwächen je Fertigkeit, Fortschritt im Lernpfad mit Prognose, Lernkalender, Tageszeiten und Rekorde.
- **Fehler wiederholen** (Training): neue Aufgaben genau von der Art, die zuletzt falsch war. Was sitzt, verschwindet aus der Liste.
- **Sicherheitsnetz**: Eine Kopie des Fortschritts liegt im Schlüsselbund des iPhones. Nach dem Löschen und Neuinstallieren der App ist er damit normalerweise wieder da. Apple garantiert das nicht – für ein anderes Gerät und für ganz sicher gibt es den Sicherungscode.
- **Schnellstart**: lange auf das App-Symbol drücken oder Siri fragen („Tagestraining in Kopfkapital“) – Weiterlernen, Tagestraining, Blitzrunde und Fehler wiederholen starten direkt. Geht auch über Spotlight, Kurzbefehle und die Aktionstaste.
- **Sparsam mit dem Akku**: Animationen kommen nach kurzer Zeit zur Ruhe, gerechnet wird nur für den sichtbaren Bildschirm, die Tonausgabe ist im Hintergrund abgeschaltet, der Stromsparmodus wird beachtet, und im Dunkelmodus ist der Hintergrund echtes Schwarz.
- **Diagramm** der XP der letzten 7 Tage im Profil (antippen zeigt den Wert eines Tages).
- Der **Sicherungscode** ist mit der Web-Version kompatibel: Fortschritt aus der Web-Version lässt sich übernehmen (Profil → Sicherung → Sicherungscode einfügen) und umgekehrt.

### Aufbau der iPhone-App

| Teil | Inhalt |
| --- | --- |
| `ios/KopfkapitalCore` | Swift-Paket ohne Oberfläche: alle 41 Aufgabengeneratoren, Prüfung der Antworten, Lektionsablauf, Fortschritt, Antwortzeiten und Auswertungen für die Statistik, Serie, Erfolge, Erinnerungsplan, Sicherungscode. Läuft auch unter Linux. |
| `ios/Kopfkapital` | SwiftUI-Oberfläche: Lernpfad, Lektion, Ergebnis, Lernkarten, Training, Wissen, Statistik, Profil, Einstieg; Töne, Vibration, Erinnerungen. |
| `ios/install-iphone.sh` | Baut die App und spielt sie auf ein per Kabel verbundenes iPhone (siehe oben). |
| `ios/project.yml` | Projektbeschreibung für [XcodeGen](https://github.com/yonaskolb/XcodeGen); das erzeugte `Kopfkapital.xcodeproj` liegt bereits bei. |
| `ios/screenshots` | Bildschirmfotos aus dem iOS-Simulator (automatisch erzeugt). |

Die Aufgabengeneratoren sind eine genaue Übertragung der JavaScript-Fassung: Mit gleichem Zufallsstartwert erzeugen beide **exakt dieselben Aufgaben, Lösungswege und Antwortmöglichkeiten**. Das prüft ein Test mit knapp 1.000 in JavaScript erzeugten Rohaufgaben, über 700 fertigen Fragen und ganzen Lektionen:

```bash
node tools/ios-fixtures.mjs        # Vergleichsdaten aus der JavaScript-Fassung erzeugen
cd ios/KopfkapitalCore && swift test
# gründlicher (rund 5.000 Rohaufgaben):
RAW=40 Q=30 node tools/ios-fixtures.mjs /tmp/gross.json && KK_FIXTURES=/tmp/gross.json swift test
```

Bei jedem Push baut GitHub Actions (`.github/workflows/ios.yml`) die App auf einem Mac mit Xcode 27 für Simulator und iPhone und führt die Tests aus. Stichwörter in der Commit-Nachricht steuern, was dabei läuft (Mac-Minuten zählen bei privaten Repositorys zehnfach):

- `[nur-bau]` baut und testet nur den Kern, ohne die App im Simulator durchzutippen.
- `[nur-test testReset]` lässt von den Klicktests nur den genannten laufen.
- `[screens]` nimmt Bildschirmfotos im Simulator auf und legt sie unter `ios/screenshots` ab.
- `[netz]` löscht die App im Simulator, installiert sie neu und prüft, ob der Fortschritt wieder da ist.
- `[skript]` probiert das Installationsskript mit einem vorgetäuschten iPhone durch.
- `[alt]` baut zusätzlich mit einem älteren Xcode.
- `[skip ci]` überspringt die Prüfung ganz.

## Web-App aufs iPhone bringen

Die App muss einmal unter einer HTTPS-Adresse erreichbar sein. Danach:

1. Adresse in **Safari** öffnen.
2. Auf **Teilen** tippen (Quadrat mit Pfeil) → **„Zum Home-Bildschirm“**.
3. Kopfkapital startet jetzt wie eine App – im Vollbild und auch ohne Internet.

Möglichkeiten zum Veröffentlichen (alle kostenlos):

- **GitHub Pages**: In den Repository-Einstellungen unter *Pages* den Branch auswählen. Bei privaten Repositorys geht das nur mit einem kostenpflichtigen GitHub-Tarif – sonst das Repository öffentlich machen oder einen der anderen Wege nutzen.
- **Netlify Drop** oder **Cloudflare Pages**: den Projektordner hochladen – fertig.

Es gibt keinen Build-Schritt: Der Ordner wird genau so ausgeliefert, wie er ist.

## Lokal starten und testen

Voraussetzung: Node.js 18 oder neuer.

```bash
npm start          # startet http://localhost:8080
npm test           # prüft alle Aufgabengeneratoren und die Fortschrittslogik
npm run e2e        # klickt die App im emulierten iPhone durch (braucht Playwright + Chromium)
                   # und prüft die Speicherung im Claude-Konto mit nachgebauter Laufzeit
```

`npm test` erzeugt für jede Fertigkeit und Stufe Hunderte Zufallsaufgaben und prüft unter anderem, dass das Ergebnis stimmt (unabhängig nachgerechnet), höchstens zwei Nachkommastellen hat, im Lösungsweg vorkommt und dass falsche Antworten abgelehnt werden. Mit `SAMPLES=2000 npm test` wird gründlicher geprüft.

`SHOTS=ordner npm run e2e` speichert zusätzlich Screenshots aller Bildschirme.

## Aufbau

```
index.html               App-Gerüst (iPhone-Metadaten, Manifest, Schrift)
css/app.css              Gestaltung (hell & dunkel, Safe Areas fürs iPhone)
css/font.css             Schrift aus fonts/ (eingebettet lädt index.html sie von Google Fonts)
js/app.js                Oberfläche: Lernpfad, Lektion, Training, Wissen, Profil, Onboarding
js/engine.js             Aufgaben-Engine: Aufgabentypen, Lektionen zusammenstellen, prüfen
js/state.js              Fortschritt: Speichern, Zusammenführen, Serie, Erfolge, Sicherungscode
js/curriculum/           Lerninhalte: eine Datei pro Einheit, helpers.js für Lösungswege
js/icons.js, sound.js    Symbole, Maskottchen „Taler“, Töne
sw.js, manifest.webmanifest, icons/   Offline-Betrieb und App-Symbol
tests/                   Unit-Tests (node:test)
tools/                   Entwicklungsserver, E2E-Tests (App, Konto-Speicher), Symbol-Generator
```

### Eine neue Fertigkeit hinzufügen

Jede Fertigkeit ist ein Objekt mit Titel, Symbol, Lernkarte und einer Funktion `gen(stufe)`, die eine Aufgabe erzeugt:

```js
{
  id: 'beispiel',
  title: 'Beispiel',
  sym: '%',
  desc: 'Kurzbeschreibung',
  card: [{ p: 'Erklärung mit **fett**' }, { f: 'Formel' }, { ex: '25 % von 80', steps: ['80 : 4 = 20'] }, { tip: 'Trick' }],
  gen(lv) {
    return { q: '25 % von 80', expr: true, a: 20, unit: '', steps: ['80 : 4 = 20'], wrong: [25, 16] };
  },
}
```

Die Fertigkeit in die passende Einheit unter `js/curriculum/` eintragen – Lernpfad, Training, Wissen und Tests übernehmen sie automatisch.

## Lizenzen

Schrift: [Space Grotesk](https://github.com/floriankarsten/space-grotesk), SIL Open Font License 1.1 (`fonts/OFL.txt`).
