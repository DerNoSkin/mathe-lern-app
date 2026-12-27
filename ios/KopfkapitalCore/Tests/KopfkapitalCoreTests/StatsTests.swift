import Foundation
import XCTest
@testable import KopfkapitalCore

// Tests für die Statistik: Zeitmessung in der Lektion, Speichern und Zusammenführen der neuen Felder,
// Zeiträume, Verbesserung, Fortschritt, Prognose, Rekorde und Anzeige von Zeiten.

final class StatsTests: XCTestCase {
    let T = Day.str()

    /// Beantwortet die aktuelle Aufgabe zum Zeitpunkt `at` richtig oder falsch.
    func answer(_ l: inout LessonSession, right: Bool, at: Date) -> LessonSession.SubmitOutcome? {
        let q = l.question
        switch q.type {
        case .input:
            l.input = js(right ? q.answer! : q.answer! + 1).replacingOccurrences(of: ".", with: ",")
        case .choice:
            l.choose(.index(right ? q.correctIndex! : (q.correctIndex! + 1) % q.options!.count))
        case .tf:
            l.choose(.bool(right ? q.correctBool! : !q.correctBool!))
        }
        return l.submit(now: at)
    }

    // MARK: Zeitmessung

    func testAnswerTimesAndActiveTimeAreMeasuredAndCapped() {
        var s = AppState(today: T)
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var l = LessonSession(kind: .practice, questions: Engine.skillLesson("add", 1, 3), skill: "add", unit: 0, now: t0)
        // 1. Aufgabe: 4 s, dann 2 s Rückmeldung lesen
        _ = answer(&l, right: true, at: t0 + 4)
        XCTAssertFalse(l.next(now: t0 + 6))
        // 2. Aufgabe: App 10 Minuten verlassen → zählt höchstens 60 s; Rückmeldung 5 Minuten → höchstens 30 s
        _ = answer(&l, right: false, at: t0 + 606)
        XCTAssertFalse(l.next(now: t0 + 906))
        // 3. Aufgabe und Wiederholung der falschen
        _ = answer(&l, right: true, at: t0 + 909)
        XCTAssertFalse(l.next(now: t0 + 910))
        _ = answer(&l, right: true, at: t0 + 915)
        XCTAssert(l.next(now: t0 + 917))
        XCTAssertEqual(l.log.map(\.ms), [4000, 60000, 3000, 5000])
        XCTAssertEqual(l.log.map(\.ok), [true, false, true, true])
        // Antworten 72 s + Rückmeldungen 2 + 30 + 1 s + die letzte bis zum Abschluss (2 s)
        let r = l.finish(into: &s, now: t0 + 917, today: T)
        XCTAssertEqual(r.ms, 72000 + 33000 + 2000)
        let d = s.days[T]!
        XCTAssertEqual(d.ms, 107_000)
        XCTAssertEqual(d.rt, 72000)
        XCTAssertEqual(d.rn, 4)
        XCTAssertEqual(d.p, 0, "Üben zählt nicht als Lernpfad-Lektion")
        let k = s.skills["add"]!
        XCTAssertEqual(k.timed, 4)
        XCTAssertEqual(k.timeMs, 72000)
        XCTAssertEqual(k.early, [81, 1200, 61, 101])
        XCTAssertEqual(s.comboBest, 2)
        XCTAssertEqual(s.hours.reduce(0, +), 1)
    }

    func testBlitzCountsPlayedTimeAndPathLessonsAreCounted() {
        var s = AppState(today: T)
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var b = LessonSession(kind: .blitz, questions: Engine.skillLesson("add", 1, 30), pool: [Engine.PoolItem(id: "add", lv: 1, w: 1)], now: t0)
        _ = answer(&b, right: true, at: t0 + 3)
        _ = answer(&b, right: true, at: t0 + 5)
        XCTAssertEqual(b.log.map(\.ms), [3000, 2000], "nächste Aufgabe zählt ab der letzten Antwort")
        _ = b.finish(into: &s, now: t0 + 75, today: T)
        XCTAssertEqual(s.days[T]?.ms, 60000, "Blitzrunde: höchstens die 60 Sekunden")

        var l = LessonSession.skillLesson("add", state: s)
        var finished = false
        var t = t0 + 100
        while !finished {
            _ = answer(&l, right: true, at: t)
            t += 3
            finished = l.next(now: t)
        }
        _ = l.finish(into: &s, now: t, today: T)
        XCTAssertEqual(s.days[T]?.p, 1)
        XCTAssertEqual(s.days[T]?.n, 2)
    }

    // MARK: Speichern

    func testSkillHistoryKeepsFirstAndLastAnswers() {
        var k = SkillProgress()
        for i in 0 ..< 25 { k.addTimed(ok: i % 2 == 0, ms: 1000 * (i + 1)) }
        XCTAssertEqual(k.timed, 25)
        XCTAssertEqual(k.early.count, 10)
        XCTAssertEqual(k.recent.count, 10)
        XCTAssertEqual(SkillProgress.window(k.early), SkillProgress.Window(n: 10, acc: 0.5, ms: 5500))
        XCTAssertEqual(SkillProgress.window(k.recent)?.ms, 20500)
        XCTAssertEqual(SkillProgress.encode(ok: true, ms: 999_999), 1201, "höchstens 60 s")
        XCTAssertEqual(SkillProgress.encode(ok: false, ms: 6449), 128)
    }

    func testNewFieldsRoundTripAndStayOutOfOldCodes() throws {
        var s = AppState(today: T)
        s.recordAnswer("add", true, today: T) // ohne Zeit (wie früher)
        s.addDay(xp: 10, n: 1, c: 1, t: 1, ms: 5000, today: T)
        let plain = String(decoding: s.json(), as: UTF8.self)
        XCTAssertFalse(plain.contains("\"rt\""))
        XCTAssertFalse(plain.contains("\"e\""))

        s.recordAnswer("add", false, ms: 7300, today: T)
        s.addDay(rt: 7300, rn: 1, p: 1, today: T)
        s.comboBest = 12
        s.hours[19] = 3
        let back = try AppState.importCode(s.exportCode())
        XCTAssertEqual(back, s)
        XCTAssertEqual(back.skills["add"]?.recent, [146])
        XCTAssertEqual(back.days[T]?.p, 1)

        // Ältere oder beschädigte Werte: Standardwerte, kein Absturz
        let old = try JSONDecoder().decode(AppState.self, from: Data(#"{"v":1,"hours":[1,2,"x"],"skills":{"add":{"lv":2,"e":[5,-1,99999,7.2],"k":3}}}"#.utf8))
        XCTAssertEqual(old.hours, Array(repeating: 0, count: 24))
        XCTAssertEqual(old.skills["add"]?.early, [5, 7], "ungültige Werte fallen weg")
        XCTAssertEqual(old.skills["add"]?.timed, 3)
        let other = try JSONDecoder().decode(AppState.self, from: Data(#"{"v":1,"hours":[1,2],"skills":{"add":{"lv":2,"e":"kaputt"}}}"#.utf8))
        XCTAssertEqual(Array(other.hours.prefix(3)), [1, 2, 0])
        XCTAssertEqual(other.hours.count, 24)
        XCTAssertEqual(other.skills["add"]?.early, [])
        XCTAssertEqual(other.skills["add"]?.lv, 2)
    }

    func testMergeTakesTimingFromStateWithMoreMeasurements() {
        var a = AppState(today: "2026-12-01")
        var b = AppState(today: "2026-12-01")
        a.updatedAt = 2
        b.updatedAt = 1
        a.recordAnswer("add", true, ms: 4000, today: "2026-12-01")
        for _ in 0 ..< 3 { b.recordAnswer("add", false, ms: 9000, today: "2026-12-01") }
        a.days["2026-12-01"] = DayStat(xp: 30, n: 3, c: 20, t: 24, ms: 1000, rt: 100, rn: 1, p: 1)
        b.days["2026-12-01"] = DayStat(xp: 10, n: 1, c: 8, t: 8, ms: 2000, rt: 900, rn: 8, p: 2)
        a.hours[8] = 2
        b.hours[8] = 1
        b.hours[20] = 4
        b.comboBest = 9
        let m = AppState.merge(a, b)
        XCTAssertEqual(m.skills["add"]?.timed, 3)
        XCTAssertEqual(m.skills["add"]?.timeMs, 27000)
        XCTAssertEqual(m.skills["add"]?.t, 3)
        XCTAssertEqual(m.days["2026-12-01"], DayStat(xp: 30, n: 3, c: 20, t: 24, ms: 2000, rt: 900, rn: 8, p: 2))
        XCTAssertEqual(m.hours[8], 2)
        XCTAssertEqual(m.hours[20], 4)
        XCTAssertEqual(m.comboBest, 9)
    }

    // MARK: Zeiträume

    func testSummaryComparesWithPreviousPeriod() {
        var s = AppState(today: Day.add(T, -20))
        s.days[T] = DayStat(xp: 20, n: 2, c: 15, t: 16, ms: 300_000, rt: 96000, rn: 16, p: 2)
        s.days[Day.add(T, -6)] = DayStat(xp: 10, n: 1, c: 8, t: 8, ms: 120_000, rt: 64000, rn: 8, p: 1)
        s.days[Day.add(T, -7)] = DayStat(xp: 15, n: 1, c: 6, t: 8, ms: 100_000, rt: 80000, rn: 8, p: 1)
        let w = s.summary(.week, today: T)
        XCTAssertEqual(w.now.lessons, 3)
        XCTAssertEqual(w.now.activeDays, 2)
        XCTAssertEqual(w.now.days, 7)
        XCTAssertEqual(w.now.ms, 420_000)
        XCTAssertEqual(w.now.accuracy!, 23.0 / 24.0, accuracy: 1e-9)
        XCTAssertEqual(w.now.avgAnswerMs!, 160_000.0 / 24.0, accuracy: 1e-9)
        XCTAssertEqual(w.before?.lessons, 1)
        XCTAssertEqual(w.before?.avgAnswerMs, 10000)

        let all = s.summary(.all, today: T)
        XCTAssertNil(all.before)
        XCTAssertEqual(all.now.lessons, 4)
        XCTAssertEqual(all.now.days, 21)

        // Ganz neu: Den Zeitraum davor gab es noch nicht
        var fresh = AppState(today: T)
        fresh.days[T] = DayStat(xp: 10, n: 1)
        XCTAssertNil(fresh.summary(.week, today: T).before)
    }

    func testSeriesHasOnePointPerDayOrWeek() {
        var s = AppState(today: Day.add(T, -40))
        s.days[Day.add(T, -1)] = DayStat(xp: 10, n: 1, c: 7, t: 8)
        let week = s.series(.week, today: T)
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(week.last?.id, T)
        XCTAssert(week.last!.current)
        XCTAssertEqual(week[5].stats.xp, 10)
        XCTAssertEqual(s.series(.month, today: T).count, 30)

        let all = s.series(.all, today: T)
        XCTAssert(all.count >= 6 && all.count <= 8, "\(all.count) Wochen")
        XCTAssertEqual(all.last?.id, Day.monday(T))
        XCTAssertEqual(all.map { $0.stats.xp }.reduce(0, +), 10)
        XCTAssertEqual(AppState(today: T).series(.all, today: T).count, 4, "mindestens 4 Wochen")

        // Mehr als ein halbes Jahr: Monate
        var long = AppState(today: Day.add(T, -400))
        long.days[Day.add(T, -400)] = DayStat(xp: 5, n: 1)
        let months = long.series(.all, today: T)
        XCTAssert(months.count >= 13 && months.count <= 15, "\(months.count) Monate")
        XCTAssertEqual(months.map { $0.stats.xp }.reduce(0, +), 5)
        XCTAssertEqual(AppState.nextMonth("2026-12-01"), "2027-01-01")
        XCTAssertEqual(AppState.monthsBack("2026-12-01", 13), "2025-11-01")
        XCTAssertEqual(AppState.monthsBack("2026-01-01", 1), "2025-12-01")

        // Unsinnig frühes Datum (beschädigter Stand): höchstens 5 Jahre in Monaten, kein Hänger
        var odd = AppState(today: "0001-01-01")
        odd.days["0001-01-01"] = DayStat(xp: 5, n: 1)
        let capped = odd.series(.all, today: T)
        XCTAssertEqual(capped.count, AppState.maxMonths)
        XCTAssertEqual(capped.last?.id, String(T.prefix(7)) + "-01")
        XCTAssertEqual(AppState(today: T).activityCalendar(weeks: 0, today: T).first?.first?.id, Day.monday(T))
    }

    func testMondayAndDayCount() {
        XCTAssertEqual(Day.monday("2026-12-21"), "2026-12-21") // Montag
        XCTAssertEqual(Day.monday("2026-12-27"), "2026-12-21") // Sonntag
        XCTAssertEqual(Day.count(from: "2026-12-01", to: "2026-12-31"), 31)
        XCTAssertEqual(Day.count(from: "2026-03-28", to: "2026-03-30"), 3) // Zeitumstellung
        XCTAssertEqual(Day.count(from: "2026-12-02", to: "2026-12-01"), 0)
        XCTAssertEqual(Day.short("2026-01-05"), "5.1.")
    }

    // MARK: Verbesserung

    func testImprovementComparesFirstAndLastDays() {
        var s = AppState(today: "2026-11-01")
        s.days["2026-11-01"] = DayStat(xp: 10, n: 1, c: 20, t: 30, rt: 300_000, rn: 30)
        s.days["2026-11-02"] = DayStat(xp: 10, n: 1, c: 10, t: 12, rt: 120_000, rn: 12)
        s.days["2026-11-10"] = DayStat(xp: 10, n: 1, c: 20, t: 20, rt: 120_000, rn: 20)
        s.days["2026-11-20"] = DayStat(xp: 10, n: 1, c: 40, t: 42, rt: 210_000, rn: 42)
        let i = s.improvement(minAnswers: 40)!
        XCTAssertEqual(i.earlyFrom, "2026-11-01")
        XCTAssertEqual(i.earlyTo, "2026-11-02")
        XCTAssertEqual(i.recentFrom, "2026-11-20")
        XCTAssertEqual(i.early.avgAnswerMs, 10000)
        XCTAssertEqual(i.recent.avgAnswerMs, 5000)
        XCTAssertNil(s.improvement(minAnswers: 60), "Anfang und Ende dürfen sich nicht überschneiden")
    }

    func testSkillTrendsStrengthsAndWeaknesses() {
        var s = AppState(today: T)
        // „add“: anfangs langsam und unsicher, jetzt schnell und sicher
        for i in 0 ..< 24 { s.recordAnswer("add", i >= 12 || i % 2 == 0, ms: i < 12 ? 9000 : 4000, today: T) }
        // „sub“: zu wenig Messungen für einen Verlauf, aber schwach
        for i in 0 ..< 10 { s.recordAnswer("sub", i % 2 == 0, ms: 8000, today: T) }
        let trends = s.skillTrends
        XCTAssertEqual(trends.map(\.id), ["add"])
        XCTAssertEqual(trends[0].accGain, 50, accuracy: 1e-9)
        XCTAssertEqual(trends[0].secGain, 5, accuracy: 1e-9)
        XCTAssertEqual(s.strengths().map(\.id), ["add"])
        XCTAssertEqual(s.weaknesses().map(\.id), ["sub"])
        // Quote aus den letzten 10 von 24 Antworten bzw. aus allen 10
        XCTAssertEqual(s.strengths()[0].basis, 10)
        XCTAssertEqual(s.strengths()[0].answers, 24)
        XCTAssertEqual(s.weaknesses()[0].basis, 10)
        XCTAssertEqual(s.weaknesses()[0].answers, 10)
        XCTAssertEqual(s.unitStats.count, Curriculum.units.count)
        XCTAssertEqual(s.unitStats[0].answers, 34)
    }

    // MARK: Fortschritt und Prognose

    func testPathStatsAndForecast() {
        var s = AppState(today: Day.add(T, -9))
        let total = Curriculum.allSkills.count * Curriculum.levels + Curriculum.units.count
        XCTAssertEqual(s.pathStats.lessonsTotal, total)
        XCTAssertEqual(s.pathStats.remaining, total)
        // Ohne Tempo: aus dem Tagesziel (20 XP ≈ 2 Lektionen pro Tag)
        let guess = s.forecast(today: T)!
        XCTAssertFalse(guess.measured)
        XCTAssertEqual(guess.learnDays, (total + 1) / 2)
        XCTAssertEqual(guess.calendarDays, guess.learnDays)

        s.completeUnitsBefore(1, today: T)
        let u0 = Curriculum.units[0].skills.count
        XCTAssertEqual(s.pathStats.mastered, u0)
        XCTAssertEqual(s.pathStats.unitsDone, 1)
        XCTAssertEqual(s.pathStats.lessonsDone, u0 * Curriculum.levels + 1)
        XCTAssertEqual(s.pathStats.levels[Curriculum.levels], u0)

        // Jeden zweiten Tag 3 Lernpfad-Lektionen
        for k in stride(from: 0, to: 10, by: 2) { s.days[Day.add(T, -k)] = DayStat(xp: 30, n: 3, p: 3) }
        let f = s.forecast(today: T)!
        XCTAssert(f.measured)
        XCTAssertEqual(f.perDay, 3)
        XCTAssertEqual(f.daysPerWeek, 3.5, accuracy: 1e-9)
        XCTAssertEqual(f.learnDays, Int((Double(f.remaining) / 3).rounded(.up)))
        XCTAssertEqual(f.calendarDays, f.learnDays * 2)
        XCTAssertEqual(f.finish, Day.add(T, f.calendarDays))

        s.completeUnitsBefore(Curriculum.units.count, today: T)
        XCTAssertNil(s.forecast(today: T), "alles geschafft")
    }

    // MARK: Rekorde, Tageszeiten, Kalender

    func testRecordsDayPartsAndCalendar() {
        var s = AppState(today: Day.add(T, -30))
        s.settings.goal = 20
        s.days[Day.add(T, -3)] = DayStat(xp: 45, n: 4, c: 30, t: 32, ms: 600_000, rt: 192_000, rn: 32)
        s.days[Day.add(T, -1)] = DayStat(xp: 15, n: 1, c: 10, t: 40, ms: 900_000, rt: 120_000, rn: 15)
        s.days[T] = DayStat(xp: 8, n: 1, c: 8, t: 8, ms: 60000, rt: 40000, rn: 8)
        s.comboBest = 17
        let r = s.records
        XCTAssertEqual(r.bestXP, DayRecord(day: Day.add(T, -3), value: 45))
        XCTAssertEqual(r.mostAnswers, DayRecord(day: Day.add(T, -1), value: 40))
        XCTAssertEqual(r.longestTime, DayRecord(day: Day.add(T, -1), value: 900_000))
        XCTAssertEqual(r.fastestDay, DayRecord(day: Day.add(T, -3), value: 6000), "nur Tage mit mindestens 20 gemessenen Antworten")
        XCTAssertEqual(r.comboBest, 17)
        XCTAssertEqual(r.activeDays, 3)
        XCTAssertEqual(r.totalMs, 1_560_000)

        s.hours[7] = 2
        s.hours[19] = 5
        s.hours[23] = 1
        s.hours[2] = 1
        XCTAssertEqual(s.dayParts.map(\.lessons), [2, 0, 0, 5, 2])

        let cal = s.activityCalendar(weeks: 3, today: T)
        XCTAssertEqual(cal.count, 3)
        XCTAssert(cal.allSatisfy { $0.count == 7 })
        XCTAssertEqual(cal[2][0].id, Day.monday(T))
        let all = cal.flatMap { $0 }
        XCTAssertEqual(all.first { $0.id == T }?.level, 1)
        XCTAssertEqual(all.first { $0.id == Day.add(T, -1) }?.level, 2)
        XCTAssertEqual(all.first { $0.id == Day.add(T, -3) }?.level, 4)
        XCTAssert(all.filter(\.future).allSatisfy { $0.id > T })
    }

    func testDurationAndSecondsText() {
        XCTAssertEqual(duration(0), "0\(NB)Sek.")
        XCTAssertEqual(duration(44_600), "45\(NB)Sek.")
        XCTAssertEqual(duration(59_600), "1\(NB)Min.")
        XCTAssertEqual(duration(24 * 60_000), "24\(NB)Min.")
        XCTAssertEqual(duration(3_599_000), "1\(NB)Std.")
        XCTAssertEqual(duration(65 * 60_000), "1\(NB)Std. 5\(NB)Min.")
        XCTAssertEqual(seconds(6449), "6,4\(NB)s")
        XCTAssertEqual(seconds(10000), "10,0\(NB)s")
    }
}
