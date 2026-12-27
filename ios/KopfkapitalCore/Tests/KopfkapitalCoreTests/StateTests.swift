import Foundation
import XCTest
@testable import KopfkapitalCore

// Tests für Fortschritt: Zusammenführen, Serie, Freischalten, Sicherungscode (wie tests/state.test.mjs).

final class StateTests: XCTestCase {
    let T = Day.str()

    func testStreakCountsConsecutiveDays() {
        var s = AppState()
        s.days[Day.add(T, -1)] = DayStat(xp: 10)
        s.days[Day.add(T, -2)] = DayStat(xp: 15)
        s.days[Day.add(T, -4)] = DayStat(xp: 10)
        XCTAssertEqual(s.streak(T), 2)
        s.days[T] = DayStat(xp: 5)
        XCTAssertEqual(s.streak(T), 3)
        XCTAssertEqual(s.bestStreak, 3)
        s.days[Day.add(T, -3)] = DayStat(xp: 5)
        XCTAssertEqual(s.streak(T), 5)
    }

    func testStreakZeroAfterGap() {
        var s = AppState()
        s.days[Day.add(T, -2)] = DayStat(xp: 10)
        XCTAssertEqual(s.streak(T), 0)
        XCTAssertEqual(s.bestStreak, 1)
    }

    func testShieldBridgesMissedDay() {
        var s = AppState()
        for k in 2 ... 8 { s.addDay(xp: 10, n: 1, today: Day.add(T, -k)) }
        // Gestern verpasst: Der am siebten Tag verdiente Schutz ist eingesetzt, die Serie steht
        XCTAssertEqual(s.streakInfo(T), StreakInfo(run: 7, have: 0, next: 7, saved: [Day.add(T, -1)], earned: false))
        s.addDay(xp: 10, n: 1, today: T)
        XCTAssertEqual(s.streak(T), 8)
        // Zwei Tage hintereinander verpasst: Ein Schutz reicht nicht
        XCTAssertEqual(s.streak(Day.add(T, 2)), 0)
    }

    func testExamGradeAndMissedList() throws {
        XCTAssertEqual([100, 92, 91, 81, 80, 67, 66, 50, 49, 30, 29, 0].map { ExamGrade(points: $0).n }, [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6])
        XCTAssertEqual([50, 49].map { ExamGrade(points: $0).passed }, [true, false])
        var s = AppState()
        for id in ["add", "sub", "mul"] { s.setSkillLevel(id, 1) }
        XCTAssertNil(LessonSession.exam(state: s))
        s.setSkillLevel("div", 2)
        var l = try XCTUnwrap(LessonSession.exam(state: s))
        l.key("9"); l.key("9"); l.key("9"); l.key("9"); l.key("9")
        XCTAssertEqual(l.submit(), .exam(ok: false, end: false))
        XCTAssertEqual(l.missed.first?.given, "99.999")
        XCTAssertEqual(l.phase, .ask)
        XCTAssertEqual(l.i, 1)
    }

    func testExamBestIsKept() throws {
        var a = AppState()
        XCTAssertFalse(String(decoding: a.json(), as: UTF8.self).contains("examBest"))
        a.examBest = 85
        XCTAssertEqual(AppState.from(json: a.json())?.examBest, 85)
        XCTAssertEqual(AppState.merge(a, AppState()).examBest, 85)
    }

    func testAddDayAndTodayXP() {
        var s = AppState()
        s.addDay(xp: 10, n: 1, c: 7, t: 8, ms: 1000, today: T)
        s.addDay(xp: 15, n: 1, c: 8, t: 8, ms: 2000, today: T)
        XCTAssertEqual(s.todayXP(T), 25)
        XCTAssertEqual(s.lessonsDone, 2)
        XCTAssertEqual(s.accuracy, 15.0 / 16.0)
    }

    func testNodesUnlockInOrder() {
        var s = AppState()
        XCTAssertEqual(s.currentNode, 0)
        s.setSkillLevel("add", 2)
        XCTAssertEqual(s.currentNode, 0)
        s.setSkillLevel("add", Curriculum.levels)
        XCTAssertEqual(s.currentNode, 1)
        s.setSkillLevel("add", 1)
        XCTAssertEqual(s.skillLv("add"), Curriculum.levels)
    }

    func testJumpUnlocksEarlierUnits() {
        var s = AppState()
        s.completeUnitsBefore(3, today: T)
        XCTAssert(s.unitDone(0) && s.unitDone(1) && s.unitDone(2))
        XCTAssertFalse(s.unitDone(3))
        XCTAssertEqual(s.currentUnit, 3)
        XCTAssertEqual(Curriculum.nodes[s.currentNode].unit, 3)
        XCTAssertEqual(s.unitProgress(2), 1)
    }

    func testAllDone() {
        var s = AppState()
        s.completeUnitsBefore(Curriculum.units.count, today: T)
        XCTAssertEqual(s.currentNode, Curriculum.nodes.count)
        XCTAssert(Achievement.all.first { $0.id == "all" }!.test(s))
        XCTAssertEqual(Curriculum.nodes.count, 57)
        XCTAssertEqual(Curriculum.allSkills.count, 45)
    }

    func testMergeKeepsProgress() {
        var a = AppState(), b = AppState()
        a.updatedAt = 100
        b.updatedAt = 200
        a.skills["add"] = SkillProgress(lv: 3, c: 20, t: 22, last: "2026-12-01", seen: true)
        b.skills["add"] = SkillProgress(lv: 1, c: 5, t: 8, last: "2026-12-05", seen: true)
        b.skills["sub"] = SkillProgress(lv: 2, c: 9, t: 10, last: "2026-12-05", seen: true)
        a.days["2026-12-01"] = DayStat(xp: 20, n: 2, c: 15, t: 16, ms: 9000)
        b.days["2026-12-01"] = DayStat(xp: 10, n: 1, c: 8, t: 8, ms: 4000)
        b.days["2026-12-05"] = DayStat(xp: 15, n: 1, c: 8, t: 8, ms: 4000)
        a.reviews["u1"] = "2026-12-01"
        b.settings.goal = 50
        a.onboarded = true
        let m = AppState.merge(a, b)
        XCTAssertEqual(m.skills["add"]?.lv, 3)
        XCTAssertEqual(m.skills["add"]?.last, "2026-12-05")
        XCTAssertEqual(m.skills["sub"]?.lv, 2)
        XCTAssertEqual(m.days["2026-12-01"]?.xp, 20)
        XCTAssertEqual(m.days["2026-12-05"]?.xp, 15)
        XCTAssertEqual(m.reviews["u1"], "2026-12-01")
        XCTAssertEqual(m.settings.goal, 50)
        XCTAssert(m.onboarded)
        XCTAssertEqual(AppState.merge(b, a), m)
    }

    func testResetWinsOverOlderOnly() {
        var old = AppState()
        old.updatedAt = 100
        old.skills["add"] = SkillProgress(lv: 3, c: 1, t: 1, seen: true)
        var reset = AppState()
        reset.resetAt = 150
        reset.updatedAt = 160
        XCTAssert(AppState.merge(old, reset).skills.isEmpty)
        XCTAssert(AppState.merge(reset, old).skills.isEmpty)
        var newer = AppState()
        newer.updatedAt = 200
        newer.skills["sub"] = SkillProgress(lv: 1, c: 1, t: 1, seen: true)
        XCTAssertEqual(Array(AppState.merge(reset, newer).skills.keys), ["sub"])
    }

    func testBackupCodeRoundTripAndWebCompatibility() throws {
        var s = AppState(today: T)
        s.onboarded = true
        s.skills["add"] = SkillProgress(lv: 2, c: 3, t: 4, last: T, seen: true)
        s.days[T] = DayStat(xp: 25, n: 2, c: 7, t: 8, ms: 100)
        s.settings.goal = 30
        let code = s.exportCode()
        XCTAssert(code.hasPrefix("KK1:"))
        let back = try AppState.importCode("  " + code + "\n")
        XCTAssertEqual(back, s)
        XCTAssertThrowsError(try AppState.importCode("hallo")) { XCTAssertEqual($0 as? AppState.CodeError, .notACode) }
        XCTAssertThrowsError(try AppState.importCode("KK1:%%%"))

        // Code aus der Web-Version (btoa(unescape(encodeURIComponent(JSON)))), mit Umlauten und fehlenden Feldern
        let web = #"{"v":1,"createdAt":"2026-12-01","updatedAt":1766000000000,"onboarded":true,"settings":{"goal":50,"sound":false},"skills":{"add":{"lv":3,"c":20,"t":22,"last":"2026-12-02","seen":true},"sub":{"lv":1}},"reviews":{"u1":"2026-12-02"},"days":{"2026-12-02":{"xp":35,"n":3,"c":20,"t":22,"ms":123456}},"perfect":2,"blitzBest":7,"ach":{"first":"2026-12-02"},"resetAt":0,"note":"Übung – 100 %"}"#
        let imp = try AppState.importCode("KK1:" + Data(web.utf8).base64EncodedString())
        XCTAssertEqual(imp.settings.goal, 50)
        XCTAssertFalse(imp.settings.sound)
        XCTAssert(imp.settings.haptics)
        XCTAssertEqual(imp.skills["add"]?.lv, 3)
        XCTAssertEqual(imp.skills["sub"], SkillProgress(lv: 1))
        XCTAssertEqual(imp.days["2026-12-02"]?.ms, 123_456)
        XCTAssertEqual(imp.updatedAt, 1_766_000_000_000)
        XCTAssertEqual(imp.blitzBest, 7)
        XCTAssertEqual(imp.ach["first"], "2026-12-02")

        // Der exportierte Code muss für die Web-Version lesbar sein: v = 1 und die bekannten Felder
        let obj = try JSONSerialization.jsonObject(with: Data(base64Encoded: String(code.dropFirst(4)))!) as! [String: Any]
        XCTAssertEqual(obj["v"] as? Int, 1)
        XCTAssertEqual((obj["settings"] as? [String: Any])?["goal"] as? Int, 30)
        XCTAssertNotNil(obj["skills"] as? [String: Any])
        XCTAssertThrowsError(try AppState.importCode("KK1:" + Data(#"{"v":2}"#.utf8).base64EncodedString())) {
            XCTAssertEqual($0 as? AppState.CodeError, .unknownFormat)
        }
    }

    func testAchievementsReportedOnce() {
        var s = AppState()
        s.addDay(xp: 10, n: 1, c: 8, t: 8, today: T)
        XCTAssert(s.newAchievements(today: T).map(\.id).contains("first"))
        XCTAssert(s.newAchievements(today: T).isEmpty)
    }

    func testDecodingFillsMissingFields() throws {
        let s = try JSONDecoder().decode(AppState.self, from: Data(#"{"v":1,"skills":{"add":{"lv":1}},"settings":{"goal":30}}"#.utf8))
        XCTAssertEqual(s.settings.goal, 30)
        XCTAssert(s.settings.sound)
        XCTAssert(s.days.isEmpty)
        XCTAssertEqual(s.skills["add"]?.lv, 1)
    }

    // MARK: Lektionen

    /// Beantwortet die aktuelle Aufgabe richtig oder falsch.
    func answer(_ l: inout LessonSession, right: Bool) -> LessonSession.SubmitOutcome? {
        let q = l.question
        switch q.type {
        case .input:
            l.input = js(right ? q.answer! : q.answer! + 1).replacingOccurrences(of: ".", with: ",")
        case .choice:
            l.choose(.index(right ? q.correctIndex! : (q.correctIndex! + 1) % q.options!.count))
        case .tf:
            l.choose(.bool(right ? q.correctBool! : !q.correctBool!))
        }
        return l.submit()
    }

    func testPerfectSkillLessonGivesXPAndLevel() {
        var s = AppState(today: T)
        var l = LessonSession.skillLesson("add", state: s)
        XCTAssertEqual(l.lv, 1)
        XCTAssertEqual(l.slots, 8)
        var finished = false
        while !finished {
            XCTAssertEqual(answer(&l, right: true), .feedback(ok: true))
            finished = l.next()
        }
        let r = l.finish(into: &s, today: T)
        XCTAssertEqual(r.xp, 15)
        XCTAssert(r.perfect)
        XCTAssertEqual(r.answered, 8)
        XCTAssertEqual(s.skillLv("add"), 1)
        XCTAssert(s.skills["add"]!.seen)
        XCTAssertEqual(s.todayXP(T), 15)
        XCTAssert(r.streakStarted)
        XCTAssertFalse(r.goalReached)
        XCTAssertEqual(r.achievements.map(\.id), ["first"])
        XCTAssertGreaterThan(s.updatedAt, 0)
    }

    func testWrongAnswerIsRepeatedLater() {
        var s = AppState(today: T)
        var l = LessonSession.practice("mul", state: s)
        XCTAssertEqual(answer(&l, right: false), .feedback(ok: false))
        XCTAssertEqual(l.items.count, 9)
        XCTAssertEqual(l.combo, 0)
        XCTAssertFalse(l.feedbackSub.isEmpty)
        var finished = l.next()
        var n = 1
        while !finished {
            _ = answer(&l, right: true)
            finished = l.next()
            n += 1
        }
        XCTAssertEqual(n, 9)
        let r = l.finish(into: &s, today: T)
        XCTAssertFalse(r.perfect)
        XCTAssertEqual(r.xp, 10)
        XCTAssertEqual(r.right, 8)
        XCTAssertEqual(r.answered, 9)
    }

    func testJumpFailsAfterThreeErrorsAndPassesOtherwise() {
        var s = AppState(today: T)
        var l = LessonSession.jump(to: 2, from: 0)
        for _ in 0 ..< 3 { _ = answer(&l, right: false); if l.next() { break } }
        XCTAssert(l.failed)
        let r = l.finish(into: &s, today: T)
        XCTAssertEqual(r.xp, 5)
        XCTAssertEqual(s.currentNode, 0)

        var l2 = LessonSession.jump(to: 2, from: 0)
        var finished = false
        var k = 0
        while !finished {
            _ = answer(&l2, right: k % 6 != 0) // 2 Fehler bei 12 Aufgaben
            finished = l2.next()
            k += 1
        }
        XCTAssertFalse(l2.failed)
        let r2 = l2.finish(into: &s, today: T)
        XCTAssertEqual(r2.xp, 20)
        XCTAssertEqual(s.currentUnit, 2)
    }

    func testBlitzScoresAndRefills() {
        var s = AppState(today: T)
        s.setSkillLevel("add", 1)
        s.recordAnswer("add", true, today: T)
        let start = Date()
        var l = LessonSession.blitz(state: s, today: T, now: start)!
        XCTAssertEqual(l.timeLeft(start), 60)
        for _ in 0 ..< 40 {
            if case let .blitz(ok, _)? = answer(&l, right: true) { XCTAssert(ok) } else { XCTFail("keine Blitz-Antwort") }
        }
        XCTAssertEqual(l.score, 40)
        XCTAssertGreaterThan(l.items.count, 40)
        let r = l.finish(into: &s, now: start.addingTimeInterval(60), today: T)
        XCTAssertEqual(r.xp, 20)
        XCTAssert(r.record)
        XCTAssertEqual(s.blitzBest, 40)
    }

    func testKeypadRules() {
        var l = LessonSession(kind: .practice, questions: [Engine.makeQuestion("add", 1, forceInput: true)])
        l.key(",")
        XCTAssertEqual(l.input, "0,")
        for _ in 0 ..< 6 { l.key("5") }
        XCTAssertEqual(l.input, "0,5555")
        l.key("del")
        XCTAssertEqual(l.input, "0,555")
        var m = LessonSession(kind: .practice, questions: [Engine.makeQuestion("add", 1, forceInput: true)])
        m.key("0")
        m.key("7")
        XCTAssertEqual(m.input, "7")
        for _ in 0 ..< 12 { m.key("1") }
        XCTAssertEqual(m.input.count, 10)
    }

    func testTrainPoolWeightsWeakSkills() {
        var s = AppState(today: T)
        s.skills["add"] = SkillProgress(lv: 3, c: 10, t: 10, last: T, seen: true)
        s.skills["sub"] = SkillProgress(lv: 2, c: 2, t: 10, last: Day.add(T, -14), seen: true)
        let pool = LessonSession.trainPool(s, today: T)
        XCTAssertEqual(pool.map(\.id), ["add", "sub"])
        XCTAssertEqual(pool[0].w, 1, accuracy: 1e-9)
        XCTAssertEqual(pool[1].w, 1 + 3 * 0.8 + 2, accuracy: 1e-9)
        XCTAssertEqual(LessonSession.trainPool(s, cap: 2, today: T)[0].lv, 2)
    }
}
