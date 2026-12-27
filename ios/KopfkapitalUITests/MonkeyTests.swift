import XCTest

// Zufallstest: tippt eine Weile wahllos auf sichtbare Knöpfe. Findet Abstürze, hängende Vollbilder und Sackgassen, an die
// niemand gedacht hat. Der Zufall ist festgelegt, ein Fehler lässt sich also wiederholen.

final class MonkeyTests: XCTestCase {
    /// Kleiner Zufallsgenerator mit festem Anfang
    private struct Dice {
        var s: UInt64
        mutating func roll(_ n: Int) -> Int {
            s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((s >> 33) % UInt64(max(1, n)))
        }
    }

    func testRandomTapsFromPath() { run("path", seed: 1) }
    func testRandomTapsFromStart() { run("onboarding", seed: 2) }

    func testRandomTapsInEnglish() { run("path", seed: 3, language: "en") }
    func testRandomTapsInPolish() { run("path", seed: 4, language: "pl") }

    private func run(_ scene: String, seed: UInt64, language: String = "de", seconds: TimeInterval = 45) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-kkDemo", scene, "-kkBlitz", "8", "-kkLang", language, "-kkGaps"]
        app.launch()
        var dice = Dice(s: seed)
        var trail: [String] = []
        var stuck = 0
        // Texte ohne Übersetzung, die unterwegs zu sehen waren (die App nennt sie als „kk.gaps“)
        var gaps: Set<String> = []
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            // Ein Bild der Oberfläche auf einmal statt einer Anfrage je Knopf: So schafft der Test viel mehr Tipps
            guard let snap = try? app.snapshot() else { continue }
            var all: [(label: String, frame: CGRect)] = []
            collect(snap, into: &all, gaps: &gaps)
            let area = snap.frame.insetBy(dx: 2, dy: 50)
            // Verlässt die App (Safari, Teilen, Einstellungen, Systemfrage zu Mitteilungen) oder bricht nur ab
            let leave = ["GitHub", "Teilen", "Einstellungen öffnen", "Einsetzen", "Erinnerung", "Deutsch", "English", "Polski",
                         "Share", "Open Settings", "Paste", "eminder", "Udostępnij", "Otwórz", "Wklej", "rzypomnie"]
            let rare = ["Lektion beenden", "Beenden", "Zurücksetzen", "zurücksetzen", "Schließen", "Quit", "Reset", "Close", "Zakończ", "Zresetuj", "Zamknij"]
            let taps = all.filter { b in area.contains(CGPoint(x: b.frame.midX, y: b.frame.midY)) && !leave.contains { b.label.contains($0) } }
                .filter { b in !rare.contains { b.label.contains($0) } || dice.roll(8) == 0 }
            guard !taps.isEmpty else {
                stuck += 1
                XCTAssertLessThan(stuck, 25, "Sackgasse: nichts mehr antippbar nach \(trail.suffix(12).joined(separator: " › "))")
                continue
            }
            stuck = 0
            let b = taps[dice.roll(taps.count)]
            trail.append(b.label)
            let p = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: b.frame.midX, dy: b.frame.midY))
            if dice.roll(8) == 0 { p.doubleTap() } else { p.tap() }
            XCTAssertEqual(app.state, .runningForeground, "App beendet nach \(trail.suffix(12).joined(separator: " › "))")
        }
        XCTAssertEqual(gaps.sorted(), [], "Ohne Übersetzung (\(language))")
        print("KKMONKEY \(scene) \(language): \(trail.count) Tipps, zuletzt \(trail.suffix(6).joined(separator: " › "))")
        XCTAssertGreaterThan(trail.count, 10)
    }

    private func collect(_ e: XCUIElementSnapshot, into out: inout [(label: String, frame: CGRect)], gaps: inout Set<String>) {
        if e.identifier == "kk.gaps", e.label != "–", e.label != "…" { gaps.formUnion(e.label.components(separatedBy: " | ")) }
        if e.elementType == .button || e.elementType == .switch, e.isEnabled, e.frame.width > 1 { out.append((e.label, e.frame)) }
        for c in e.children { collect(c, into: &out, gaps: &gaps) }
    }
}
