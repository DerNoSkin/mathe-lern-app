import Foundation
import XCTest
@testable import KopfkapitalCore

// Sicherheitskopie: wann sie geschrieben wird, wann sie zählt.

final class VaultTests: XCTestCase {
    /// Lernstand, mit dem der Mac-Lauf die Kopie prüft (von Hand geschrieben, ohne die neueren Felder)
    private let sample = Data(#"""
    {"v":1,"createdAt":"2026-12-01","updatedAt":1766000000000,"onboarded":true,"settings":{"goal":30},
     "skills":{"add":{"lv":3,"c":20,"t":22,"last":"2026-12-02","seen":true}},
     "days":{"2026-12-02":{"xp":35,"n":3,"c":20,"t":22,"ms":123456}},"perfect":2,"blitzBest":17}
    """#.utf8)

    func testSampleCountsAsProgress() throws {
        let s = try XCTUnwrap(AppState.from(json: sample))
        XCTAssertTrue(s.hasProgress)
        XCTAssertEqual(VaultPlan.action(for: s), .write)
        // Aus der Kopie kommt derselbe Stand zurück
        let back = VaultPlan.launch(file: nil) { AppState.from(json: s.json()) }
        XCTAssertEqual(back.source, .copy)
        XCTAssertEqual(back.state, s)
    }

    func testEmptyStateNeverReplacesTheCopy() {
        var s = AppState()
        XCTAssertEqual(VaultPlan.action(for: s), .keep)
        // Einstieg abgeschlossen und Lernkarte gelesen, aber noch keine Lektion
        s.onboarded = true
        s.settings.goal = 50
        s.skills["add"] = SkillProgress(seen: true)
        XCTAssertEqual(VaultPlan.action(for: s), .keep)
        // Ausdrücklich zurückgesetzt: Kopie löschen – bis zur ersten neuen Lektion
        s.resetAt = 1000
        XCTAssertEqual(VaultPlan.action(for: s), .delete)
        var l = LessonSession.jump(to: 1, from: 0)
        while true {
            l.input = "0"
            _ = l.submit()
            if l.next() { break }
        }
        _ = l.finish(into: &s)
        XCTAssertEqual(VaultPlan.action(for: s), .write)
    }

    func testReadableFileAlwaysWins() throws {
        var asked = false
        let start = VaultPlan.launch(file: sample) { asked = true; return nil }
        XCTAssertEqual(start.source, .file)
        XCTAssertEqual(start.state, AppState.from(json: sample))
        XCTAssertFalse(asked, "Kopie ohne Not gelesen")
        // Auch ein leerer Stand: Er kann bewusst zurückgesetzt sein
        let empty = VaultPlan.launch(file: AppState().json()) { AppState.from(json: self.sample) }
        XCTAssertEqual(empty.source, .file)
    }

    func testCopyReplacesMissingOrBrokenFile() throws {
        var copy = try XCTUnwrap(AppState.from(json: sample))
        copy.onboarded = false
        for file in [nil, Data(), Data("{\"v\":1,".utf8), Data(#"{"v":2}"#.utf8)] {
            let start = VaultPlan.launch(file: file) { copy }
            XCTAssertEqual(start.source, .copy)
            XCTAssertTrue(start.state.onboarded, "Einstieg nicht übersprungen")
            XCTAssertEqual(start.state.skills, copy.skills)
            // Keine oder eine leere Kopie: von vorne
            XCTAssertEqual(VaultPlan.launch(file: file) { nil }.source, .new)
            XCTAssertEqual(VaultPlan.launch(file: file) { AppState() }.source, .new)
        }
    }
}
