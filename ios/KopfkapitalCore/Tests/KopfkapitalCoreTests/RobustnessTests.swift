import Foundation
import XCTest
@testable import KopfkapitalCore

// Fehler aus der Fehlersuche: jeweils erst als Test festgehalten, dann behoben.

/// Erste Zahl nach der Marke, deutsch geschrieben („12.000“, „358,33“).
func number(after marker: String, in s: String, last: Bool = false) -> Double {
    guard let r = last ? s.range(of: marker, options: .backwards) : s.range(of: marker) else { return .nan }
    return parseInput(String(s[r.upperBound...].prefix { "0123456789.,".contains($0) }))
}

final class RobustnessTests: XCTestCase {
    override func tearDown() { Rand.setSeed(nil) }

    private func code(_ json: String) -> String { "KK1:" + Data(json.utf8).base64EncodedString() }

    /// Riesige Zahlen in einem Sicherungscode oder Speicherstand: `Int(…)` lief über, die App stürzte ab.
    func testHugeNumbersInBackupDoNotCrash() throws {
        let json = #"{"v":1,"updatedAt":1e300,"resetAt":-1e19,"perfect":9.3e18,"blitzBest":"1e400","settings":{"goal":1e20,"reminderHour":1e30},"skills":{"add":{"lv":1e20,"c":3,"t":4}},"days":{"2026-01-01":{"xp":1e19,"n":2}}}"#
        let s = try AppState.importCode(code(json))
        XCTAssertEqual(s.updatedAt, 0)
        XCTAssertEqual(s.resetAt, 0)
        XCTAssertEqual(s.perfect, 0)
        XCTAssertEqual(s.blitzBest, 0)
        XCTAssertEqual(s.settings.goal, 20)
        XCTAssertEqual(s.settings.reminderHour, 19)
        XCTAssertEqual(s.skills["add"]?.c, 3)
        XCTAssertEqual(s.days["2026-01-01"]?.xp, 0)
        XCTAssertEqual(s.days["2026-01-01"]?.n, 2)
        XCTAssertNotNil(AppState.from(json: Data(json.utf8)))
    }

    /// Negative Stufe aus einem fremden Stand: Die nächste Lektion startete mit Stufe −1 und stürzte im Generator ab.
    func testNegativeSkillLevelIsIgnored() throws {
        let s = try AppState.importCode(code(#"{"v":1,"skills":{"add":{"lv":-2,"c":1,"t":1}}}"#))
        XCTAssertEqual(s.skillLv("add"), 0)
        guard s.skillLv("add") >= 0 else { return }
        XCTAssertEqual(LessonSession.skillLesson("add", state: s).lv, 1)
    }

    /// Kreditkosten (rate, Stufe 2/3): Bei 36 Raten war die Grundrate krumm (12.000 € : 36 = 333,33… €).
    /// Die Aufgabe zeigte die gerundete Rate, die Lösung rechnete ungerundet: Wer mit den angezeigten
    /// Zahlen rechnete (36 · 358,33 € − 12.000 € = 899,88 €), wurde falsch bewertet.
    func testCreditCostsFitTheShownRate() {
        var n36 = 0
        for seed in 1 ... 600 {
            for lv in 2 ... 3 {
                Rand.setSeed(seed * 31 + lv)
                let r = Curriculum.skills["rate"]!.generate(lv)
                guard r.q == "Wie hoch sind die Kreditkosten insgesamt?", let story = r.story, let a = r.a else { continue }
                let K = number(after: "Kredit über ", in: story)
                let n = number(after: " mit ", in: story)
                let rate = number(after: " zu je ", in: story)
                XCTAssertEqual(n * rate - K, a, accuracy: 1e-6, story)
                if n == 36 { n36 += 1 }
            }
        }
        XCTAssertGreaterThan(n36, 20)
    }

    /// Aktienkurs aus der Dividende (akt, Stufe 3): Der Lösungsweg rundete den Wert für 1 % auf Cent
    /// („1 % = 3 € : 8 = 0,38 €“, danach „100 % = 37,50 €“) – die Schritte passten nicht zusammen.
    func testStockPriceStepsAreExact() {
        var odd = 0
        for seed in 1 ... 1500 {
            Rand.setSeed(seed)
            let r = Curriculum.skills["akt"]!.generate(3)
            guard r.q == "Wie hoch ist der Aktienkurs?", let a = r.a, r.steps.count == 3 else { continue }
            let onePct = number(after: " = ", in: r.steps[1], last: true)
            XCTAssertEqual(onePct * 100, a, accuracy: 1e-6, r.steps.joined(separator: " | "))
            if !hasMaxDec(onePct, 2) { odd += 1 }
        }
        XCTAssertGreaterThan(odd, 0)
    }

    /// Nach dem letzten „Weiter“ sprang die Lektion zurück in die Eingabe: Beim Ausblenden war kurz die
    /// letzte Aufgabe mit Ziffernblock zu sehen, und Tipper landeten noch in der fertigen Lektion.
    func testFinishedLessonAcceptsNoMoreInput() {
        Rand.setSeed(42)
        var l = LessonSession.skillLesson("add", state: AppState(today: "2026-03-02"))
        var finished = false
        var rounds = 0
        while !finished && rounds < 20 {
            let q = l.question
            switch q.type {
            case .input: l.input = js(q.answer!).replacingOccurrences(of: ".", with: ",")
            case .choice: l.choose(.index(q.correctIndex!))
            case .tf: l.choose(.bool(q.correctBool!))
            }
            XCTAssertEqual(l.submit(), .feedback(ok: true))
            finished = l.next()
            rounds += 1
        }
        XCTAssert(finished)
        XCTAssertEqual(l.phase, .feedback)
        let q = l.question.id
        let typed = l.input
        l.key("5")
        XCTAssertEqual(l.input, typed)
        XCTAssertNil(l.submit())
        XCTAssert(l.next(), "bleibt zu Ende, auch bei einem zweiten Tipp auf „Weiter“")
        XCTAssertEqual(l.question.id, q)
        XCTAssertEqual(l.right, 8)
    }

    /// Eingaben, wie sie der Ziffernblock oder ein eingefügter Text liefern kann.
    func testParseInputEdgeCases() {
        XCTAssertEqual(parseInput("5,"), 5)
        XCTAssertEqual(parseInput(",5"), 0.5)
        XCTAssertEqual(parseInput("0,50"), 0.5)
        XCTAssertEqual(parseInput("007"), 7)
        XCTAssertEqual(parseInput(" 1.234,5 \n"), 1234.5)
        XCTAssert(parseInput("-").isNaN)
        XCTAssert(parseInput(",").isNaN)
        XCTAssert(parseInput("").isNaN)
        XCTAssert(parseInput("1 234").isNaN)
        XCTAssert(parseInput("1,2,3").isNaN)
        XCTAssertFalse(parseInput("99999999999999999999999999").isNaN)
    }

    /// „1 Monat“ statt „1 Monate“ – aber „21 Tage“, „0,1 Prozentpunkte“ und „1 Tagen“ bleiben.
    func testSingularAfterOne() {
        XCTAssertEqual(singular("Antwort: 1\u{A0}Monate"), "Antwort: 1\u{A0}Monat")
        XCTAssertEqual(singular("1 Teile: 200 €"), "1 Teil: 200 €")
        XCTAssertEqual(singular("+ 1 Prozentpunkte"), "+ 1 Prozentpunkt")
        for same in ["21 Tage", "0,1 Prozentpunkte", "1 Tagen", "11 Jahre", "1.001 Raten", "2 Raten"] {
            XCTAssertEqual(singular(same), same)
        }
    }
}
