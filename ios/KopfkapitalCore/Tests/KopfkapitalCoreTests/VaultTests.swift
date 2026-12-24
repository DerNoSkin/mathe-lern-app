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
        let back = VaultPlan.launch(file: .missing, copy: { .found(AppState.from(json: s.json())!) }, final: false)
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
        let start = VaultPlan.launch(file: .found(sample), copy: { asked = true; return .missing }, final: false)
        XCTAssertEqual(start.source, .file)
        XCTAssertEqual(start.state, AppState.from(json: sample))
        XCTAssertFalse(asked, "Kopie ohne Not gelesen")
        // Auch ein leerer Stand, wenn er bewusst zurückgesetzt ist
        let copy = try XCTUnwrap(AppState.from(json: sample))
        var reset = AppState()
        reset.resetAt = 1000
        XCTAssertEqual(VaultPlan.launch(file: .found(reset.json()), copy: { .found(copy) }, final: false).source, .file)
    }

    /// War die Kopie nach dem Neuaufspielen beim ersten Start nicht lesbar, liegt danach eine leere Datei da.
    /// Sie darf die Kopie nicht für immer verdecken: Die erste Lektion würde sie sonst überschreiben.
    func testEmptyFileDoesNotHideTheCopy() throws {
        let copy = try XCTUnwrap(AppState.from(json: sample))
        var fresh = AppState()
        fresh.onboarded = true
        fresh.settings.goal = 50
        fresh.skills["add"] = SkillProgress(seen: true)
        for file in [fresh.json(), AppState().json(), Data("{}".utf8)] {
            for final in [false, true] {
                let start = VaultPlan.launch(file: .found(file), copy: { .found(copy) }, final: final)
                XCTAssertEqual(start.source, .copy)
                XCTAssertEqual(start.state, copy)
            }
            // Gesperrte Kopie: erst warten, nach dem Entsperren mit der Datei weiter
            XCTAssertEqual(VaultPlan.launch(file: .found(file), copy: { .locked }, final: false).source, .waiting)
            XCTAssertEqual(VaultPlan.launch(file: .found(file), copy: { .locked }, final: true).source, .file)
            // Keine Kopie: Ein neuer Nutzer behält Tagesziel und gelesene Karten
            let own = VaultPlan.launch(file: .found(file), copy: { .missing }, final: false)
            XCTAssertEqual(own.source, .file)
            XCTAssertEqual(own.state, AppState.from(json: file))
        }
    }

    private let broken: [VaultPlan.Stored<Data>] = [.found(Data()), .found(Data("{\"v\":1,".utf8)), .found(Data(#"{"v":2}"#.utf8))]

    func testCopyReplacesMissingOrBrokenFile() throws {
        var copy = try XCTUnwrap(AppState.from(json: sample))
        copy.onboarded = false
        for file in broken + [.missing] {
            let start = VaultPlan.launch(file: file, copy: { .found(copy) }, final: false)
            XCTAssertEqual(start.source, .copy)
            XCTAssertTrue(start.state.onboarded, "Einstieg nicht übersprungen")
            XCTAssertEqual(start.state.skills, copy.skills)
            // Keine oder eine leere Kopie: von vorne
            XCTAssertEqual(VaultPlan.launch(file: file, copy: { .missing }, final: false).source, .new)
            XCTAssertEqual(VaultPlan.launch(file: file, copy: { .found(AppState()) }, final: false).source, .new)
        }
    }

    /// iPhone seit dem Neustart noch nicht entsperrt: warten statt von vorne beginnen
    func testLockedMeansWaiting() throws {
        let copy = try XCTUnwrap(AppState.from(json: sample))
        // Datei gesperrt – auch dann, wenn die Kopie lesbar wäre: Die Datei ist die Hauptquelle
        for c in [VaultPlan.Stored<AppState>.locked, .missing, .found(copy)] {
            XCTAssertEqual(VaultPlan.launch(file: .locked, copy: { c }, final: false).source, .waiting)
        }
        // Keine brauchbare Datei und der Schlüsselbund ist gesperrt: Das heißt nicht „keine Kopie“
        for file in broken + [.missing] {
            XCTAssertEqual(VaultPlan.launch(file: file, copy: { .locked }, final: false).source, .waiting)
        }
    }

    /// Nach dem Entsperren wird nicht mehr gewartet, auch wenn etwas unlesbar bleibt
    func testFinalAttemptAlwaysStarts() throws {
        let copy = try XCTUnwrap(AppState.from(json: sample))
        XCTAssertEqual(VaultPlan.launch(file: .found(sample), copy: { .locked }, final: true).source, .file)
        for file in broken + [.missing, .locked] {
            XCTAssertEqual(VaultPlan.launch(file: file, copy: { .found(copy) }, final: true).source, .copy)
            XCTAssertEqual(VaultPlan.launch(file: file, copy: { .missing }, final: true).source, .new)
            XCTAssertEqual(VaultPlan.launch(file: file, copy: { .locked }, final: true).source, .new)
        }
    }
}
