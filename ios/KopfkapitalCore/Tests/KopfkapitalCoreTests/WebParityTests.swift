import Foundation
import XCTest
@testable import KopfkapitalCore

// Lernstand, Statistik und Abgleich gegen die Web-App: Beide spielen dieselben Lektionen (gleicher Seed, gleiche Fehler)
// und müssen auf denselben Stand kommen. Die Vergleichsdaten erzeugt `node tools/ios-fixtures.mjs`.

private struct Progress: Decodable {
    struct Step: Decodable { let kind: String; let seed: Int; let day: String; let hour: Int; let miss: Int; let hint: Bool? }
    struct Run: Decodable { let start: String; let steps: [Step]; let results: [String]; let today: String; let state: AppState; let report: [String] }
    struct Sync: Decodable { let base: AppState; let a: AppState; let b: AppState; let merged: AppState; let ab: AppState; let ba: AppState }
    struct Plan: Decodable {
        struct Rec: Decodable, Equatable { let device: String; let ack: String?; let base: AppState?; let push: SyncRecord.Push? }
        let local: AppState; let file: SyncFile?; let rec: Rec; let state: AppState; let out: SyncFile?; let next: Rec
    }
    let runs: [Run]
    let syncs: [Sync]
    struct Streak: Decodable { let pattern: String; let out: String }
    let plans: [Plan]
    let streaks: [Streak]
    struct Habit: Decodable { let state: AppState; let quests: [String]; let days: Int; let weeks: [String] }
    let habits: [Habit]

    static func load() throws -> Progress {
        let url = Bundle.module.url(forResource: "progress", withExtension: "json", subdirectory: "Fixtures")!
        return try JSONDecoder().decode(Progress.self, from: Data(contentsOf: url))
    }
}

final class WebParityTests: XCTestCase {
    override func tearDown() { Rand.setSeed(nil) }

    private func play(_ s: inout AppState, _ step: Progress.Step) -> String {
        let p = step.day.split(separator: "-").map { Int($0)! }
        let now = Day.calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: step.hour))!
        Rand.setSeed(step.seed)
        var made: LessonSession?
        switch step.kind {
        case "jump": made = .jump(to: 2, from: s.currentUnit, now: now)
        case "train": made = .daily(state: s, today: step.day, now: now)
        case "mistakes": made = .mistakes(state: s, now: now)
        case "blitz": made = .blitz(state: s, today: step.day, now: now)
        case "exam": made = .exam(state: s, now: now)
        case "custom":
            let list = TrainingChoice.presets(s, today: step.day)
            if !list.isEmpty {
                let c = TrainingChoice(s, Set(list[step.seed % list.count].skills), count: TrainingChoice.counts[step.seed % 3],
                                       mode: TrainingChoice.Mode.allCases[(step.seed >> 1) % 3])
                made = .custom(c, state: s, now: now)
            }
        case "practice": made = s.startedSkills.first.map { .practice($0, state: s, now: now) }
        default: break
        }
        var l: LessonSession
        if let made { l = made } else {
            switch Curriculum.nodes[s.currentNode] {
            case let .skill(_, id): l = .skillLesson(id, state: s, now: now)
            case let .review(u, _): l = .review(u, now: now)
            }
        }
        var t = now
        for k in 0 ..< 60 {
            let q = l.question
            let ok = (k * 7 + step.seed) % step.miss != 0
            if step.hint == true, (k + step.seed) % 3 == 0 { for _ in 0 ... k % 2 { _ = l.hint() } }
            switch q.type {
            case .input:
                for c in ok ? js(q.answer!).replacingOccurrences(of: ".", with: ",") : "9999999" { l.key(String(c)) }
            case .choice: l.choose(.index(ok ? q.correctIndex! : (q.correctIndex! + 1) % q.options!.count))
            case .tf: l.choose(.bool(ok ? q.correctBool! : !q.correctBool!))
            }
            t += Double(1500 + (k * 977 + step.seed) % 9000) / 1000
            let out = l.submit(now: t)
            if case let .exam(_, end)? = out {
                if end { break }
                continue
            }
            if case .blitz? = out {
                if l.timeLeft(t) <= 0 { break }
                continue
            }
            t += 0.8
            if l.next(now: t) { break }
        }
        let r = l.finish(into: &s, now: t, today: step.day)
        Rand.setSeed(nil)
        return "\(r.kind.rawValue) \(r.xp) \(r.perfect ? 1 : 0) \(r.right)/\(r.answered) \(r.ms) \(r.failed ? 1 : 0) \(r.score) "
            + "\(r.streakStarted ? 1 : 0) \(r.goalReached ? 1 : 0) \(r.fixed) \(r.accuracy) \(r.examBest) "
            + "\(r.missed.map { $0.given.replacingOccurrences(of: " ", with: "_") }.joined(separator: "|")) \(r.achievements.map(\.id).joined(separator: ",")) "
            + "\(r.quests.map { "\($0.kind.rawValue)\($0.goal)" }.joined(separator: ",")) \(r.questsDone ? 1 : 0)"
    }

    private func f(_ x: Double?) -> String { x.map { String(format: "%.9f", $0) } ?? "-" }

    private func shield(_ s: AppState, _ today: String) -> String {
        let i = s.streakInfo(today)
        return "shield \(i.run) \(i.have) \(i.next) \(i.earned ? 1 : 0) \(s.bestStreak) \(i.saved.joined(separator: ","))"
    }

    private func per(_ p: PeriodStats) -> String {
        "\(p.xp) \(p.lessons) \(p.answers) \(p.correct) \(p.ms) \(p.rt) \(p.rn) \(p.path) \(p.activeDays) \(p.days) \(f(p.accuracy)) \(f(p.avgAnswerMs))"
    }

    private func questLine(_ s: AppState, _ day: String) -> String {
        "\(day) " + s.quests(day).enumerated().map { i, q in
            "\(q.text(finished: i % 2 == 1)) \(q.kind.rawValue) \(q.value)/\(q.goal) \(q.done ? 1 : 0)"
        }.joined(separator: " ; ")
    }

    private func weekLine(_ s: AppState, _ today: String) -> String {
        guard let from = s.lastWeek(today: today) else { return "\(today) -" }
        let w = s.weekReview(from)
        let about: String
        switch w.topic {
        case nil: about = "-"
        case let .better(t)?: about = "besser \(t.id) \(t.title) \(t.unit) \(f(t.early.acc)) \(f(t.recent.acc)) \(f(t.early.ms)) \(f(t.recent.ms))"
        case let .strong(t)?: about = "stark \(t.id) \(t.title) \(t.unit) \(f(t.acc)) \(t.answers)"
        }
        return "\(today) \(WeekReview.isFresh(from, today: today) ? 1 : 0) \(from) \(w.to) | \(per(w.now)) | \(w.before.map { per($0) } ?? "-") | \(about) | \(w.title) \(w.text)"
    }

    private func report(_ s: AppState, _ today: String) -> [String] {
        var out: [String] = []
        for r in StatsRange.allCases {
            let x = s.summary(r, today: today)
            out.append("summary \(r.rawValue) \(x.from) | \(per(x.now)) | \(x.before.map { per($0) } ?? "-")")
            out.append("series \(r.rawValue) " + s.series(r, today: today).map { "\($0.id) \($0.label) \($0.detail) \($0.current ? 1 : 0) \(per($0.stats))" }.joined(separator: " ; "))
        }
        if let i = s.improvement() {
            out.append("improvement \(i.earlyFrom) \(i.earlyTo) \(i.recentFrom) \(i.recentTo) | \(per(i.early)) | \(per(i.recent))")
        } else { out.append("improvement -") }
        out.append("trends " + s.skillTrends.map { "\($0.id) \(f($0.early.acc)) \(f($0.early.ms)) \(f($0.recent.acc)) \(f($0.recent.ms))" }.sorted().joined(separator: " ; "))
        out.append("skills " + s.skillStats().map { "\($0.id) \($0.lv) \($0.answers) \(f($0.acc)) \($0.basis) \(f($0.avgMs))" }.joined(separator: " ; "))
        out.append("weak " + s.weaknesses().map { "\(f($0.acc)) \($0.answers)" }.joined(separator: " ") + " strong " + s.strengths().map { "\(f($0.acc)) \($0.answers)" }.joined(separator: " "))
        out.append("units " + s.unitStats.map { "\($0.answers) \(f($0.acc)) \(f($0.avgMs)) \(f($0.progress))" }.joined(separator: " ; "))
        let p = s.pathStats
        out.append("path \(p.lessonsDone) \(p.lessonsTotal) \(p.mastered) \(p.started) \(p.unitsDone) \(p.reviewsDone) " + p.levels.map { "\($0)" }.joined(separator: " "))
        if let c = s.forecast(today: today) {
            out.append("forecast \(c.remaining) \(f(c.perDay)) \(f(c.daysPerWeek)) \(c.learnDays) \(c.calendarDays) \(c.finish) \(c.measured ? 1 : 0)")
        } else { out.append("forecast -") }
        let r = s.records
        let rec = { (x: DayRecord?) -> String in x.map { "\($0.day) \($0.value)" } ?? "-" }
        out.append("records \(r.bestStreak) \(rec(r.bestXP)) \(rec(r.mostAnswers)) \(rec(r.longestTime)) \(rec(r.fastestDay)) \(r.comboBest) \(r.blitzBest) \(r.perfect) \(r.totalMs) \(r.totalAnswers) \(r.activeDays) \(r.examBest) \(r.questDays)")
        out.append("quests " + questLine(s, today))
        out.append("week " + weekLine(s, today))
        out.append("parts " + s.dayParts.map { "\($0.lessons)" }.joined(separator: " "))
        out.append("calendar " + s.activityCalendar(weeks: 16, today: today).flatMap { $0 }.map { "\($0.id) \($0.xp) \($0.level) \($0.future ? 1 : 0)" }.joined(separator: " ; "))
        out.append("basics \(s.totalXP) \(s.lessonsDone) \(f(s.accuracy)) \(s.streak(today)) \(s.bestStreak) \(s.currentNode) \(s.currentUnit) \(s.openMistakes) \(s.examBest)")
        out.append(shield(s, today))
        out.append("custom " + TrainingChoice.presets(s, today: today).map { x -> String in
            let c = TrainingChoice(s, Set(x.skills), count: 20, mode: .easy)
            return "\(x.id) \(x.skills.joined(separator: ",")) \(c.name(s)) \(c.xp(s))"
        }.joined(separator: " ; ") + " | " + TrainingChoice.first(s).skills.joined(separator: ","))
        return out
    }

    func testSameLessonsSameProgress() throws {
        for (k, run) in try Progress.load().runs.enumerated() {
            var s = AppState(today: run.start)
            for (i, step) in run.steps.enumerated() {
                XCTAssertEqual(play(&s, step), run.results[i], "Stand \(k), Lektion \(i)")
            }
            s.updatedAt = 0
            XCTAssertEqual(s, run.state, "Stand \(k)")
            for (a, b) in zip(report(s, run.today), run.report) { XCTAssertEqual(a, b, "Stand \(k)") }
        }
    }

    func testSameStreaks() throws {
        for x in try Progress.load().streaks {
            var s = AppState(today: "2026-03-02")
            for (i, c) in x.pattern.enumerated() where c == "x" { s.addDay(xp: 10, n: 1, today: Day.add("2026-03-02", i)) }
            XCTAssertEqual(shield(s, Day.add("2026-03-02", x.pattern.count - 1)), x.out, x.pattern)
        }
    }

    /// Tagesaufgaben und Wochenrückblicke über viele Tage: dieselbe Auswahl, derselbe Stand, derselbe Satz
    func testSameQuestsAndWeeks() throws {
        for (k, x) in try Progress.load().habits.enumerated() {
            for line in x.quests { XCTAssertEqual(questLine(x.state, String(line.prefix(10))), line, "Stand \(k)") }
            XCTAssertEqual(x.state.questDays, x.days, "Stand \(k)")
            for line in x.weeks { XCTAssertEqual(weekLine(x.state, String(line.prefix(10))), line, "Stand \(k)") }
        }
    }

    func testSameMerge() throws {
        for (k, x) in try Progress.load().syncs.enumerated() {
            XCTAssertEqual(AppState.merge(x.a, x.b), x.merged, "Abgleich \(k)")
            XCTAssertEqual(AppState.mergeSync(local: x.a, remote: x.b, base: x.base), x.ab, "Abgleich \(k) a←b")
            XCTAssertEqual(AppState.mergeSync(local: x.b, remote: x.a, base: x.base), x.ba, "Abgleich \(k) b←a")
        }
    }

    /// Ohne Netz auf beiden Geräten gelernt: Alles wird zusammengezählt, ein zweiter Abgleich ändert nichts mehr
    func testSyncAddsBothSides() throws {
        let x = try Progress.load().syncs[0]
        let m = AppState.mergeSync(local: x.a, remote: x.b, base: x.base)
        XCTAssertEqual(m.totalXP, x.a.totalXP + x.b.totalXP - x.base.totalXP)
        XCTAssertEqual(m.lessonsDone, x.a.lessonsDone + x.b.lessonsDone - x.base.lessonsDone)
        XCTAssertEqual(AppState.mergeSync(local: m, remote: m, base: m), m)
        // Danach holt sich das zweite Gerät das Ergebnis: dort kam seit seinem letzten Abgleich nichts dazu, was fehlt
        XCTAssertEqual(AppState.mergeSync(local: x.b, remote: m, base: x.b), m)
    }

    /// Eine Runde Abgleich: gleicher Stand, gleiche Datei, gleicher Merkzettel wie in der Web-App
    func testSamePlan() throws {
        for (k, x) in try Progress.load().plans.enumerated() {
            var rec = SyncRecord(device: x.rec.device)
            (rec.ack, rec.base, rec.push) = (x.rec.ack, x.rec.base, x.rec.push)
            let p = SyncPlan.plan(local: x.local, file: x.file, rec: rec, id: "neu")
            XCTAssertEqual(p.state, x.state, "Runde \(k)")
            XCTAssertEqual(p.file, x.out, "Runde \(k)")
            XCTAssertEqual(Progress.Plan.Rec(device: p.rec.device, ack: p.rec.ack, base: p.rec.base, push: p.rec.push), x.next, "Runde \(k)")
        }
    }
}
