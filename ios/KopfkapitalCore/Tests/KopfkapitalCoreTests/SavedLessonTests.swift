import Foundation
import XCTest
@testable import KopfkapitalCore

// Unterbrochene Lektion sichern und fortsetzen. Gegenstück zu tests/saved.test.mjs.

final class SavedLessonTests: XCTestCase {
    override func tearDown() { Rand.setSeed(nil) }

    private func at(_ h: Double) -> Date { Day.calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!.addingTimeInterval(h * 3600) }

    private func learner() -> AppState {
        var s = AppState(today: "2026-11-01")
        for id in ["add", "sub", "mul", "pw"] { s.setSkillLevel(id, 2) }
        s.addMistake(MistakeKind(skill: "pw", lv: 1))
        s.addMistake(MistakeKind(skill: "mul", lv: 1))
        return s
    }

    private func lessons(_ s: AppState) -> [LessonSession] {
        [.skillLesson("pw", state: s, now: at(12)), .review(0, now: at(12)), .practice("mul", state: s, now: at(12)), .daily(state: s, now: at(12))!,
         .mistakes(state: s, now: at(12))!, .exam(state: s, now: at(12))!, .jump(to: 3, from: 0, now: at(12))]
    }

    /// Aufgaben ab `from` spielen: jede vierte falsch, jede fünfte mit Tipp
    private func play(_ l: inout LessonSession, from: Int, to: Int, at start: Date) -> Date {
        var t = start
        for k in from ..< to {
            if k % 5 == 4 { _ = l.hint() }
            respond(&l, k % 4 != 1)
            t += 3
            _ = l.submit(now: t)
            if l.kind == .exam {
                if l.phase == .over { return t }
            } else {
                t += 1
                if l.next(now: t) { return t }
            }
        }
        return t
    }

    private func roundTrip(_ l: LessonSession, _ s: AppState, _ now: Date) -> SavedLesson? {
        SavedLesson(l, state: s, now: now)?.data().flatMap { SavedLesson(data: $0) }
    }

    func testResumedLessonEndsLikeAnUninterruptedOne() throws {
        let s = learner()
        Rand.setSeed(21)
        for var l in lessons(s) {
            let name = l.kind.rawValue
            let t = play(&l, from: 0, to: l.kind == .mistakes ? 1 : 3, at: at(12))
            _ = l.hint()
            if l.question.type == .input { l.key("1") }
            let saved = try XCTUnwrap(roundTrip(l, s, t + 0.5), name)
            XCTAssertTrue(saved.isValid(s, now: t + 7200), name)
            var again = saved.resumed(now: t + 7200)
            XCTAssertEqual(again.items.map(\.q), l.items.map(\.q), name)
            XCTAssertEqual([again.i, again.done, again.hints, again.combo], [l.i, l.done, l.hints, l.combo], name)
            XCTAssertEqual(again.input, l.input, name)
            XCTAssertEqual(again.shownHints, l.shownHints, name)
            // Dieselbe Bedenkzeit vor und nach der Pause; deren zwei Stunden zählen nicht
            var (a, b) = (s, s)
            func end(_ l: inout LessonSession, _ S: inout AppState, _ from: Date) -> LessonSession.Result {
                Rand.setSeed(99)
                l.input = ""
                let t = play(&l, from: 3, to: 60, at: from)
                return l.finish(into: &S, now: t, today: "2026-12-01")
            }
            let ra = end(&l, &a, t + 0.5)
            let rb = end(&again, &b, t + 7200)
            XCTAssertEqual([ra.xp, ra.right, ra.answered, ra.ms, ra.fixed, ra.tips], [rb.xp, rb.right, rb.answered, rb.ms, rb.fixed, rb.tips], name)
            XCTAssertEqual(ra.missed.map { $0.q.prompt + $0.given }, rb.missed.map { $0.q.prompt + $0.given }, name)
            (a.updatedAt, b.updatedAt, a.hours, b.hours) = (0, 0, [], [])
            XCTAssertEqual(a, b, name)
        }
    }

    func testInterruptedOnFeedback() throws {
        let s = learner()
        var l = LessonSession.skillLesson("pw", state: s, now: at(12))
        respond(&l, true)
        _ = l.submit(now: at(12) + 5)
        var r = try XCTUnwrap(roundTrip(l, s, at(12) + 6)).resumed(now: at(13))
        XCTAssertEqual(r.phase, .ask)
        XCTAssertEqual([r.i, r.activeMs], [1, 6000])
        XCTAssertEqual(r.askedAt, at(13))
        _ = l.next(now: at(12) + 6)
        respond(&l, false)
        _ = l.submit(now: at(12) + 8)
        r = try XCTUnwrap(roundTrip(l, s, at(12) + 9)).resumed(now: at(13))
        XCTAssertEqual(r.phase, .feedback)
        XCTAssertEqual(r.ok, false)
        XCTAssertEqual(r.feedbackSub, l.feedbackSub)
    }

    func testNothingToSave() {
        let s = learner()
        XCTAssertNil(SavedLesson(.skillLesson("pw", state: s), state: s))
        var b = LessonSession.blitz(state: s)!
        respond(&b, true)
        _ = b.submit()
        XCTAssertNil(SavedLesson(b, state: s))
    }

    func testOfferedOnlyWhileItMakesSense() throws {
        var s = learner()
        var l = LessonSession.skillLesson("pw", state: s, now: at(12))
        _ = play(&l, from: 0, to: 2, at: at(12))
        let x = try XCTUnwrap(roundTrip(l, s, at(12)))
        XCTAssertTrue(x.isValid(s, now: at(23.9)))
        XCTAssertFalse(x.isValid(s, now: at(25)))
        let late = try XCTUnwrap(roundTrip(l, s, at(23)))
        XCTAssertTrue(late.isValid(s, now: at(25)))
        XCTAssertFalse(late.isValid(s, now: at(27)))
        // Dieselbe Stufe inzwischen auf dem anderen Gerät geschafft; absichtlich noch einmal gespielt bleibt sie fortsetzbar
        s.setSkillLevel("pw", 3)
        XCTAssertFalse(x.isValid(s, now: at(13)))
        XCTAssertTrue(try XCTUnwrap(roundTrip(l, s, at(12))).isValid(s, now: at(13)))
        s.resetAt = 5
        XCTAssertFalse(try XCTUnwrap(roundTrip(l, learner(), at(12))).isValid(s, now: at(13)))
        let done: [(LessonSession, (inout AppState) -> Void)] = [
            (.review(0, now: at(12)), { $0.reviews["u1"] = "2026-12-01" }),
            (.jump(to: 3, from: 0, now: at(12)), { $0.completeUnitsBefore(3, today: "2026-12-01") }),
            (.mistakes(state: learner(), now: at(12))!, { $0.mistakes = [:] }),
        ]
        for (lesson, finish) in done {
            var m = lesson
            var S = learner()
            _ = play(&m, from: 0, to: 1, at: at(12))
            let y = try XCTUnwrap(roundTrip(m, S, at(12)))
            XCTAssertTrue(y.isValid(S, now: at(12)), m.kind.rawValue)
            finish(&S)
            XCTAssertFalse(y.isValid(S, now: at(12)), m.kind.rawValue)
        }
    }

    func testBrokenDataIsIgnored() throws {
        let s = learner()
        var l = LessonSession.daily(state: s, now: at(12))!
        _ = play(&l, from: 0, to: 3, at: at(12))
        let good = try XCTUnwrap(SavedLesson(l, state: s, now: at(12))?.data())
        XCTAssertNotNil(SavedLesson(data: good))
        for raw in ["", "null", "7", "[]", "{}", "{\"v\":1}"] { XCTAssertNil(SavedLesson(data: Data(raw.utf8)), raw) }
        XCTAssertNil(SavedLesson(data: good.dropLast(40)))
        func broken(_ change: (inout [String: Any], inout [String: Any]) -> Void) throws -> SavedLesson? {
            var o = try XCTUnwrap(JSONSerialization.jsonObject(with: good) as? [String: Any])
            var x = try XCTUnwrap(o["lesson"] as? [String: Any])
            change(&o, &x)
            o["lesson"] = x
            return SavedLesson(data: try JSONSerialization.data(withJSONObject: o))
        }
        XCTAssertNotNil(try broken { _, x in x["neuesFeld"] = 1 })
        XCTAssertNil(try broken { o, _ in o["v"] = 0 })
        let bad: [(String, Any)] = [("items", [Any]()), ("i", 99), ("i", -1), ("slots", 0), ("slots", 99), ("log", [Any]()), ("phase", "over"), ("phase", "feedback"),
                                    ("input", "abc"), ("kind", "blitz"), ("kind", "skill"), ("kind", "review"), ("kind", "jump"), ("kind", "gibtsnicht"), ("unit", 99),
                                    ("done", "zwei"), ("hints", -1), ("slots", -1), ("slots", Int.min), ("blitzEnd", 0)]
            // Riesige Werte liefen beim Weiterzählen über
            + ["done", "right", "wrong", "retries", "combo", "best", "score", "hints", "activeMs"].map { ($0, Int.max) }
        for (key, value) in bad { XCTAssertNil(try broken { _, x in x[key] = value }, "\(key) \(value)") }
        let question: [(String, Any)] = [("skill", "gibtsnicht"), ("level", 9), ("level", 0), ("steps", [String]()), ("type", "neu")]
        for (key, value) in question {
            XCTAssertNil(try broken { _, x in
                var items = x["items"] as! [[String: Any]]
                var q = items[0]["q"] as! [String: Any]
                q[key] = value
                items[0]["q"] = q
                x["items"] = items
            }, key)
        }
        for (key, value) in [("ms", Int.max), ("ms", -1), ("lv", 0)] {
            XCTAssertNil(try broken { _, x in
                var log = x["log"] as! [[String: Any]]
                log[0][key] = value
                x["log"] = log
            }, key)
        }
    }
}
