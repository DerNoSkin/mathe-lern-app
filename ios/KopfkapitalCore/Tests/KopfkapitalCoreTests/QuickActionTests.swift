import XCTest
@testable import KopfkapitalCore

final class QuickActionTests: XCTestCase {
    func testMenuShowsOnlyWhatWorks() {
        var s = AppState(today: "2026-03-02")
        XCTAssertEqual(QuickAction.available(s), [])
        s.onboarded = true
        XCTAssertEqual(QuickAction.available(s), [.next])
        s.setSkillLevel("add", 1)
        XCTAssertEqual(QuickAction.available(s), [.next, .daily, .blitz])
        s.mistakes = ["add:1": 2]
        XCTAssertEqual(QuickAction.available(s), [.next, .daily, .blitz, .mistakes])
        XCTAssertNotNil(LessonSession.daily(state: s))
        XCTAssertNotNil(LessonSession.blitz(state: s))
        XCTAssertNotNil(LessonSession.mistakes(state: s))
        s.completeUnitsBefore(Curriculum.units.count, today: "2026-03-02")
        XCTAssertEqual(QuickAction.available(s), [.daily, .blitz, .mistakes])
    }

    func testDecision() {
        typealias Q = QuickAction
        XCTAssertEqual(Q.decide(active: true, onboarded: true, busy: false, covered: false), .run)
        // Noch nicht so weit: aufheben
        XCTAssertEqual(Q.decide(active: false, onboarded: true, busy: false, covered: false), .wait)
        XCTAssertEqual(Q.decide(active: true, onboarded: false, busy: false, covered: true), .wait)
        XCTAssertEqual(Q.decide(active: true, onboarded: true, busy: false, covered: true), .wait)
        // Laufende Lektion: verwerfen, auch wenn die App noch gar nicht aktiv ist
        XCTAssertEqual(Q.decide(active: true, onboarded: true, busy: true, covered: true), .drop)
        XCTAssertEqual(Q.decide(active: false, onboarded: true, busy: true, covered: true), .drop)
    }
}
