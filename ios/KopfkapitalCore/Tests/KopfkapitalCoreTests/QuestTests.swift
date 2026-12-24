import XCTest
@testable import KopfkapitalCore

// Tagesaufgaben und Wochenrückblick: Regeln. Dass beide Apps dasselbe zeigen, prüft WebParityTests.
final class QuestTests: XCTestCase {
    private let full = DayStat(xp: 60, n: 6, c: 50, t: 55, ms: 480_000, p: 3)

    private func old() -> AppState {
        var s = AppState(today: "2020-01-01")
        s.days["2020-01-01"] = DayStat(xp: 10, n: 1)
        return s
    }

    func testYearIsVariedAndFeasible() {
        var s = old()
        XCTAssertEqual(Quest.plan.count, 52)
        var count: [Quest.Kind: Int] = [:]
        var prev: [Quest] = []
        for i in 0 ..< 366 {
            let d = Day.add("2027-06-01", i)
            let qs = s.quests(d)
            XCTAssertEqual(Set(qs.map(\.kind)).count, 3, d)
            for q in qs { count[q.kind, default: 0] += 1 }
            let goal = { (k: Quest.Kind) -> Int? in qs.first { $0.kind == k }?.goal }
            let lessons = (goal(.path) ?? 0) + (goal(.training) ?? 0)
            XCTAssertTrue((1 ... 5).contains(lessons), d)
            if let xp = goal(.xp) { XCTAssertGreaterThan(xp, 10 * lessons, d) }
            if let n = goal(.lessons) { XCTAssertGreaterThan(n, lessons, d) }
            XCTAssertFalse(goal(.xp) != nil && goal(.lessons) != nil, d)
            for q in qs { XCTAssertFalse(prev.contains { $0.kind == q.kind && $0.goal == q.goal }, "\(d): \(q.text())") }
            prev = qs
            s.days[d] = full
            XCTAssertTrue(s.quests(d).allSatisfy(\.done), d)
        }
        XCTAssertTrue(count.count == 6 && count.values.allSatisfy { $0 >= 60 })
        XCTAssertEqual(s.questDays, 366)
    }

    func testFirstDayIsEasierAndStaysSo() {
        var s = AppState(today: "2027-06-01")
        let goals = { (d: String) -> [Int] in s.quests(d).map(\.goal) }
        XCTAssertEqual(goals("2027-06-01"), [1, 20, 20])
        s.days["2027-06-01"] = DayStat(xp: 10, n: 1, c: 8, t: 8, p: 1)
        XCTAssertEqual(goals("2027-06-01"), [1, 20, 20])
        XCTAssertEqual(s.quests("2027-06-01").map(\.done), [true, false, false])
        XCTAssertNotEqual(goals("2027-06-02"), [1, 20, 20])
        XCTAssertEqual(goals("2027-05-20"), [1, 20, 20]) // Uhr zurückgestellt
    }

    func testAchievementAfterSevenDays() {
        var s = old()
        for i in 0 ..< 6 { s.days[Day.add("2027-06-01", 2 * i)] = full }
        XCTAssertFalse(s.newAchievements(today: "2027-07-01").contains { $0.id == "quests7" })
        s.days["2027-07-01"] = full
        XCTAssertTrue(s.newAchievements(today: "2027-07-01").contains { $0.id == "quests7" })
    }

    func testWeekStartsOnMonday() {
        var s = AppState(today: "2026-12-28")
        XCTAssertNil(s.lastWeek(today: "2027-01-04"))
        for d in ["2026-12-28", "2026-12-31", "2027-01-01", "2027-01-03", "2027-01-04"] {
            s.days[d] = DayStat(xp: 20, n: 2, c: 16, t: 20, ms: 180_000, rt: 100_000, rn: 20)
        }
        XCTAssertNil(s.lastWeek(today: "2027-01-03")) // Sonntag: Die Woche läuft noch
        XCTAssertEqual(s.lastWeek(today: "2027-01-04"), "2026-12-28")
        let w = s.weekReview("2026-12-28")
        XCTAssertEqual([w.now.activeDays, w.now.xp, w.now.days], [4, 80, 7])
        XCTAssertEqual(w.to, "2027-01-03")
        XCTAssertNil(w.before)
        XCTAssertEqual(w.title, "Der Anfang ist gemacht!")
        XCTAssertTrue(WeekReview.isFresh(w.from, today: "2027-01-10"))
        XCTAssertFalse(WeekReview.isFresh(w.from, today: "2027-01-11"))
    }
}
