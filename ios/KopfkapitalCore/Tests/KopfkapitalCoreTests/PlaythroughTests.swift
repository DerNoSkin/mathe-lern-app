import Foundation
import XCTest
@testable import KopfkapitalCore

// Spielt die ganze App durch: vom ersten Start bis zum letzten Tresor, mit Fehlern, Pausentagen und Training zwischendurch.
// Nach jeder Lektion müssen Lernpfad, Zähler, Statistik und Sicherungscode zusammenpassen.

final class PlaythroughTests: XCTestCase {
    override func tearDown() {
        Rand.setSeed(nil)
        super.tearDown()
    }

    /// Spielt eine Lektion zu Ende. Jede Antwort dauert 4–12 s, jede Rückmeldung 2 s. Liefert das Ende der Lektion.
    private func play(_ l: inout LessonSession, from start: Date, errorRate: Double, file: StaticString = #filePath, line: UInt = #line) -> Date {
        var t = start
        for _ in 0 ..< 400 {
            let q = l.question
            let right = !chance(errorRate)
            switch q.type {
            case .input:
                // Über den Ziffernblock tippen, wie in der App
                let value = right ? q.answer! : ((q.answer! + 1) * 10000).rounded() / 10000
                let text = js(value).replacingOccurrences(of: ".", with: ",")
                for c in text { l.key(String(c)) }
                XCTAssertEqual(l.input, text, "Antwort lässt sich nicht eintippen: \(q)", file: file, line: line)
            case .choice:
                l.choose(.index(right ? q.correctIndex! : (q.correctIndex! + 1) % q.options!.count))
            case .tf:
                l.choose(.bool(right ? q.correctBool! : !q.correctBool!))
            }
            t = t.addingTimeInterval(ri(4, 12))
            guard let out = l.submit(now: t) else {
                XCTFail("Antwort nicht angenommen: \(q)", file: file, line: line)
                return t
            }
            switch out {
            case let .feedback(ok):
                XCTAssertEqual(ok, right, "falsch bewertet: \(q)", file: file, line: line)
                t = t.addingTimeInterval(2)
                if l.next(now: t) { return t }
            case let .blitz(ok, _):
                XCTAssertEqual(ok, right, "falsch bewertet: \(q)", file: file, line: line)
                if l.timeLeft(t) <= 0 { return t }
            case let .exam(ok, end):
                XCTAssertEqual(ok, right, "falsch bewertet: \(q)", file: file, line: line)
                if end { return t }
            }
        }
        XCTFail("Lektion endet nicht", file: file, line: line)
        return t
    }

    /// Alles, was nach jeder Lektion stimmen muss.
    private func check(_ s: AppState, path: Int, now: Date, today: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let p = s.pathStats
        XCTAssertEqual(p.lessonsDone, path, file: file, line: line)
        XCTAssertEqual(p.lessonsTotal, 147, file: file, line: line)
        XCTAssertEqual(p.levels.reduce(0, +), p.skillsTotal, file: file, line: line)
        // Lektionen, Antworten und richtige Antworten: gleich, egal ob nach Tagen oder nach Themen gezählt
        let days = s.days.values
        XCTAssertEqual(days.reduce(0) { $0 + $1.p }, path, file: file, line: line)
        XCTAssertEqual(days.reduce(0) { $0 + $1.t }, s.skills.values.reduce(0) { $0 + $1.t }, file: file, line: line)
        XCTAssertEqual(days.reduce(0) { $0 + $1.c }, s.skills.values.reduce(0) { $0 + $1.c }, file: file, line: line)
        XCTAssertEqual(days.reduce(0) { $0 + $1.rt }, s.skills.values.reduce(0) { $0 + $1.timeMs }, file: file, line: line)
        XCTAssertEqual(s.hours.reduce(0, +), s.lessonsDone, file: file, line: line)
        // Statistik: Quoten im gültigen Bereich, Gesamtzeitraum enthält alles
        for r in StatsRange.allCases {
            let sum = s.summary(r, today: today).now
            XCTAssert((0 ... 1).contains(sum.accuracy ?? 0), file: file, line: line)
            XCTAssert(s.series(r, today: today).count > 0, file: file, line: line)
            if r.length == nil { XCTAssertEqual(sum.answers, s.records.totalAnswers, file: file, line: line) }
        }
        XCTAssert(s.skillStats(minAnswers: 1).allSatisfy { (0 ... 1).contains($0.acc) }, file: file, line: line)
        // Prognose: passt zum Rest und liegt in der Zukunft
        if let f = s.forecast(today: today) {
            XCTAssertEqual(f.remaining, 147 - path, file: file, line: line)
            XCTAssertGreaterThan(f.finish, today, file: file, line: line)
        } else {
            XCTAssertEqual(path, 147, file: file, line: line)
        }
        // Erinnerungen: höchstens eine je Tag, nur in der Zukunft, heute nur bei offenem Tagesziel
        let plan = ReminderPlan.entries(s, now: now)
        XCTAssertGreaterThanOrEqual(plan.count, ReminderPlan.days - 1, file: file, line: line)
        XCTAssertEqual(Set(plan.map { Day.str($0.when) }).count, plan.count, file: file, line: line)
        XCTAssert(plan.allSatisfy { $0.when > now && !$0.title.isEmpty && !$0.body.isEmpty }, file: file, line: line)
        if s.todayXP(today) >= s.settings.goal { XCTAssertFalse(plan.contains { $0.offset == 0 }, file: file, line: line) }
        // Offene Fehler: nie negativ, höchstens drei je Art, und die nächste Runde kann jede Art stellen
        XCTAssert(s.mistakes.allSatisfy { (1 ... AppState.mistakeCap).contains($0.value) && MistakeKind(key: $0.key) != nil },
                  "\(s.mistakes)", file: file, line: line)
        // Sicherungscode stellt genau diesen Stand wieder her, Zusammenführen mit sich selbst ändert nichts
        let copy = try AppState.importCode(s.exportCode())
        XCTAssertEqual(copy, s, file: file, line: line)
        XCTAssertEqual(AppState.merge(s, copy), s, file: file, line: line)
    }

    /// Ein Durchlauf reicht für die normale Prüfung. Für eine gründliche Suche: KK_SEEDS=200 swift test --filter Playthrough
    func testWholeCurriculumFromFirstToLastLesson() throws {
        let runs = Int(ProcessInfo.processInfo.environment["KK_SEEDS"] ?? "") ?? 1
        for seed in 1 ... max(1, runs) {
            Rand.setSeed(2025 + seed)
            // Erster Lauf: 15 % Fehler, jeden siebten Tag Pause. Weitere Läufe: andere Fehlerquoten, Pausen und Starttage.
            try playthrough(from: seed == 1 ? "2026-01-05" : Day.add("2026-01-05", Int(ri(0, 1500))),
                            errorRate: seed == 1 ? 0.15 : pick([0, 0.05, 0.3, 0.6, 1]),
                            pause: seed == 1 ? { $0 % 14 == 13 ? 2 : 1 } : { _ in Int(pick([1, 1, 1, 1, 2, 3, 40])) })
            if (testRun?.totalFailureCount ?? 0) > 0 { return XCTFail("fehlgeschlagen bei Lauf \(seed)") }
        }
    }

    private func playthrough(from first: String, errorRate: Double, pause: (Int) -> Int) throws {
        var day = first
        var s = AppState(today: day)
        s.onboarded = true
        s.settings.reminder = true
        s.settings.reminderHour = 21
        var path = 0, taps = 0, fixed = 0, exams = 0
        var unlocked: [String] = []

        while s.currentNode < Curriculum.nodes.count {
            // Je Lerntag zwei Lektionen im Lernpfad und eine Trainingsrunde
            day = Day.add(day, pause(path))
            var now = Day.parse(day).addingTimeInterval(6 * 3600) // Day.parse liefert 12 Uhr, gelernt wird um 18 Uhr
            for _ in 0 ..< 2 where s.currentNode < Curriculum.nodes.count {
                let at = s.currentNode
                let node = Curriculum.nodes[at]
                var l: LessonSession
                switch node {
                case let .skill(_, id): l = .skillLesson(id, state: s, now: now)
                case let .review(u, _): l = .review(u, now: now)
                }
                let end = play(&l, from: now, errorRate: errorRate)
                let before = s.todayXP(day)
                let r = l.finish(into: &s, now: end, today: day)
                path += 1
                taps += r.answered
                XCTAssertEqual(Day.str(end), day)
                XCTAssertEqual(s.todayXP(day), before + r.xp)
                XCTAssertLessThanOrEqual(Double(r.ms), end.timeIntervalSince(now) * 1000 + 1)
                XCTAssertGreaterThan(r.ms, 0)
                // Der Pfad geht nie rückwärts und immer nur einen Knoten weiter
                XCTAssert(s.currentNode == at || s.currentNode == at + 1, "Knoten \(at) → \(s.currentNode)")
                unlocked += r.achievements.map(\.id)
                try check(s, path: path, now: end, today: day)
                now = end.addingTimeInterval(60)
            }
            var extra = path % 4 == 0 ? LessonSession.blitz(state: s, today: day, now: now) : LessonSession.daily(state: s, today: day, now: now)
            XCTAssertNotNil(extra)
            if extra != nil {
                let end = play(&extra!, from: now, errorRate: errorRate)
                let r = extra!.finish(into: &s, now: end, today: day)
                unlocked += r.achievements.map { $0.id }
                try check(s, path: path, now: end, today: day)
                now = end.addingTimeInterval(60)
            }
            // Ab und zu eine Probeprüfung
            if path % 6 == 0, var l = LessonSession.exam(state: s, now: now) {
                XCTAssertEqual(l.slots, 20)
                let end = play(&l, from: now, errorRate: errorRate)
                XCTAssertEqual(l.phase, .over)
                XCTAssertNil(l.submit(now: end))
                let r = l.finish(into: &s, now: end, today: day)
                exams += 1
                XCTAssertEqual(r.answered, 20)
                XCTAssertEqual(r.missed.count, 20 - r.right)
                XCTAssertGreaterThanOrEqual(s.examBest, r.accuracy)
                unlocked += r.achievements.map(\.id)
                try check(s, path: path, now: end, today: day)
                now = end.addingTimeInterval(60)
            }
            // Jeden zweiten Tag die offenen Fehler angehen
            let open = s.openMistakes
            if path % 4 != 0, var l = LessonSession.mistakes(state: s, now: now) {
                XCTAssertEqual(l.slots, min(10, open))
                let end = play(&l, from: now, errorRate: errorRate)
                let right = l.log.filter { $0.ok && !$0.retry }.count
                let r = l.finish(into: &s, now: end, today: day)
                fixed += r.fixed
                XCTAssertEqual(r.fixed, right)
                XCTAssertEqual(s.openMistakes, open - right)
                XCTAssertEqual(r.perfect, right == l.slots && l.slots >= 5)
                unlocked += r.achievements.map(\.id)
                try check(s, path: path, now: end, today: day)
            } else if open == 0 {
                XCTAssertNil(LessonSession.mistakes(state: s))
            }
        }
        XCTAssertEqual(fixed > 0, errorRate > 0 && errorRate < 1)

        XCTAssertGreaterThan(exams, 5)
        XCTAssertEqual(path, 147)
        XCTAssertEqual(s.pathStats.fraction, 1)
        XCTAssertEqual(s.pathStats.unitsDone, Curriculum.units.count)
        XCTAssertNil(s.forecast(today: day))
        XCTAssert(Curriculum.units.indices.allSatisfy { s.unitDone($0) && s.unitProgress($0) == 1 })
        XCTAssertEqual(unlocked.count, Set(unlocked).count, "Erfolg doppelt gemeldet")
        XCTAssertEqual(Set(unlocked), Set(s.ach.keys))
        // Nach dem Ende geht es weiter: Üben, Tagestraining und Blitzrunde bleiben möglich
        XCTAssertNotNil(LessonSession.daily(state: s, today: day))
        XCTAssertNotNil(LessonSession.blitz(state: s, today: day))
        XCTAssertEqual(LessonSession.practice(Curriculum.allSkills[0].id, state: s).slots, 8)
        print("Durchgespielt: \(taps) Antworten in 147 Lektionen, \(duration(s.records.totalMs)) Lernzeit an \(s.records.activeDays) Tagen")
    }

    /// Einstufungstest: Nach dem Überspringen geht es an der richtigen Stelle weiter, für jede Einheit.
    func testJumpToEveryUnit() throws {
        Rand.setSeed(7)
        for target in 1 ..< Curriculum.units.count {
            var s = AppState(today: "2026-01-05")
            let now = Day.parse("2026-01-05")
            var l = LessonSession.jump(to: target, from: s.currentUnit, now: now)
            let end = play(&l, from: now, errorRate: 0)
            let r = l.finish(into: &s, now: end, today: "2026-01-05")
            XCTAssertFalse(r.failed)
            XCTAssertEqual(s.currentUnit, target)
            XCTAssertEqual(Curriculum.nodes[s.currentNode], Curriculum.nodes.first { $0.unit == target })
            XCTAssertEqual(try AppState.importCode(s.exportCode()), s)
        }
    }
}
