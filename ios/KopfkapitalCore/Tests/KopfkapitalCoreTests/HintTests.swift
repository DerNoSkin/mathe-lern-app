import Foundation
import XCTest
@testable import KopfkapitalCore

// Tipps in der Lektion: welche Schritte sie zeigen und was sie kosten. Gegenstück zu tests/hints.test.mjs.

/// Aktuelle Aufgabe beantworten
func respond(_ l: inout LessonSession, _ right: Bool) {
    let q = l.question
    switch q.type {
    case .input: for c in right ? js(q.answer!).replacingOccurrences(of: ".", with: ",") : "9999999" { l.key(String(c)) }
    case .choice: l.choose(.index(right ? q.correctIndex! : (q.correctIndex! + 1) % q.options!.count))
    case .tf: l.choose(.bool(right ? q.correctBool! : !q.correctBool!))
    }
}

final class HintTests: XCTestCase {
    override func tearDown() { Rand.setSeed(nil) }

    private func hints(_ prompt: String, _ answerText: String, _ steps: [String], type: Question.Kind = .input, correct: Bool? = nil, expr: Bool = true) -> [String] {
        Question(id: 0, skill: "add", level: 1, story: "", prompt: prompt, unit: "", expr: expr, steps: steps, type: type, label: "",
                 correctBool: correct, answerText: answerText).hints
    }

    func testHintsShowTheWayButNotTheResult() {
        XCTAssertEqual(hints("20 % von 50 €", "10 €", ["10 % = 5 €", "20 % = 2 · 5 € = 10 €"]), ["10 % = 5 €", "20 % = 2 · 5 € = … €"])
        XCTAssertEqual(hints("375 : 1,25", "300", ["1.500 : 5 = 300", "Probe: 300 · 1,25 = 375"]), ["1.500 : 5 = …"])
        XCTAssertEqual(hints("6 · 8", "48", ["6 · 8 = 48", "Kleines Einmaleins"]), [])
        XCTAssertEqual(hints("16 : 4", "4", ["4 · 4 = 16", "also 16 : 4 = 4"]), ["4 · … = 16"])
        XCTAssertEqual(hints("6 Leute brauchen 5 Stunden. Wie lange brauchen 5?", "6 Std.", ["1 bräuchte 6 · 5 = 30 Stunden", "30 : 5 = 6 Stunden"]),
                       ["1 bräuchte 6 · 5 = 30 Stunden", "30 : 5 = … Stunden"])
        XCTAssertEqual(hints("Kunde kauft Devisen", "Geldkurs", ["Die Bank verkauft sie", "Es gilt der Geldkurs"], type: .choice), ["Die Bank verkauft sie"])
        XCTAssertEqual(hints("28 : 4 = 7", "Stimmt", ["4 · 7 = 28", "also 28 : 4 = 7"], type: .tf, correct: true), ["4 · … = 28"])
        // Plausibilitätscheck: gleich viele Tipps, ob es stimmt oder nicht
        XCTAssertEqual(hints("297 − 199 = 198", "Stimmt nicht", ["297 ≈ 300", "300 − 200 = 100", "Genau: 98", "198 kann nicht stimmen."], type: .tf, correct: false, expr: false),
                       ["297 ≈ 300"])
        XCTAssertEqual(hints("297 − 199 = 98", "Stimmt", ["297 ≈ 300", "300 − 200 = 100", "Genau: 98", "Das Ergebnis ist plausibel."], type: .tf, correct: true, expr: false),
                       ["297 ≈ 300"])
        // Hundertstel sind Prozent, ein Datum ist nicht das Ergebnis, und „= … %“ allein hilft nicht
        XCTAssertEqual(hints("Rendite?", "8 %", ["3 € von 37,50 € = 2/25 = 8/100", "= 8 %"]), ["3 € von 37,50 € = 2/25 = …/100"])
        XCTAssertEqual(hints("Auslauf?", "90 %", ["Anteil: 9/10", "9/10 = 90/100 = 90 %"]), ["Anteil: 9/10", "9/10 = …/100 = … %"])
        XCTAssertEqual(hints("Rate?", "8 €", ["Anteil: 8/100", "100 € · 8/100 = 8 €"]), ["Anteil: 8/100", "100 € · 8/100 = … €"])
        XCTAssertEqual(hints("31.10. bis 01.12.", "31 Tage", ["Der 31. zählt wie der 30.", "60 − 29 = 31 Tage"]), ["Der 31. zählt wie der 30.", "60 − 29 = … Tage"])
        XCTAssertEqual(hints("50 € von 100 €", "50 %", ["50 € ist die Hälfte von 100 €", "= 50 %"]), ["50 € ist die Hälfte von 100 €"])
    }

    /// Gleiche Tipps wie in der Web-App (Vergleichsdaten: tools/ios-fixtures.mjs)
    func testHintsMatchJavaScript() throws {
        let fx = try Fixtures.load()
        var checked = 0
        for e in fx.questions {
            guard let want = e.hints else { throw XCTSkip("Vergleichsdaten ohne Tipps") }
            guard Curriculum.skills[e.skill] != nil else { continue }
            Rand.setSeed(e.seed)
            XCTAssertEqual(Engine.makeQuestion(e.skill, e.lv).hints, want.map { singular($0) }, "\(e.skill) Stufe \(e.lv) Seed \(e.seed)")
            checked += 1
        }
        XCTAssertGreaterThan(checked, 100)
    }

    func testCostOfHints() {
        Rand.setSeed(3)
        var s = AppState(today: "2026-12-01")
        s.addMistake(MistakeKind(skill: "pw", lv: 1))
        let t0 = Date(timeIntervalSince1970: 1_796_000_000)
        var t = t0
        var l = LessonSession(kind: .train, questions: (0 ..< 5).map { _ in Engine.makeQuestion("pw", 1) }, now: t0)
        for k in 0 ..< 5 {
            if k < 2 {
                XCTAssertEqual(l.hint(), l.shownHints[0])
                while l.canHint { _ = l.hint() }
                XCTAssertNil(l.hint())
            }
            respond(&l, true)
            t += 4
            _ = l.submit(now: t)
            XCTAssertEqual(l.combo, max(0, k - 1))
            XCTAssertFalse(l.canHint)
            XCTAssertEqual(l.feedbackSub.contains("in Folge"), k == 4)
            t += 1
            if !l.next(now: t) { XCTAssertEqual(l.hints, 0) }
        }
        XCTAssertEqual(l.log.map(\.hint), [true, true, false, false, false])
        let r = l.finish(into: &s, now: t, today: "2026-12-01")
        XCTAssertFalse(r.perfect)
        XCTAssertEqual([r.xp, r.tips, r.accuracy, s.perfect, s.comboBest], [10, 2, 100, 0, 3])
        let k = s.skills["pw"]!
        XCTAssertEqual([k.t, k.c, k.timeMs], [5, 5, 12000])
        let d = s.days["2026-12-01"]!
        XCTAssertEqual([d.t, d.c, d.rt, d.rn, d.ms], [5, 5, 12000, 3, 25000])
        XCTAssertEqual(s.openMistakes, 0)
    }

    func testMistakesStayOpenWithHint() {
        Rand.setSeed(4)
        var s = AppState()
        s.addMistake(MistakeKind(skill: "pw", lv: 1))
        var m = LessonSession.mistakes(state: s)!
        XCTAssertNotNil(m.hint())
        respond(&m, true)
        _ = m.submit()
        XCTAssertTrue(m.next())
        XCTAssertEqual(m.finish(into: &s).fixed, 0)
        XCTAssertEqual(s.openMistakes, 1)
    }

    func testNoHintsWhenTested() {
        var s = AppState()
        for id in ["add", "sub", "pw", "zj"] { s.setSkillLevel(id, 2) }
        for var l in [LessonSession.blitz(state: s)!, .exam(state: s)!, .jump(to: 5, from: 0)] {
            XCTAssertFalse(l.hasHints || l.canHint)
            XCTAssertNil(l.hint())
        }
        for l in [LessonSession.skillLesson("pw", state: s), .review(2), .daily(state: s)!] { XCTAssertTrue(l.hasHints) }
    }
}
