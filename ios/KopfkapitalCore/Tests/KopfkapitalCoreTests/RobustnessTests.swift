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

    /// Ein einzelner beschädigter Eintrag im Sicherungscode verwarf den ganzen Fortschritt der Fertigkeiten bzw. alle Tage.
    func testOneDamagedEntryDoesNotDropTheOthers() throws {
        let json = #"{"v":1,"createdAt":"kaputt","skills":{"add":{"lv":2,"c":9,"t":8},"sub":"kaputt","mul":{"lv":1,"c":-4,"t":-1}},"reviews":{"u1":"2026-01-02","u2":7},"days":{"2026-01-03":{"xp":20,"n":2},"2026-01-02":{"xp":-5,"n":1},"2026-01-04":[],"gestern":{"xp":99}},"ach":{"first":"2026-01-02","xp500":null},"perfect":-3}"#
        let s = try AppState.importCode(code(json))
        XCTAssertEqual(s.skills.keys.sorted(), ["add", "mul"])
        XCTAssertEqual(s.skillLv("add"), 2)
        XCTAssertEqual(s.skills["add"]?.currentAcc, 1, "nie mehr als 100 %")
        XCTAssertEqual(s.skills["mul"]?.t, 0)
        XCTAssertEqual(s.reviews, ["u1": "2026-01-02"])
        XCTAssertEqual(s.days.keys.sorted(), ["2026-01-02", "2026-01-03"])
        XCTAssertEqual(s.totalXP, 20)
        XCTAssertEqual(s.ach, ["first": "2026-01-02"])
        XCTAssertEqual(s.perfect, 0)
        XCTAssertEqual(s.createdAt, "2026-01-02", "unlesbares Startdatum: der erste Lerntag")
    }

    /// Tagesziel 0 oder negativ: Der Ring wäre immer voll und „Tagesziel erreicht“ käme nie.
    func testInvalidGoalFallsBackToDefault() throws {
        for (g, want) in [("0", 20), ("-10", 20), ("100000", 20), ("30", 30), ("\"50\"", 50)] {
            XCTAssertEqual(try AppState.importCode(code(#"{"v":1,"settings":{"goal":\#(g)}}"#)).settings.goal, want, g)
        }
    }

    /// Training richtet sich nach den letzten Antworten: Wer eine Schwäche aufgeholt hat, übt bald anderes.
    func testTrainingFollowsRecentAnswers() {
        var s = AppState(today: "2026-03-01")
        s.setSkillLevel("add", 3)
        for _ in 0 ..< 20 { s.recordAnswer("add", false, ms: 9000, today: "2026-03-02") }
        let weak = LessonSession.trainPool(s, today: "2026-03-02")[0].w
        XCTAssertEqual(weak, 4, accuracy: 1e-9)
        for _ in 0 ..< 10 { s.recordAnswer("add", true, ms: 4000, today: "2026-03-02") }
        XCTAssertEqual(LessonSession.trainPool(s, today: "2026-03-02")[0].w, 1, accuracy: 1e-9)
    }

    /// Schnelle Datumsrechnung: Tag für Tag dasselbe Ergebnis wie der Kalender (1900–2150, auch Schaltjahre).
    func testDayNumbersMatchTheCalendar() {
        let cal = Day.calendar
        var date = Day.parse("1900-01-01")
        let first = Day.number("1900-01-01")!
        XCTAssertEqual(Day.number("1970-01-01"), 0)
        for k in 0 ..< 91_676 {
            let c = cal.dateComponents([.year, .month, .day, .weekday], from: date)
            let two = { (v: Int) in v < 10 ? "0\(v)" : "\(v)" }
            let s = "\(c.year!)-\(two(c.month!))-\(two(c.day!))"
            guard Day.number(s) == first + k, Day.string(first + k) == s, Day.weekday(s) == c.weekday! - 1 else {
                return XCTFail("Abweichung am \(s): \(Day.number(s) ?? -1), \(Day.string(first + k))")
            }
            date = cal.date(byAdding: .day, value: 1, to: date)!
        }
        XCTAssertEqual(Day.str(date), "2151-01-01")
        for bad in ["", "2026-1-05", "2026-13-01", "2026-02-29", "2026-04-31", "2026-00-10", "abcd-ef-gh", "2026/01/05", "2026-01-05 "] {
            XCTAssertNil(Day.number(bad), bad)
        }
        XCTAssertEqual(Day.add("2028-02-28", 1), "2028-02-29")
        XCTAssertEqual(Day.add("2027-01-01", -1), "2026-12-31")
    }
}
