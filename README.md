# Kopfkapital – Kopfrechnen für Bankkaufleute

Eine Lern-App fürs iPhone im Stil von Duolingo: jeden Tag ein paar Minuten Kopfrechnen, Schritt für Schritt aufbauend – von den Grundrechenarten über Prozent- und Zinsrechnung bis zu Devisen und Krediten. Alle Aufgaben sind **Kopfrechenaufgaben** mit „glatten“ Zahlen, wie sie am Bankschalter und in der Prüfung vorkommen.

Es gibt die App in zwei eigenständigen Fassungen mit denselben Lerninhalten und derselben Oberfläche:

- **Native iPhone-App** (Swift/SwiftUI, Ordner [`ios/`](ios)) – wird mit Xcode auf das eigene iPhone gespielt, kostenlos mit einer normalen Apple-ID. Anleitung unten unter [iPhone-App installieren](#iphone-app-installieren).
- **Web-App (PWA)** – lässt sich aus Safari auf den Home-Bildschirm legen, braucht weder Mac noch Apple-ID, läuft nicht ab und funktioniert offline. Anleitung unter [Web-App aufs iPhone bringen](#web-app-aufs-iphone-bringen).

Beide laufen unabhängig voneinander. Wer mag, gleicht den Lernstand automatisch ab: [Lernstand abgleichen](#lernstand-abgleichen).

<p>
<img src="ios/screenshots/path.jpg" width="190" alt="Lernpfad">
<img src="ios/screenshots/lesson.jpg" width="190" alt="Lektion mit Ziffernblock">
<img src="ios/screenshots/feedback.jpg" width="190" alt="Rückmeldung mit Lösungsweg">
<img src="ios/screenshots/stats-charts.jpg" width="190" alt="Statistik mit Lernzeit und Trefferquote">
</p>

## Was die App kann

- **Lernpfad** mit 12 Einheiten und 45 Fertigkeiten. Jede Fertigkeit hat 3 Stufen, die Aufgaben werden langsam schwieriger. Am Ende jeder Einheit wartet ein **Tresor** mit gemischter Wiederholung.
- **Lernkarten**: Vor jeder neuen Fertigkeit erklärt eine Karte den Rechenweg mit Beispiel und Profi-Trick.
- **Lösungswege**: Nach jeder Antwort lässt sich der Rechenweg aufklappen; bei Fehlern wird er automatisch gezeigt.
- **Tipps**: Die Glühbirne in der Lektion zeigt den Lösungsweg Schritt für Schritt, aber nie das Ergebnis. Mit Tipp gibt es keinen Bonus für Fehlerfreiheit.
- **Weitermachen**: Eine unterbrochene Lektion wartet im Lernpfad und lässt sich dort fortsetzen (am selben Tag, über Mitternacht hinweg bis zu 3 Stunden).
- **Fehler werden wiederholt**: Eine falsch gelöste Aufgabe kommt am Ende der Lektion als neue, ähnliche Aufgabe zurück.
- **Aufgabentypen**: Ergebnis eintippen (eigene Zifferntastatur mit Komma), Auswahl aus vier Antworten, „Stimmt das?“.
- **Motivation**: XP, Tagesziel (10/20/30/50 XP), Lernserie über Tage, 18 Erfolge, Serie „richtig in Folge“.
- **Tagesaufgaben**: Jeden Tag drei kleine Ziele (leicht, mittel, fordernd). Der Stand steht oben im Lernpfad.
- **Wochenrückblick**: Zum Wochenbeginn der Vergleich der letzten Woche mit der Woche davor, jederzeit auch in der Statistik.
- **Training**: Tagestraining (Schwächen kommen öfter dran), Blitzrunde (60 Sekunden), gezieltes Üben jeder Fertigkeit mit Trefferquote. Dafür zählen die letzten Antworten: Wer besser wird, sieht das sofort.
- **Eigenes Training**: Themen, Länge (10/20/30 Aufgaben) und Schwierigkeit selbst wählen, mit einem Tipp noch einmal starten.
- **Serienschutz**: Je 7 Lerntage in Folge bringen einen Schutz (höchstens 2). Ein verpasster Tag verbraucht ihn, statt die Serie zu beenden.
- **Probeprüfung** (Training, ab 4 begonnenen Themen): 20 gemischte Aufgaben ohne Rückmeldung zwischendurch, am Ende Punkte und Note nach dem IHK-Schlüssel.
- **Fehler ansehen**: Nach jeder Lektion lassen sich alle falsch gelösten Aufgaben mit Lösungsweg nachlesen, auch nach Blitzrunde und Probeprüfung.
- **Fehler wiederholen** (Training): neue Aufgaben genau von der Art, die zuletzt falsch war. Was sitzt, verschwindet aus der Liste.
- **Statistik** als eigener Tab: Lernzeit, Trefferquote und Antworttempo für 7 Tage, 30 Tage oder insgesamt, jeweils mit Vergleich zum Zeitraum davor; deine Verbesserung seit den ersten Aufgaben, Stärken und Schwächen je Fertigkeit, Fortschritt im Lernpfad mit Prognose, Lernkalender, Tageszeiten und Rekorde.
- **Wissen**: alle Lernkarten zum Nachschlagen, mit Suche (auch über Begriffe wie „MwSt“ oder „Dispo“) und einer Formelsammlung.
- **Einstufungstest**: Wer Vorkenntnisse hat, springt direkt zu einer späteren Einheit (höchstens 2 Fehler).
- **Deutsch, Englisch und Polnisch** (Web-App): neue Geräte starten in ihrer Sprache, umstellen lässt sie sich auf der ersten Seite und unter *Profil → Sprache*. Die iPhone-App ist noch deutsch.
- **Fortschritt wird gespeichert** auf dem Gerät. Mit dem **Abgleich** bleiben iPhone-App und Web-App auf demselben Stand, mit dem **Sicherungscode** lässt er sich von Hand übertragen.
- **Was ist neu?**: Nach jedem Update zeigt die App beim ersten Start einmal, was dazugekommen ist. Im Profil lässt es sich nachlesen.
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
| 12 Bankpraxis | Investmentfonds, Abgeltungsteuer, Skonto & Lieferantenkredit, Bilanz & Kennzahlen |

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
- **Sicherheitsnetz**: Eine Kopie des Fortschritts liegt im Schlüsselbund des iPhones. Nach dem Löschen und Neuinstallieren der App ist er damit normalerweise wieder da. Apple garantiert das nicht – für ein anderes Gerät und für ganz sicher gibt es den Sicherungscode.
- **Schnellstart**: lange auf das App-Symbol drücken oder Siri fragen („Tagestraining in Kopfkapital“) – Weiterlernen, Tagestraining, Blitzrunde und Fehler wiederholen starten direkt. Geht auch über Spotlight, Kurzbefehle und die Aktionstaste.
- **Bildschirm bleibt an**: Beim Nachdenken in einer Lektion sperrt sich das iPhone nicht von selbst, höchstens zwei Minuten nach der letzten Eingabe (im Stromsparmodus nicht). Das kann auch die Web-App, wenn der Browser es erlaubt.
- **Sparsam mit dem Akku**: Animationen kommen nach kurzer Zeit zur Ruhe, gerechnet wird nur für den sichtbaren Bildschirm, die Tonausgabe ist im Hintergrund abgeschaltet, der Stromsparmodus wird beachtet, und im Dunkelmodus ist der Hintergrund echtes Schwarz.

### Aufbau der iPhone-App

| Teil | Inhalt |
| --- | --- |
| `ios/KopfkapitalCore` | Swift-Paket ohne Oberfläche: alle 45 Aufgabengeneratoren, Prüfung der Antworten, Lektionsablauf, Fortschritt, Antwortzeiten und Auswertungen für die Statistik, Serie, Erfolge, Erinnerungsplan, Sicherungscode, Abgleich. Läuft auch unter Linux. |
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

**Einmal veröffentlichen** (GitHub Pages, kostenlos):

1. Bei einem kostenlosen GitHub-Konto muss das Repository öffentlich sein: *Settings → General → Danger Zone → Change visibility → Change to public*. Der Lernstand liegt nicht im Repository.
2. *Settings → Pages* → Source **Deploy from a branch** → Branch `claude/eager-gauss-2s78ci`, Ordner **/ (root)** → **Save**.
3. Nach ein bis zwei Minuten ist die App unter `https://dernoskin.github.io/mathe-lern-app/` erreichbar. Jeder weitere Push erscheint dort von selbst.

Es gibt keinen Build-Schritt: Der Ordner wird so ausgeliefert, wie er ist. Jeder andere Anbieter mit HTTPS geht genauso.

**Auf dem iPhone installieren:**

1. Adresse in **Safari** öffnen.
2. **Teilen** (Quadrat mit Pfeil) → **„Zum Home-Bildschirm“** → **Hinzufügen**.
3. Kopfkapital über das neue Symbol starten: im Vollbild, mit eigenem Speicher und auch ohne Internet.

Neue Fassungen lädt die App im Hintergrund und nutzt sie beim nächsten Start.

**Was Safari nicht kann:** Erinnerungen als Mitteilung zur festen Uhrzeit, Siri und das Menü am App-Symbol sowie das Sicherheitsnetz im Schlüsselbund gibt es nur in der iPhone-App. Ob Antworten vibrieren, hängt von der iOS-Version ab. Wird das Symbol vom Home-Bildschirm gelöscht, ist auch der dort gespeicherte Lernstand weg – mit eingerichtetem Abgleich kommt er wieder.

## Lernstand abgleichen

Beide Apps können denselben Lernstand nutzen. Er liegt dann als Datei `kopfkapital.json` in einem **geheimen Gist** im eigenen GitHub-Konto; einen Server gibt es nicht.

1. In einer der Apps: *Profil → Abgleich → Abgleich einrichten*. Der Knopf öffnet GitHub mit den richtigen Angaben (klassischer Schlüssel, nur das Recht „gist“).
2. Schlüssel erstellen und in die App einfügen.
3. Dort **„Schlüssel kopieren“** und denselben Schlüssel in der anderen App eintragen.

Danach läuft es von selbst: beim Öffnen, nach jeder Änderung und beim Verlassen der App. Ohne Netz wird es nachgeholt.

- Beim **ersten** Verbinden zweier Geräte, die beide schon einen Lernstand haben, gilt je Tag und Thema der höhere Wert. Danach wird zusammengezählt, was auf beiden Geräten dazukommt, auch wenn beide offline waren.
- Gemeinsam sind Fortschritt und Tagesziel. Töne, Vibration und Erinnerung stellt jedes Gerät für sich ein. „Fortschritt zurücksetzen“ gilt für beide.
- Der Schlüssel bleibt auf dem Gerät (iPhone-App: Schlüsselbund, Web-App: Browserspeicher) und steht weder in der Datei noch im Sicherungscode. Zurückziehen lässt er sich jederzeit unter *GitHub → Settings → Developer settings → Tokens (classic)*.
- „Geheim“ heißt bei GitHub: nicht gelistet und nicht auffindbar, aber lesbar für alle, die den genauen Link haben. In der Datei steht nur der Lernfortschritt.

Die Regeln stehen zweimal im Code, in `js/sync.js` und in `ios/KopfkapitalCore/…/Sync.swift`. Ein gemeinsamer Testsatz prüft, dass beide genau dasselbe tun.

## Lokal starten und testen

Voraussetzung: Node.js 18 oder neuer.

```bash
npm start          # startet http://localhost:8080
npm test           # prüft Aufgaben, Fortschritt, Statistik, Abgleich und die Dateiliste für den Offline-Betrieb
npm run e2e        # klickt die App im emulierten iPhone durch (braucht Playwright + Chromium)
npm run e2e abgleich   # nur einen Ablauf: start, tabs, pruefung, klein, offline, abgleich, sicherung, konto, englisch, polnisch …
node tools/sw.mjs  # nach jeder Änderung an der Web-App: Versionsstempel und Dateiliste in sw.js erneuern
```

**Neue Version:** oben in `js/news.js` und `News.swift` einen Eintrag mit den Neuerungen anlegen und in `ios/project.yml` dieselbe Nummer eintragen. Beim nächsten Start zeigt die App dann „Das ist neu“.

`npm test` erzeugt für jede Fertigkeit und Stufe Hunderte Zufallsaufgaben und prüft unter anderem, dass das Ergebnis stimmt (unabhängig nachgerechnet), höchstens zwei Nachkommastellen hat, im Lösungsweg vorkommt und dass falsche Antworten abgelehnt werden. Mit `SAMPLES=2000 npm test` wird gründlicher geprüft.

## Aufbau der Web-App

```
index.html               App-Gerüst (iPhone-Metadaten, Manifest)
css/app.css              Gestaltung (hell & dunkel, Safe Areas fürs iPhone)
js/app.js                Start, Tabs und Vollbild
js/views/                Bildschirme: Lernpfad, Lektion, Ergebnis, Training, Wissen, Statistik, Profil, Einstieg, Abgleich
js/news.js               Versionsnummer und Neuerungen (dieselbe Liste in ios/…/News.swift)
js/store.js, ui.js       Zustand der App, Bausteine der Oberfläche
js/state.js              Fortschritt: Zusammenführen, Serie, Erfolge, Sicherungscode
js/engine.js, lesson.js  Aufgabentypen, Prüfung der Antworten, Lektionsablauf
js/stats.js              Auswertungen für die Statistik
js/sync.js               Abgleich mit der iPhone-App
js/i18n.js               Sprachen: Übersetzen, Zahlen, Datum und Mehrzahl beim Anzeigen (gerechnet und gespeichert wird immer deutsch)
js/lang/                 Wörterbücher; `node tools/lang.mjs en` zeigt fehlende und unbenutzte Einträge
js/cloud.js              Speicherung im Claude-Konto (nur wenn die App als Claude-Artefakt läuft)
js/curriculum/           Lerninhalte: eine Datei pro Einheit, helpers.js für Lösungswege
js/icons.js, sound.js    Symbole, Maskottchen „Taler“, Töne
sw.js, manifest.webmanifest, icons/   Offline-Betrieb und App-Symbol
tests/                   Unit-Tests (node:test)
tools/                   Entwicklungsserver, Klicktests, Versionsstempel, Vergleichsdaten für Swift, Symbol-Generator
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
