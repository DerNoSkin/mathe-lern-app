import Foundation
import XCTest
@testable import KopfkapitalCore

// Eigenes Training: Auswahl, Mischung, XP und offene Fehler. Dieselben Fälle prüft tests/custom.test.mjs.

final class CustomTrainingTests: XCTestCase {
    private let day = "2026-12-21"

    override func setUp() {
        super.setUp()
        Rand.setSeed(5)
    }

    override func tearDown() {
        Rand.setSeed(nil)
        super.tearDown()
    }

    /// Lernstand mit diesen Themen: ["add": 2] = Addieren bis Stufe 2
    private func state(_ lv: [String: Int]) -> AppState {
        var s = AppState(today: day)
        for (id, n) in lv { s.setSkillLevel(id, n) }
        return s
    }

    private func choice(_ s: AppState, _ ids: [String], _ count: Int = 10, _ mode: TrainingChoice.Mode = .reached) -> TrainingChoice {
        TrainingChoice(s, Set(ids), count: count, mode: mode)
    }

    /// Spielt die Lektion zu Ende. `wrong`: Nummern der falschen Antworten
    private func play(_ l: inout LessonSession, wrong: Set<Int> = []) {
        for n in 0 ..< 80 {
            let q = l.question
            let ok = !wrong.contains(n)
            switch q.type {
            case .input: l.input = js(ok ? q.answer! : q.answer! + 1).replacingOccurrences(of: ".", with: ",")
            case .choice: l.choose(.index(ok ? q.correctIndex! : (q.correctIndex! + 1) % q.options!.count))
            case .tf: l.choose(.bool(ok ? q.correctBool! : !q.correctBool!))
            }
            XCTAssertNotNil(l.submit())
            if l.next() { return }
        }
        XCTFail("kein Ende")
    }

    private func result(_ c: TrainingChoice, wrong: Set<Int> = [], into s: inout AppState) throws -> LessonSession.Result {
        var l = try XCTUnwrap(LessonSession.custom(c, state: s))
        play(&l, wrong: wrong)
        return l.finish(into: &s, today: day)
    }

    private func text(_ q: Question) -> String { q.prompt + "|" + q.story + "|" + (q.claim ?? "") }
    private func pool(_ list: [(String, Int)]) -> [Engine.PoolItem] { list.map { Engine.PoolItem(id: $0.0, lv: $0.1, w: 1) } }

    func testTopicsAreMixedEvenlyWithoutRepeats() {
        for count in TrainingChoice.counts {
            let list = Engine.customLesson(pool([("add", 2), ("sub", 2), ("mul", 2), ("pw", 2)]), count)
            XCTAssertEqual(list.count, count)
            XCTAssertEqual(Set(list.map(text)).count, count)
            let n = Dictionary(grouping: list, by: \.skill).mapValues(\.count)
            XCTAssertEqual(n.count, 4)
            XCTAssertLessThanOrEqual(n.values.max()! - n.values.min()!, 1)
            for (a, b) in zip(list, list.dropFirst()) { XCTAssertNotEqual(a.skill, b.skill) }
        }
        let all = Engine.customLesson(pool(Curriculum.allSkills.map { ($0.id, 3) }), 10)
        XCTAssertEqual(Set(all.map(\.skill)).count, 10)
    }

    func testExhaustedTopicIsReplacedByTheOthers() {
        for seed in 1 ... 20 {
            Rand.setSeed(seed)
            let both = Engine.customLesson(pool([("r72", 1), ("add", 3)]), 30)
            XCTAssertEqual(both.count, 30)
            XCTAssertEqual(Set(both.map(text)).count, 30)
            let one = Engine.customLesson(pool([("r72", 1)]), 30)
            XCTAssertGreaterThanOrEqual(one.count, LessonSession.fullLength)
            XCTAssertEqual(Set(one.map(text)).count, one.count)
        }
        XCTAssertTrue(Engine.customLesson([], 10).isEmpty)
    }

    func testDifficulty() {
        let s = state(["add": 1, "sub": 2, "mul": 3])
        let lv = { (m: TrainingChoice.Mode) in self.choice(s, ["mul", "add", "sub"], 10, m).pool(s).map { "\($0.id),\($0.lv)" } }
        XCTAssertEqual(lv(.easy), ["add,1", "sub,1", "mul,1"])
        XCTAssertEqual(lv(.reached), ["add,1", "sub,2", "mul,3"])
        XCTAssertEqual(lv(.hard), ["add,3", "sub,3", "mul,3"])
    }

    func testXP() throws {
        let cases: [(TrainingChoice.Mode, Int, Int)] = [(.reached, 10, 10), (.reached, 20, 20), (.hard, 30, 30), (.easy, 10, 5), (.easy, 30, 15)]
        for (mode, count, xp) in cases {
            var s = state(["add": 3, "sub": 2, "mul": 1])
            let c = choice(s, ["add", "sub", "mul"], count, mode)
            XCTAssertEqual(c.xp(s), xp)
            let r = try result(c, wrong: [1], into: &s)
            XCTAssertEqual(r.kind, .custom)
            XCTAssertEqual([r.xp, r.slots, r.topics, r.answered], [xp, count, 3, count + 1])
            XCTAssertFalse(r.perfect)
            XCTAssertEqual(try result(c, into: &s).xp, xp + 5)
        }
        // Wer überall erst Stufe 1 hat, bekommt auch bei „Leicht“ alles
        let s = state(["add": 1, "sub": 1])
        XCTAssertEqual(choice(s, ["add", "sub"], 20, .easy).xp(s), 20)
    }

    func testMistakesAreSolvedOnlyInAMix() throws {
        var s = state(["add": 1, "sub": 1])
        s.addMistake(MistakeKind(skill: "add", lv: 1))
        XCTAssertEqual(try result(choice(s, ["add"]), into: &s).fixed, 0)
        XCTAssertEqual(s.openMistakes, 1)
        XCTAssertEqual(try result(choice(s, ["add", "sub"]), into: &s).fixed, 1)
        XCTAssertEqual(s.openMistakes, 0)
        var l = try XCTUnwrap(LessonSession.custom(choice(s, ["add", "sub"]), state: s))
        play(&l, wrong: [0])
        XCTAssertEqual(l.items.count, 11)
        XCTAssertEqual(l.items[10].q.skill, l.items[0].q.skill)
        _ = l.finish(into: &s, today: day)
        XCTAssertEqual(s.openMistakes, 1)
        XCTAssertEqual([s.skillLv("add"), s.skillLv("sub"), s.days[day]?.p ?? 0], [1, 1, 0])
    }

    func testRememberedChoice() throws {
        let s = state(["add": 1, "sub": 1])
        let read = { (json: String) in (try? JSONDecoder().decode(TrainingChoice.self, from: Data(json.utf8)))?.checked(s) }
        let c = try XCTUnwrap(read(#"{"skills":["sub","pw","gibtsnicht","add","add"],"count":20,"mode":"hard","resetAt":0}"#))
        XCTAssertEqual(c, choice(s, ["add", "sub"], 20, .hard))
        XCTAssertEqual(try JSONDecoder().decode(TrainingChoice.self, from: JSONEncoder().encode(c)), c)
        for bad in ["null", "7", "{}", #"{"skills":["pw"],"count":20,"mode":"hard","resetAt":0}"#, #"{"skills":["add"],"count":15,"mode":"hard","resetAt":0}"#,
                    #"{"skills":["add"],"count":20,"mode":"x","resetAt":0}"#, #"{"skills":[],"count":20,"mode":"hard","resetAt":0}"#] {
            XCTAssertNil(read(bad), bad)
        }
        // Nach dem Zurücksetzen ist Addieren wieder begonnen, die alte Auswahl gilt trotzdem nicht mehr
        var reset = s
        reset.resetAt = 1
        XCTAssertNil(c.checked(reset))
        XCTAssertNil(LessonSession.custom(c, state: AppState(today: day)))
    }

    func testFirstChoiceAndNames() {
        XCTAssertTrue(TrainingChoice.first(AppState(today: day)).skills.isEmpty)
        let one = state(["add": 3])
        XCTAssertEqual(TrainingChoice.first(one), choice(one, ["add"]))
        XCTAssertEqual(TrainingChoice.first(one).name(one), Curriculum.skill("add").title)
        let (a, b) = (Curriculum.units[0], Curriculum.units[1])
        XCTAssertTrue(TrainingChoice.first(state(["add": 3, b.skills[0].id: 1])).skills.isEmpty)
        let both = state(Dictionary(uniqueKeysWithValues: (a.skills + b.skills).map { ($0.id, 1) }))
        let name = { (ids: [String]) in self.choice(both, ids).name(both) }
        XCTAssertEqual(name((a.skills + b.skills).map(\.id)), "Alle Themen")
        XCTAssertEqual(name(a.skills.map(\.id) + [b.skills[0].id]), "\(a.title), \(b.skills[0].title)")
        XCTAssertEqual(name(a.skills.prefix(2).map(\.id)), "\(a.skills[0].title), \(a.skills[1].title)")
    }

    func testPresets() {
        var s = state(["add": 1, "sub": 1, "mul": 1, "div": 1])
        for (id, last) in [("add", day), ("sub", "2026-12-08"), ("mul", "2026-12-07")] {
            for k in 0 ..< 10 { s.recordAnswer(id, id != "sub" || k > 4, ms: 2000, today: last) }
        }
        XCTAssertEqual(TrainingChoice.presets(s, today: day).map { "\($0.id) \($0.skills.joined(separator: ","))" },
                       ["all add,sub,mul,div", "weak sub", "stale mul,div"])
        XCTAssertTrue(TrainingChoice.presets(AppState(today: day)).isEmpty)
    }

    func testEverythingMastered() throws {
        var s = state(Dictionary(uniqueKeysWithValues: Curriculum.allSkills.map { ($0.id, 3) }))
        let r = try result(choice(s, Curriculum.allSkills.map(\.id), 30, .hard), into: &s)
        XCTAssertEqual([r.slots, r.topics, r.xp], [30, 30, 35])
    }
}
