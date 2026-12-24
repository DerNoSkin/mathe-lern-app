import Foundation
import XCTest
@testable import KopfkapitalCore

// Fehler-Training: was als offener Fehler zählt, was ihn erledigt, und wie er gespeichert wird.

final class MistakeTests: XCTestCase {
    private let day = "2026-03-02"

    override func setUp() {
        super.setUp()
        Rand.setSeed(11)
    }

    override func tearDown() {
        Rand.setSeed(nil)
        super.tearDown()
    }

    /// Aufgaben der angegebenen Arten („add:1“) als Lektion
    private func lesson(_ kind: LessonKind, _ keys: [String]) -> LessonSession {
        LessonSession(kind: kind, questions: keys.map { let k = MistakeKind(key: $0)!; return Engine.makeQuestion(k.skill, k.lv, forceInput: true) })
    }

    /// Aktuelle Aufgabe richtig oder falsch beantworten
    private func answer(_ l: inout LessonSession, _ ok: Bool) {
        let q = l.question
        switch q.type {
        case .input: l.input = js(ok ? q.answer! : q.answer! + 1).replacingOccurrences(of: ".", with: ",")
        case .choice: l.choose(.index(ok ? q.correctIndex! : (q.correctIndex! + 1) % q.options!.count))
        case .tf: l.choose(.bool(ok ? q.correctBool! : !q.correctBool!))
        }
        XCTAssertNotNil(l.submit())
    }

    /// Spielt die Lektion zu Ende. `wrong`: Nummern der falschen Antworten (0 = erste; Wiederholungen zählen weiter).
    private func finish(_ lesson: LessonSession, wrong: Set<Int> = [], into s: inout AppState) -> LessonSession.Result {
        var l = lesson
        for n in 0 ..< 60 {
            answer(&l, !wrong.contains(n))
            if l.kind == .blitz ? n == 9 : l.next() { break }
        }
        return l.finish(into: &s, today: day)
    }

    private func text(_ q: Question) -> String { q.prompt + "|" + q.story + "|" + (q.claim ?? "") }

    private func state(_ mistakes: [String: Int] = [:]) -> AppState {
        var s = AppState(today: day)
        s.onboarded = true
        for id in ["add", "sub", "mul"] { s.setSkillLevel(id, 1) }
        s.mistakes = mistakes
        return s
    }

    // MARK: Sammeln

    func testFirstWrongAnswersCountOnceEach() {
        var s = state()
        // Zwei Aufgaben falsch, die erste Wiederholung (Nr. 8) auch noch einmal: es bleiben zwei
        let r = finish(LessonSession.skillLesson("add", state: AppState(today: day)), wrong: [1, 4, 8], into: &s)
        XCTAssertEqual(s.mistakes, ["add:1": 2])
        XCTAssertEqual(s.openMistakes, 2)
        XCTAssertEqual(r.fixed, 0)
    }

    func testLevelOfTheQuestionCounts() {
        // Stufe 2 beginnt mit zwei Aufgaben der Stufe 1
        var s = state()
        _ = finish(LessonSession.skillLesson("add", state: s), wrong: [0, 7], into: &s)
        XCTAssertEqual(s.mistakes, ["add:1": 1, "add:2": 1])
    }

    func testAtMostThreePerKind() {
        var s = state(["add:1": 2])
        _ = finish(lesson(.practice, Array(repeating: "add:1", count: 8)), wrong: [0, 1, 2, 3], into: &s)
        XCTAssertEqual(s.mistakes, ["add:1": 3])
    }

    func testBlitzAndPlacementTestDoNotCount() {
        var s = state(["add:1": 1])
        let before = s.mistakes
        _ = finish(LessonSession.blitz(state: s)!, wrong: [0, 2, 4], into: &s)
        XCTAssertEqual(s.mistakes, before)
        _ = finish(LessonSession.jump(to: 1, from: 0), wrong: [0, 1], into: &s)
        XCTAssertEqual(s.mistakes, before)
    }

    // MARK: Erledigen

    func testTrainingFixesWhatIsRightAtFirst() {
        var s = state(["add:1": 2, "sub:1": 1])
        // Die zweite Aufgabe ist falsch, ihre Wiederholung richtig: Dieser Fehler bleibt offen
        let r = finish(lesson(.mistakes, ["add:1", "add:1", "sub:1"]), wrong: [1], into: &s)
        XCTAssertEqual(r.fixed, 2)
        XCTAssertEqual(s.mistakes, ["add:1": 1])
        // Alles falsch: nichts erledigt, aber auch nichts doppelt gezählt
        let again = finish(LessonSession.mistakes(state: s)!, wrong: [0], into: &s)
        XCTAssertEqual(again.fixed, 0)
        XCTAssertEqual(s.mistakes, ["add:1": 1])
        XCTAssertEqual(finish(LessonSession.mistakes(state: s)!, into: &s).fixed, 1)
        XCTAssertEqual(s.mistakes, [:])
        XCTAssertNil(LessonSession.mistakes(state: s))
    }

    func testMixedLessonsFixOnlyWhatWasOpenBefore() {
        for kind in [LessonKind.train, .review] {
            // Vorher nichts offen: Der neue Fehler bleibt, obwohl dieselbe Art danach richtig war
            var s = state()
            XCTAssertEqual(finish(lesson(kind, ["add:1", "add:1", "sub:1"]), wrong: [0], into: &s).fixed, 0)
            XCTAssertEqual(s.mistakes, ["add:1": 1])
            // Einer offen: erledigt, der neue kommt dazu
            XCTAssertEqual(finish(lesson(kind, ["add:1", "add:1", "sub:1"]), wrong: [0], into: &s).fixed, 1)
            XCTAssertEqual(s.mistakes, ["add:1": 1])
            // Erst erledigen, dann zählen – auch an der Obergrenze: 3 − 1 + 1 = 3
            s.mistakes = ["add:1": 3]
            XCTAssertEqual(finish(lesson(kind, ["add:1", "add:1"]), wrong: [0], into: &s).fixed, 1)
            XCTAssertEqual(s.mistakes, ["add:1": 3])
            // Andere Stufe ist eine andere Art; eine richtige Wiederholung (Nr. 1) erledigt nichts
            XCTAssertEqual(finish(lesson(kind, ["add:2"]), wrong: [0], into: &s).fixed, 0)
            XCTAssertEqual(s.mistakes, ["add:1": 3, "add:2": 1])
        }
    }

    func testLessonsOnOneTopicFixNothing() {
        for kind in [LessonKind.skill, .practice] {
            var s = state(["add:1": 2])
            XCTAssertEqual(finish(lesson(kind, Array(repeating: "add:1", count: 8)), into: &s).fixed, 0)
            XCTAssertEqual(s.mistakes, ["add:1": 2])
        }
    }

    // MARK: Runde

    func testRoundAsksOneNewQuestionPerOpenMistake() {
        for seed in 1 ... 40 {
            Rand.setSeed(seed)
            let open = ["add:1": 1, "sub:2": 3, "fx3:1": 2]
            let l = LessonSession.mistakes(state: state(open))!
            XCTAssertEqual(l.kind, .mistakes)
            XCTAssertFalse(l.isPathLesson)
            XCTAssertEqual(l.slots, 6)
            let asked = Dictionary(l.items.map { ("\($0.q.skill):\($0.q.level)", 1) }, uniquingKeysWith: +)
            XCTAssertEqual(asked, open)
            XCTAssertEqual(Set(l.items.map { text($0.q) }).count, 6, "doppelte Aufgabe")
        }
    }

    func testRoundStopsAtTenAndPrefersFrequentKinds() {
        for seed in 1 ... 20 {
            Rand.setSeed(seed)
            let l = LessonSession.mistakes(state: state(["add:1": 1, "sub:1": 3, "mul:1": 3, "div:1": 3, "add:2": 1, "sub:2": 1]))!
            XCTAssertEqual(l.slots, 10)
            let asked = Dictionary(l.items.map { ("\($0.q.skill):\($0.q.level)", 1) }, uniquingKeysWith: +)
            for k in ["sub:1", "mul:1", "div:1"] { XCTAssertEqual(asked[k], 3) }
        }
    }

    // MARK: XP

    func testShortRoundsGiveTwoXPPerQuestionAndNoBonus() {
        var s = state(["add:1": 3, "sub:1": 1])
        var r = finish(LessonSession.mistakes(state: s)!, into: &s)
        XCTAssertEqual(r.xp, 8)
        XCTAssertFalse(r.perfect)
        XCTAssertEqual(s.perfect, 0)
        // Ab fünf Aufgaben wie das Training: 10, fehlerfrei 5 dazu
        s.mistakes = ["add:1": 3, "sub:1": 2]
        r = finish(LessonSession.mistakes(state: s)!, into: &s)
        XCTAssertEqual(r.xp, 15)
        XCTAssertTrue(r.perfect)
        XCTAssertEqual(s.perfect, 1)
        s.mistakes = ["add:1": 3, "sub:1": 2]
        XCTAssertEqual(finish(LessonSession.mistakes(state: s)!, wrong: [0], into: &s).xp, 10)
        XCTAssertEqual(s.perfect, 1)
        // Zählt als Lektion des Tages, aber nicht für den Lernpfad
        XCTAssertEqual(s.days[day]?.n, 3)
        XCTAssertEqual(s.days[day]?.p, 0)
    }

    // MARK: Speichern

    func testSavedOnlyWhenOpen() throws {
        var s = state(["add:1": 3, "zz:2": 1])
        XCTAssertEqual(AppState.from(json: s.json()), s)
        XCTAssertEqual(try AppState.importCode(s.exportCode()), s)
        s.mistakes = [:]
        XCTAssertFalse(String(decoding: s.json(), as: UTF8.self).contains("mistakes"))
        XCTAssertEqual(AppState.from(json: s.json()), s)
    }

    /// `encode(to:)` ist von Hand geschrieben: Ein neues Feld darf dort nicht vergessen werden.
    func testEveryFieldIsWritten() throws {
        var s = state(["add:1": 1])
        s.examBest = 70
        let written = try XCTUnwrap(JSONSerialization.jsonObject(with: s.json()) as? [String: Any])
        XCTAssertEqual(Set(written.keys), Set(Mirror(reflecting: s).children.compactMap(\.label)))
    }

    func testBrokenEntriesAreSkipped() {
        func read(_ json: String) -> [String: Int]? { AppState.from(json: Data(#"{"v":1,"mistakes":\#(json)}"#.utf8))?.mistakes }
        XCTAssertEqual(read(#"{"add:1":2,"sub:3":3,"nix:1":1,"add:0":1,"add:4":1,"add":1,"add:01":1,"add:1:1":1,"mul:1":0,"mul:2":4,"mul:3":-1,"div:1":"x","div:2":null}"#),
                       ["add:1": 2, "sub:3": 3])
        XCTAssertEqual(read("[1,2]"), [:])
        XCTAssertEqual(read("null"), [:])
        XCTAssertEqual(AppState.from(json: Data(#"{"v":1}"#.utf8))?.mistakes, [:])
    }

    /// Zu jedem Thema gilt der Stand, in dem zuletzt geübt wurde
    func testMergeTakesTheNewerState() {
        var old = state(["add:1": 3])
        old.skills["add"] = SkillProgress(lv: 1, c: 5, t: 8)
        old.addDay(xp: 10, n: 1, today: day)
        old.updatedAt = 1000
        // Frische Installation: neuer, aber noch ohne Lektion
        var new = state([:])
        new.updatedAt = 2000
        for m in [AppState.merge(old, new), AppState.merge(new, old)] { XCTAssertEqual(m.mistakes, ["add:1": 3]) }
        // Dort nur etwas anderes geübt: Beides ist noch offen
        new = state(["sub:1": 1])
        new.skills["sub"] = SkillProgress(lv: 1, c: 7, t: 8)
        new.addDay(xp: 10, n: 1, today: day)
        new.updatedAt = 2000
        for m in [AppState.merge(old, new), AppState.merge(new, old)] { XCTAssertEqual(m.mistakes, ["add:1": 3, "sub:1": 1]) }
        // Inzwischen alles erledigt: Der ältere Stand bringt die Fehler nicht zurück
        new.skills["add"] = SkillProgress(lv: 1, c: 8, t: 11)
        new.mistakes = [:]
        for m in [AppState.merge(old, new), AppState.merge(new, old)] { XCTAssertEqual(m.mistakes, [:]) }
    }

    /// Wiederholung in der Lektion: immer eine andere Aufgabe, auch bei Themen mit wenigen Varianten
    func testRetryIsANewQuestion() {
        for seed in 1 ... 60 {
            Rand.setSeed(seed)
            var l = lesson(.practice, ["fx3:1"])
            let first = l.question
            answer(&l, false)
            XCTAssertFalse(l.next())
            XCTAssertNotEqual(text(l.question), text(first))
        }
    }
}
