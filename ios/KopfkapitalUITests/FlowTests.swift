import XCTest

// Oberflächentests im Simulator: tippen die App wie ein Mensch durch.
// Die App läuft dabei im Vorführmodus (nichts wird gespeichert) und verrät die Lösung
// über ein unsichtbares Element „kk.solution“.

final class FlowTests: XCTestCase {
    private var app: XCUIApplication!
    /// Beschriftungen der Lektion in der gerade gewählten Sprache (leer: deutsch)
    private var words: [String: String] = [:]

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        words = [:]
    }

    private func launch(_ scene: String, blitz seconds: Int? = nil, options: [String] = []) {
        app.launchArguments = ["-kkDemo", scene] + (seconds.map { ["-kkBlitz", String($0)] } ?? []) + options
        app.launch()
    }

    // MARK: Helfer

    private func word(_ german: String) -> String { words[german] ?? german }

    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func element(beginningWith text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    // Großzügige Zeiten kosten nichts: Gewartet wird nur, bis das Element da ist (Animationen, Übergänge).
    private func wait(_ e: XCUIElement, _ what: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        if !e.waitForExistence(timeout: timeout) {
            let texts = app.staticTexts.allElementsBoundByIndex.prefix(14).map(\.label).joined(separator: " | ")
            let buttons = app.buttons.allElementsBoundByIndex.prefix(14).map(\.label).joined(separator: " | ")
            photo(what)
            XCTFail("Nicht gefunden: \(what). Sichtbare Texte: \(texts). Knöpfe: \(buttons)", file: file, line: line)
        }
    }

    /// Bild für die Auswertung (der Prüflauf legt es nach ios/screenshots/fehler)
    private func photo(_ what: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = what
        a.lifetime = .keepAlways
        add(a)
    }

    /// Antippen, sobald das Element da ist und Tipps annimmt (nicht mehr unterwegs, verdeckt oder ausgegraut).
    /// `scrolls`: liegt evtl. außerhalb des Bildschirms in einer Liste – dann scrollt XCTest selbst hin.
    private func tap(_ e: XCUIElement, _ what: String, scrolls: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        wait(e, what, file: file, line: line)
        let f = e.frame
        let p = CGPoint(x: f.midX, y: f.midY)
        // Außerhalb des Bildschirms (Liste) scrollt e.tap() selbst hin – dafür nicht erst warten.
        if !scrolls && app.frame.contains(p) && !(e.isHittable && e.isEnabled) {
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true AND enabled == true"), object: e)
            _ = XCTWaiter().wait(for: [ready], timeout: 2)
            // Sichtbar auf dem Bildschirm, laut XCTest aber verdeckt: festhalten, was dort liegt (für die
            // CI-Auswertung), und direkt auf die Mitte tippen.
            if !e.isHittable {
                print("KKDIAG \(what): nicht antippbar bei \(Int(p.x)),\(Int(p.y)) – \(elements(covering: p))")
                e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                return
            }
        }
        e.tap()
    }

    /// Zeilen der Elementbeschreibung, deren Rahmen den Punkt enthält (die letzten liegen meist obenauf).
    private func elements(covering p: CGPoint) -> String {
        var hits: [String] = []
        for line in app.debugDescription.split(separator: "\n") {
            guard let r = line.range(of: "{{") else { continue }
            let nums = line[r.lowerBound...].split(whereSeparator: { !"0123456789.-".contains($0) }).prefix(4).compactMap { Double($0) }
            guard nums.count == 4 else { continue }
            let frame = CGRect(x: nums[0], y: nums[1], width: nums[2], height: nums[3])
            if frame.contains(p) { hits.append(line.trimmingCharacters(in: .whitespaces)) }
        }
        return hits.suffix(10).joined(separator: " | ")
    }

    /// Wartet, bis `a` oder `b` erscheint, und meldet, ob es `a` war (ohne feste Pausen).
    private func appears(_ a: XCUIElement, before b: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        for _ in 0 ..< 60 {
            if a.waitForExistence(timeout: 0.25) { return true }
            if b.exists { return false }
        }
        XCTFail("Nicht gefunden: \(what)", file: file, line: line)
        return false
    }

    /// Aktuelle Aufgabe beantworten (richtig oder absichtlich falsch) und prüfen lassen.
    private func answer(wrong: Bool = false, check: Bool = true) {
        let sol = app.staticTexts["kk.solution"]
        wait(sol, "Lösung der Aufgabe")
        let s = sol.label
        if s.hasPrefix("input:") {
            let v = wrong ? "9999" : String(s.dropFirst(6))
            for ch in v { tap(app.buttons[ch == "," ? word("Komma") : String(ch)].firstMatch, "Taste \(ch)") }
        } else if s.hasPrefix("choice:") {
            let right = String(s.dropFirst(7))
            if wrong {
                let no = [word("Prüfen"), word("Weiter"), word("Lektion beenden"), right]
                let other = app.buttons.allElementsBoundByIndex.first { b in
                    b.frame.minY > 150 && !no.contains(b.label) && !b.label.isEmpty
                }
                tap(other ?? app.buttons[right].firstMatch, "falsche Antwort")
            } else {
                tap(app.buttons[right].firstMatch, "Antwort \(right)")
            }
        } else if s.hasPrefix("tf:") {
            let yes = (s == "tf:1") != wrong
            tap(app.buttons[word(yes ? "Stimmt" : "Stimmt nicht")].firstMatch, "Stimmt-Knopf")
        } else {
            XCTFail("Unbekannte Lösung: \(s)")
        }
        let submit = app.buttons[word("Prüfen")]
        if check, submit.waitForExistence(timeout: 2) { tap(submit, "Prüfen") }
    }

    /// Lektion bis zum Ende spielen; die erste Antwort absichtlich falsch. `result`: woran das Ergebnis zu erkennen ist
    private func playLesson(firstWrong: Bool, result: XCUIElement? = nil) {
        let result = result ?? app.staticTexts[word("Lektion geschafft!")]
        var first = firstWrong
        for _ in 0 ..< 30 {
            answer(wrong: first)
            if first { wait(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", word("Nicht ganz"))).firstMatch, "Rückmeldung „Nicht ganz“") }
            first = false
            let next = app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", word("Weiter"), word("Verstanden"))).firstMatch
            tap(next, "Weiter nach der Rückmeldung")
            // Ergebnis oder nächste Aufgabe („Prüfen“ gibt es nur, solange gefragt wird)
            if appears(result, before: app.buttons[word("Prüfen")], "Ergebnis oder nächste Aufgabe") { return }
        }
        XCTFail("Lektion endet nicht")
    }

    private func quitLesson() {
        tap(app.buttons[word("Lektion beenden")], "Lektion beenden")
        tap(app.alerts.buttons[word("Beenden")], "Beenden im Dialog")
    }

    // MARK: Tests

    /// Erster Start: Einstieg → Lernkarte → erste Lektion (mit Fehler) → Ergebnis, Serie, Erfolg → Lernpfad.
    func testFirstLessonFromOnboarding() {
        launch("onboarding")
        tap(app.buttons["Los geht’s"], "Los geht’s (Begrüßung)")
        wait(app.staticTexts["Wie viel möchtest du täglich üben?"], "Frage nach dem Tagesziel")
        tap(button(containing: "Ernsthaft"), "Tagesziel 30")
        tap(app.buttons["Weiter"], "Weiter (Tagesziel)")
        tap(button(containing: "Ganz von vorne"), "Ganz von vorne")

        wait(app.staticTexts["Neue Fertigkeit"], "Lernkarte vor der ersten Lektion")
        tap(app.buttons["Los geht’s"], "Los geht’s (Lernkarte)")

        playLesson(firstWrong: true)
        wait(app.staticTexts["„Addieren“: Stufe 1 von 3 geschafft."], "Untertitel des Ergebnisses")
        // firstMatch: Solange die Lektion noch hinausgleitet, gibt es zwei Knöpfe „Weiter“
        tap(app.buttons["Weiter"].firstMatch, "Weiter (Ergebnis)")
        wait(app.staticTexts["Serie gestartet!"], "Serien-Bildschirm")
        tap(app.buttons["Weiter"], "Weiter (Serie)")
        wait(app.staticTexts["Neuer Erfolg!"], "Erfolg „Erste Schritte“")
        tap(app.buttons["Super"], "Super (Erfolg)")

        // Zurück im Lernpfad: Tagesziel 30 in der Kopfzeile, erste Fertigkeit auf Stufe 1
        wait(element(beginningWith: "Heute 10 von 30 XP"), "Kopfzeile mit 10 von 30 XP")
        tap(app.buttons["Addieren – Stufe 1 von 3"], "Knoten „Addieren“")
        tap(button(containing: "Lektion 2 starten"), "Lektion 2 starten (Blatt)")
        wait(app.staticTexts["kk.solution"], "zweite Lektion")
        quitLesson()
        wait(app.buttons["Addieren – Stufe 1 von 3"], "Lernpfad nach dem Abbrechen")
    }

    /// Einstieg: vor und zurück, das gewählte Tagesziel bleibt.
    func testOnboardingBack() {
        launch("onboarding")
        tap(app.buttons["Los geht’s"], "Los geht’s (Begrüßung)")
        tap(button(containing: "Ernsthaft"), "Tagesziel 30")
        tap(app.buttons["Weiter"], "Weiter (Tagesziel)")
        wait(button(containing: "Ganz von vorne"), "Einstieg wählen")
        back(to: app.staticTexts["Wie viel möchtest du täglich üben?"], "Tagesziel")
        XCTAssertTrue(button(containing: "Ernsthaft").isSelected, "Tagesziel 30 nicht mehr gewählt")
        back(to: app.buttons["Los geht’s"], "Begrüßung")
    }

    /// „Zurück“ im Einstieg. Getippt wird in die Mitte des gemeldeten Bereichs, so wie VoiceOver und Sprachsteuerung es tun:
    /// Der Knopf darf deshalb nicht den ganzen Kopf samt Fortschrittsbalken umfassen.
    private func back(to target: XCUIElement, _ what: String, line: UInt = #line) {
        let b = app.buttons["Zurück"]
        wait(b, "Zurück (\(what))", line: line)
        XCTAssertLessThan(b.frame.width, 60, "„Zurück“ ist breiter als der Pfeil", line: line)
        tap(b, "Zurück (\(what))", line: line)
        wait(target, "nach „Zurück“: \(what)", line: line)
    }

    /// Training, Wissen und Profil mit vorhandenem Lernstand.
    func testTabs() {
        launch("path")
        tap(app.tabBars.buttons["Training"], "Tab Training")
        tap(button(containing: "Tagestraining"), "Tagestraining")
        answer()
        tap(app.buttons.matching(NSPredicate(format: "label == 'Weiter' OR label == 'Verstanden'")).firstMatch, "Weiter")
        quitLesson()

        tap(app.tabBars.buttons["Wissen"], "Tab Wissen")
        wait(app.textFields["Lernkarten durchsuchen"], "Suchfeld")
        tap(button(containing: "Grundlagen"), "Einheit Grundlagen aufklappen")
        tap(button(containing: "Addieren"), "Lernkarte Addieren")
        wait(app.staticTexts["Lernkarte"], "Lernkarte")
        tap(app.buttons["Schließen"].firstMatch, "Lernkarte schließen")

        tap(app.tabBars.buttons["Profil"], "Tab Profil")
        wait(app.staticTexts["Dein Fortschritt"], "Profil")
        wait(element(beginningWith: "Lernserie: 7\u{A0}Tage, Rekord"), "Kachel Lernserie")
        tap(app.segmentedControls.buttons["50"], "Tagesziel 50", scrolls: true)
        wait(element(beginningWith: "Heute 10 von 50 XP"), "Kopfzeile mit neuem Tagesziel")

        tap(app.tabBars.buttons["Statistik"], "Tab Statistik")
        wait(element(beginningWith: "Lernzeit:"), "Kachel Lernzeit")
        wait(element(beginningWith: "Ø Antwortzeit:"), "Kachel Antwortzeit")
        tap(app.segmentedControls.buttons["30 Tage"], "Zeitraum 30 Tage")
        wait(app.staticTexts["Pfeile: Vergleich mit den 30 Tagen davor."], "Vergleich mit dem Monat davor")
        tap(app.segmentedControls.buttons["Gesamt"], "Zeitraum Gesamt")
        wait(element(beginningWith: "Lerntage:"), "Kachel Lerntage")
    }

    /// Wissen: suchen, Lernkarte öffnen, üben; danach stehen die Treffer noch da. Formelsammlung führt zur Karte.
    func testSearch() {
        launch("path")
        tap(app.tabBars.buttons["Wissen"], "Tab Wissen")
        let field = app.textFields["Lernkarten durchsuchen"]
        tap(field, "Suchfeld")
        field.typeText("kopfrechn")
        tap(app.buttons["Suche löschen"], "Suche löschen")
        field.typeText("einmaleins\n")
        tap(button(containing: "Multiplizieren"), "Treffer „Multiplizieren“")
        wait(app.staticTexts["Lernkarte"], "Lernkarte")
        tap(button(containing: "Jetzt üben"), "Jetzt üben")
        wait(app.staticTexts["kk.solution"], "Lektion")
        quitLesson()
        wait(button(containing: "Multiplizieren"), "Treffer nach dem Üben")

        tap(app.buttons["Suche löschen"], "Suche löschen")
        tap(app.segmentedControls.buttons["Formeln"], "Formelsammlung")
        tap(button(containing: "Mal 5, 25 und 50: "), "Formeln „Mal 5, 25 und 50“")
        wait(app.staticTexts["Lernkarte"], "Lernkarte")
    }

    /// Tagesaufgaben und Wochenrückblick: Leiste und Hinweis im Lernpfad, beide Blätter, Rückblick in der Statistik, Jubel.
    func testQuestsAndWeek() {
        launch("week")
        tap(button(containing: "von 3 geschafft"), "Leiste „Tagesaufgaben“")
        wait(element(beginningWith: "Jede Lektion zählt mit."), "Blatt „Tagesaufgaben“")
        tap(app.buttons["Fertig"], "Fertig (Tagesaufgaben)")
        tap(app.buttons["Dein Wochenrückblick ist da"], "Hinweis auf den Rückblick")
        wait(app.staticTexts["Deine Woche"], "Rückblick")
        wait(element(beginningWith: "Lerntage:"), "Kachel Lerntage")
        tap(app.buttons["Fertig"], "Fertig (Rückblick)")
        XCTAssertFalse(app.buttons["Dein Wochenrückblick ist da"].waitForExistence(timeout: 1), "Hinweis kommt wieder")
        tap(app.tabBars.buttons["Statistik"], "Tab Statistik")
        tap(button(containing: "Wochenrückblick"), "Rückblick in der Statistik", scrolls: true)
        wait(app.staticTexts["Deine Woche"], "Rückblick aus der Statistik")

        launch("quests")
        wait(app.staticTexts["Alles erledigt!"], "alle drei geschafft")
        tap(app.buttons["Weiter"], "Weiter (Tagesaufgaben)")
        wait(button(containing: "3 von 3 geschafft"), "Leiste mit drei geschafften Aufgaben")
    }

    /// Blitzrunde: drei richtige Antworten zählen als drei Punkte. (Lange Runde: Der Simulator tippt langsam.)
    func testBlitz() {
        launch("path", blitz: 300)
        tap(app.tabBars.buttons["Training"], "Tab Training")
        tap(button(containing: "Blitzrunde"), "Blitzrunde")
        for _ in 0 ..< 3 {
            answer(check: false)
            tap(app.buttons["OK"], "OK (Blitzrunde)")
        }
        wait(element(beginningWith: "Punkte: 3"), "3 Punkte")
        quitLesson()
    }

    /// Blitzrunde: Nach Ablauf der Zeit kommt das Ergebnis von selbst, danach geht es zurück ins Training.
    func testBlitzEnds() {
        launch("path", blitz: 8)
        tap(app.tabBars.buttons["Training"], "Tab Training")
        tap(button(containing: "Blitzrunde"), "Blitzrunde")
        wait(app.staticTexts["Zeit um!"], "Ergebnis nach Ablauf der Zeit", timeout: 30)
        tap(app.buttons["Weiter"], "Weiter (Ergebnis)")
        wait(button(containing: "Tagestraining"), "zurück im Training")
    }

    /// Probeprüfung: keine Rückmeldung unterwegs, am Ende Note und alle Fehler mit Lösungsweg.
    func testExam() {
        launch("train")
        tap(button(containing: "Probeprüfung"), "Kachel „Probeprüfung“")
        wait(app.staticTexts["Aufgabe 1 von 20"], "Zähler 1 von 20")
        answer(wrong: true, check: false)
        tap(app.buttons["Weiter"], "Weiter (Probeprüfung)")
        wait(app.staticTexts["Aufgabe 2 von 20"], "gleich die nächste Aufgabe")
        XCTAssertFalse(app.buttons["Verstanden"].exists, "Rückmeldung in der Probeprüfung")
        tap(app.buttons["Lektion beenden"], "Beenden")
        tap(app.alerts.buttons["Abbrechen"], "Abbrechen im Dialog")
        wait(button(containing: "Tagestraining"), "zurück im Training")

        // Kurz vor Schluss, bisher drei Fehler: einer kommt dazu
        launch("exam")
        answer(check: false)
        tap(app.buttons["Weiter"], "Weiter (Aufgabe 19)")
        wait(app.staticTexts["Aufgabe 20 von 20"], "letzte Aufgabe")
        answer(wrong: true, check: false)
        tap(app.buttons["Weiter"], "Weiter (Aufgabe 20)")
        wait(app.staticTexts["Note 3: befriedigend!"], "Note")
        tap(app.buttons["4 Fehler ansehen"], "Fehler ansehen")
        wait(element(beginningWith: "Deine Antwort:"), "eigene Antwort im Blatt")
        wait(element(beginningWith: "Richtig:"), "richtige Antwort im Blatt")
        tap(app.buttons["Fertig"], "Fertig")
        tap(app.buttons["Weiter"].firstMatch, "Weiter (Ergebnis)")
        XCTAssertFalse(app.staticTexts["Note 3: befriedigend!"].waitForExistence(timeout: 1), "Ergebnis geht nicht weg")
    }

    /// Tipp: zeigt den ersten Schritt, die Antwort bleibt möglich, die nächste Aufgabe beginnt ohne Tipp.
    func testHint() {
        launch("lesson")
        XCTAssertFalse(app.staticTexts["1."].exists, "Tipp ist schon offen")
        tap(app.buttons["Tipp zeigen"], "Tipp zeigen")
        wait(app.staticTexts["1."], "erster Schritt")
        wait(app.buttons["Nächsten Schritt zeigen"], "Knopf für den nächsten Schritt")
        // Die Lösung ist im Vorführmodus schon eingetippt
        tap(app.buttons["Prüfen"], "Prüfen")
        tap(app.buttons["Weiter"].firstMatch, "Weiter nach der Rückmeldung")
        wait(app.buttons["Tipp zeigen"], "nächste Aufgabe ohne Tipp")
        XCTAssertFalse(app.staticTexts["1."].exists, "Tipp steht noch da")
        quitLesson()
    }

    /// Unterbrochene Lektion: Der Lernpfad bietet sie an, sie geht an derselben Stelle weiter; verwerfen geht auch.
    func testResumeLesson() {
        launch("resume")
        let card = button(containing: "Weitermachen")
        wait(card, "Karte „Weitermachen?“")
        XCTAssertTrue(card.label.contains("2 von 8 Aufgaben"), card.label)
        tap(card, "Karte „Weitermachen?“")
        playLesson(firstWrong: false, result: app.staticTexts["Gut geübt!"])
        let on = app.buttons.matching(NSPredicate(format: "label == 'Weiter' OR label == 'Super'")).firstMatch
        for _ in 0 ..< 5 where on.waitForExistence(timeout: 2) { tap(on, "Weiter nach dem Ergebnis") }
        XCTAssertFalse(card.waitForExistence(timeout: 1), "Karte ist noch da, obwohl die Lektion fertig ist")

        launch("resume")
        tap(app.buttons["Lektion verwerfen"], "Lektion verwerfen")
        tap(app.alerts.buttons["Behalten"], "Behalten im Dialog")
        tap(app.buttons["Lektion verwerfen"], "Lektion verwerfen")
        tap(app.alerts.buttons["Verwerfen"], "Verwerfen im Dialog")
        XCTAssertFalse(card.waitForExistence(timeout: 1), "Karte ist noch da, obwohl die Lektion verworfen ist")
    }

    /// Fehler-Training: vier offene Fehler richtig lösen, danach ist die Kachel weg.
    func testMistakes() {
        launch("train")
        let card = button(containing: "Fehler wiederholen")
        tap(card, "Kachel „Fehler wiederholen“")
        playLesson(firstWrong: false, result: app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Zeit'")).firstMatch)
        tap(app.buttons["Weiter"].firstMatch, "Weiter (Ergebnis)")
        wait(button(containing: "Tagestraining"), "zurück im Training")
        XCTAssertFalse(card.waitForExistence(timeout: 1), "Kachel ist noch da, obwohl alle Fehler erledigt sind")
    }

    /// Eigenes Training: Einheit wählen, spielen, danach mit einem Tipp dasselbe noch einmal.
    func testCustomTraining() {
        launch("train")
        tap(button(containing: "Eigenes Training"), "Karte „Eigenes Training“", scrolls: true)
        wait(app.buttons["Wähle mindestens ein Thema"], "Blatt ohne Auswahl")
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Grundlagen' AND NOT label CONTAINS 'einzelne'")).firstMatch, "Einheit Grundlagen")
        tap(app.buttons["Leicht"], "Schwierigkeit „Leicht“")
        // Grundlagen sind im Vorführstand gemeistert: Leichte Aufgaben zählen halb
        tap(button(containing: "+5 XP"), "Starten")
        playLesson(firstWrong: true, result: app.staticTexts["Eigenes Training geschafft!"])
        // Danach können noch Tagesziel oder Erfolge kommen
        let again = button(containing: "Nochmal starten")
        for _ in 0 ..< 4 where !again.waitForExistence(timeout: 1.5) {
            tap(app.buttons.matching(NSPredicate(format: "label == 'Weiter' OR label == 'Super'")).firstMatch, "Weiter (Ergebnis)")
        }
        tap(again, "Nochmal starten", scrolls: true)
        wait(app.staticTexts["kk.solution"], "Lektion mit derselben Auswahl")
        quitLesson()
        wait(button(containing: "Tagestraining"), "zurück im Training")
    }

    /// Akku: Auf einem ruhenden Bildschirm rechnet die App so gut wie nichts (gemessen von `DemoProbe`).
    func testRestingScreensAreIdle() {
        for scene in ["path", "lesson"] {
            launch(scene, options: ["-kkLively", "-kkProbe"])
            // Bis die Messung fertig ist, nichts abfragen: Jede Abfrage kostet die App Rechenzeit
            Thread.sleep(forTimeInterval: 48)
            let probe = app.staticTexts["kk.probe"]
            wait(probe, "Messwert \(scene)")
            if Int(probe.label) == nil { Thread.sleep(forTimeInterval: 5) }
            guard let ms = Int(probe.label) else { return XCTFail("Messung nicht fertig: \(scene)") }
            print("KKPROBE \(scene): \(ms) ms in 5 s")
            XCTAssertLessThan(ms, 500, "\(scene) rechnet in Ruhe zu viel")
        }
    }

    /// Sprache wechseln, so oft man will: Dreißigmal reihum im Profil, und die App reagiert jedes Mal gleich wieder.
    func testSwitchingLanguages() {
        launch("profile", options: ["-kkSwitch", "30", "-kkGaps"])
        // Während die App selbst umschaltet, nichts abfragen: Jede Abfrage hält sie auf
        Thread.sleep(forTimeInterval: 45)
        let result = app.staticTexts["kk.switch"]
        wait(result, "Messwert", timeout: 60)
        for _ in 0 ..< 24 where !result.label.contains("/") { Thread.sleep(forTimeInterval: 5) }
        let ms = result.label.split(separator: "/").compactMap { Int($0) }
        guard ms.count == 2 else { return XCTFail("Umschalten nicht fertig") }
        print("KKPROBE Sprache wechseln: \(ms[0]) ms Rechenzeit, höchstens \(ms[1]) ms")
        // Ein Intel-Mac rechnet im Simulator um ein Mehrfaches langsamer als ein iPhone
        XCTAssertLessThan(ms[0], 1500, "Umschalten kostet zu viel Rechenzeit")
        XCTAssertLessThan(ms[1], 4000, "Ein Wechsel kostet viel mehr Rechenzeit als die anderen")
        // Dreißig Wechsel durch drei Sprachen: wieder Deutsch, und die Auswahl lässt sich antippen
        tap(app.buttons["Polski"], "Polski (Einstellungen)", scrolls: true)
        wait(app.tabBars.buttons["Nauka"], "Tab-Leiste auf Polnisch")
        checkGaps("Polnisch")
    }

    /// Zurücksetzen: Nach dem Dialog kommt der Einstieg, und danach geht es ganz von vorne los.
    func testReset() {
        launch("profile")
        let reset = app.buttons["Fortschritt zurücksetzen"]
        for _ in 0 ..< 14 where !reset.isHittable { app.swipeUp() }
        tap(reset, "Fortschritt zurücksetzen", scrolls: true)
        tap(app.alerts.buttons["Zurücksetzen"], "Zurücksetzen im Dialog")
        tap(app.buttons["Los geht’s"], "Los geht’s (Begrüßung nach dem Zurücksetzen)")
        tap(app.buttons["Weiter"], "Weiter (Tagesziel)")
        tap(button(containing: "Ganz von vorne"), "Ganz von vorne")
        wait(app.staticTexts["Neue Fertigkeit"], "Lernkarte vor der ersten Lektion")
        tap(app.buttons["Schließen"].firstMatch, "Lernkarte schließen")
        wait(app.buttons["Addieren – Stufe 0 von 3"], "Lernpfad beginnt wieder vorne")
    }

    /// „Das ist neu“ nach einem Update: schließen und im Profil noch einmal nachlesen.
    func testNews() {
        launch("news")
        wait(app.staticTexts["Das ist neu"], "Neuerungen nach dem Update")
        tap(app.buttons["Alles klar"], "Alles klar")
        tap(app.tabBars.buttons["Profil"], "Tab Profil")
        let again = button(containing: "Was ist neu?")
        for _ in 0 ..< 14 where !again.isHittable { app.swipeUp() }
        tap(again, "Was ist neu? im Profil", scrolls: true)
        wait(app.staticTexts["Das ist neu"], "Neuerungen aus dem Profil")
        tap(app.buttons["Alles klar"], "Alles klar (Profil)")
        tap(app.tabBars.buttons["Lernen"], "Tab Lernen")
    }

    /// Sprachen: Tagesziel wählen, zurück, auf der ersten Seite Englisch wählen und die erste Lektion spielen, im Profil auf Polnisch umstellen,
    /// alle Tabs ansehen und trainieren. Kein gezeigter Text darf ohne Übersetzung sein.
    func testEnglishAndPolish() {
        launch("onboarding", options: ["-kkGaps"])
        // Erst umstellen, wenn das Tagesziel schon gewählt ist: Es bleibt (siehe Kopfzeile unten)
        tap(app.buttons["Los geht’s"], "Los geht’s (Begrüßung)")
        tap(button(containing: "Ernsthaft"), "Tagesziel 30")
        back(to: app.buttons["Los geht’s"], "Begrüßung")
        tap(app.buttons["English"], "English (erste Seite)")
        words = ["Komma": "Decimal point", "Prüfen": "Check", "Weiter": "Continue", "Verstanden": "Got it", "Stimmt": "True", "Stimmt nicht": "False",
                 "Nicht ganz": "Not quite", "Lektion geschafft!": "Lesson complete!", "Lektion beenden": "Quit lesson", "Beenden": "Quit"]
        tap(app.buttons["Let’s go"], "Let’s go (Begrüßung)")
        wait(app.staticTexts["How much would you like to practise each day?"], "Tagesziel auf Englisch")
        tap(app.buttons["Continue"], "Continue (Tagesziel)")
        tap(button(containing: "From the beginning"), "Ganz von vorne")
        wait(app.staticTexts["New skill"], "Lernkarte auf Englisch")
        tap(app.buttons["Let’s go"], "Let’s go (Lernkarte)")
        playLesson(firstWrong: true)
        tap(app.buttons["Continue"].firstMatch, "Continue (Ergebnis)")
        wait(app.staticTexts["Streak started!"], "Serien-Bildschirm auf Englisch")
        tap(app.buttons["Continue"], "Continue (Serie)")
        tap(app.buttons["Great"], "Great (Erfolg)")
        wait(element(beginningWith: "Today: 10\u{A0}of 30\u{A0}XP"), "Kopfzeile auf Englisch")
        checkGaps("Englisch")

        tap(app.tabBars.buttons["Profile"], "Tab Profile")
        let polish = app.buttons["Polski"]
        for _ in 0 ..< 12 where !polish.isHittable { app.swipeUp() }
        tap(polish, "Polski (Einstellungen)", scrolls: true)
        words = ["Komma": "Przecinek", "Prüfen": "Sprawdź", "Weiter": "Dalej", "Verstanden": "Rozumiem", "Stimmt": "Prawda", "Stimmt nicht": "Fałsz",
                 "Nicht ganz": "Nie do końca", "Lektion beenden": "Zakończ lekcję", "Beenden": "Zakończ"]
        wait(app.tabBars.buttons["Nauka"], "Tab-Leiste auf Polnisch")
        let stays = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: polish)
        XCTAssertEqual(XCTWaiter().wait(for: [stays], timeout: 5), .completed, "Nach dem Umstellen sind die Einstellungen nicht mehr zu sehen")
        tap(app.tabBars.buttons["Statystyki"], "Tab Statystyki")
        wait(element(beginningWith: "Czas nauki:"), "Kachel Lernzeit auf Polnisch")
        tap(app.tabBars.buttons["Wiedza"], "Tab Wiedza")
        let field = app.textFields["Szukaj w\u{A0}kartach wiedzy"]
        tap(field, "Suchfeld auf Polnisch")
        field.typeText("odsetki\n")
        tap(app.tabBars.buttons["Trening"], "Tab Trening")
        tap(button(containing: "Trening dnia"), "Tagestraining auf Polnisch")
        for k in 0 ..< 4 {
            answer(wrong: k == 0)
            tap(app.buttons.matching(NSPredicate(format: "label == 'Dalej' OR label == 'Rozumiem'")).firstMatch, "Weiter auf Polnisch")
        }
        quitLesson()
        wait(app.tabBars.buttons["Trening"], "zurück im Training")
        checkGaps("Polnisch")
    }

    /// Die App nennt über „-kkGaps“ jeden gezeigten Text ohne Übersetzung.
    private func checkGaps(_ language: String) {
        let gaps = app.staticTexts["kk.gaps"].firstMatch
        wait(gaps, "Liste fehlender Übersetzungen")
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != '…'"), object: gaps)
        _ = XCTWaiter().wait(for: [ready], timeout: 3)
        XCTAssertEqual(gaps.label, "–", "\(language): ohne Übersetzung")
    }

    /// Sicherung: Code kopieren, ungültigen Code ablehnen.
    func testBackup() {
        launch("profile")
        let copy = app.buttons["Kopieren"]
        for _ in 0 ..< 12 where !copy.isHittable { app.swipeUp() }
        tap(copy, "Sicherungscode kopieren", scrolls: true)
        wait(app.staticTexts["Sicherungscode kopiert"], "Hinweis „kopiert“")
        tap(app.buttons["Sicherungscode einfügen"], "Sicherungscode einfügen", scrolls: true)
        let field = app.textViews["Sicherungscode"]
        tap(field, "Eingabefeld")
        field.typeText("KK1:kaputt")
        for _ in 0 ..< 3 where !app.buttons["Fortschritt übernehmen"].isHittable { app.swipeUp() }
        tap(app.buttons["Fortschritt übernehmen"], "Fortschritt übernehmen", scrolls: true)
        tap(app.alerts.buttons["Übernehmen"], "Übernehmen im Dialog")
        wait(app.alerts["Das hat nicht geklappt"], "Fehlermeldung bei kaputtem Code")
        tap(app.alerts.buttons["OK"], "OK")
    }
}
