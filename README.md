# Kopfkapital – Kopfrechnen für Bankkaufleute

Eine Lern-App fürs iPhone im Stil von Duolingo: jeden Tag ein paar Minuten Kopfrechnen, Schritt für Schritt aufbauend – von den Grundrechenarten über Prozent- und Zinsrechnung bis zu Devisen und Krediten. Alle Aufgaben sind **Kopfrechenaufgaben** mit „glatten“ Zahlen, wie sie am Bankschalter und in der Prüfung vorkommen.

Die App ist eine installierbare Web-App (PWA): Sie läuft in Safari, lässt sich auf den Home-Bildschirm legen, startet dann wie eine normale App im Vollbild und funktioniert auch offline. Ein App-Store-Konto oder ein Mac ist nicht nötig.

## Was die App kann

- **Lernpfad** mit 11 Einheiten und 41 Fertigkeiten. Jede Fertigkeit hat 3 Stufen, die Aufgaben werden langsam schwieriger. Am Ende jeder Einheit wartet ein **Tresor** mit gemischter Wiederholung.
- **Lernkarten**: Vor jeder neuen Fertigkeit erklärt eine Karte den Rechenweg mit Beispiel und Profi-Trick.
- **Lösungswege**: Nach jeder Antwort lässt sich der Rechenweg aufklappen; bei Fehlern wird er automatisch gezeigt.
- **Fehler werden wiederholt**: Eine falsch gelöste Aufgabe kommt am Ende der Lektion als neue, ähnliche Aufgabe zurück.
- **Aufgabentypen**: Ergebnis eintippen (eigene Zifferntastatur mit Komma), Auswahl aus vier Antworten, „Stimmt das?“.
- **Motivation**: XP, Tagesziel (10/20/30/50 XP), Lernserie über Tage, 13 Erfolge, Serie „richtig in Folge“.
- **Training**: Tagestraining (Schwächen kommen öfter dran), Blitzrunde (60 Sekunden), gezieltes Üben jeder Fertigkeit mit Trefferquote.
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

## Aufs iPhone bringen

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
