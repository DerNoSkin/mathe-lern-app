import XCTest
@testable import KopfkapitalCore

// Einheit 12: Weiterlernen nach den ersten elf Einheiten und Abgleich mit älteren Apps (wie bankpraxis.test.mjs).

final class BankpraxisTests: XCTestCase {
    func testContinuesAfterElevenUnits() {
        var s = AppState()
        s.completeUnitsBefore(11)
        s.ach["all"] = "2026-12-01"
        XCTAssertEqual(Curriculum.nodes[s.currentNode].unit, 11)
        XCTAssertEqual(Curriculum.units[11].skills.map(\.id), ["fon", "abg", "skt", "kez"])
        _ = s.newAchievements()
        XCTAssertNil(s.ach["u12"])
        s.completeUnitsBefore(12)
        XCTAssertEqual(s.currentNode, Curriculum.nodes.count)
        XCTAssertEqual(s.newAchievements().map(\.id), ["u12"])
        XCTAssertEqual(s.ach["all"], "2026-12-01")
    }

    func testOlderAppLosesNothing() throws {
        var mine = AppState()
        mine.updatedAt = 100
        mine.skills["neu"] = SkillProgress(lv: 2, c: 9, t: 10, seen: true)
        mine.reviews["u99"] = "2026-12-20"
        // Alte App: unbekannte Fertigkeiten, Tresore und Erfolge bleiben im Stand
        let old = try XCTUnwrap(AppState.from(json: mine.json()))
        XCTAssertEqual(old.skills["neu"]?.lv, 2)
        XCTAssertEqual(old.reviews["u99"], "2026-12-20")
        // Offene Fehler wirft sie weg. Hat sie zu dem Thema nichts beantwortet, bleiben sie hier trotzdem offen
        mine.skills["fon"] = SkillProgress(lv: 1, c: 6, t: 8, seen: true)
        mine.skills["add"] = SkillProgress(lv: 3, c: 20, t: 21, seen: true)
        mine.mistakes = ["fon:1": 2, "add:1": 1]
        let base = mine
        var remote = mine
        remote.updatedAt = 200
        remote.mistakes["fon:1"] = nil
        XCTAssertEqual(AppState.mergeSync(local: mine, remote: remote, base: base).mistakes, ["add:1": 1, "fon:1": 2])
        // Wurde dort geübt, zählt der fremde Stand
        remote.skills["add"]?.t += 1
        remote.mistakes["add:1"] = nil
        XCTAssertEqual(AppState.mergeSync(local: mine, remote: remote, base: base).mistakes, ["fon:1": 2])
        // Ebenso ohne gemeinsamen Ausgangsstand, etwa mit einem Sicherungscode der alten App
        XCTAssertEqual(AppState.merge(mine, remote).mistakes, ["fon:1": 2])
        XCTAssertEqual(AppState.merge(remote, mine).mistakes, ["fon:1": 2])
        // Hier erledigt und dort verworfen: bleibt erledigt
        XCTAssertTrue(mine.fixMistake(MistakeKind(skill: "fon", lv: 1)))
        XCTAssertEqual(AppState.mergeSync(local: mine, remote: remote, base: base).mistakes, ["fon:1": 1])
    }
}
