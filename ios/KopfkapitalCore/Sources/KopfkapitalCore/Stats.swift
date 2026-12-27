import Foundation

// Statistik: Kennzahlen je Zeitraum, Verläufe für Diagramme, Fortschritt im Lernpfad, Prognose,
// Verbesserung, Stärken und Schwächen, Lernzeiten und Rekorde. Alles wird aus dem gespeicherten Stand
// abgeleitet; die Oberfläche zeigt nur noch an.

/// Zusammengezählte Werte eines Zeitraums
public struct PeriodStats: Equatable, Sendable {
    public var xp = 0
    public var lessons = 0
    public var answers = 0
    public var correct = 0
    /// Aktive Lernzeit in ms
    public var ms = 0
    /// Summe der gemessenen Antwortzeiten in ms
    public var rt = 0
    /// Antworten mit gemessener Zeit
    public var rn = 0
    /// Lektionen im Lernpfad
    public var path = 0
    /// Tage mit Lernaktivität
    public var activeDays = 0
    /// Länge des Zeitraums in Kalendertagen
    public var days = 0

    public init() {}

    /// Trefferquote 0…1 (nil: keine Antworten)
    public var accuracy: Double? { answers > 0 ? Double(correct) / Double(answers) : nil }
    /// Ø Antwortzeit in ms (nil: nichts gemessen)
    public var avgAnswerMs: Double? { rn > 0 ? Double(rt) / Double(rn) : nil }
    public var isEmpty: Bool { lessons == 0 && answers == 0 && xp == 0 }

    public mutating func add(_ d: DayStat) {
        xp += d.xp
        lessons += d.n
        answers += d.t
        correct += d.c
        ms += d.ms
        rt += d.rt
        rn += d.rn
        path += d.p
        if DayStat.active(d) { activeDays += 1 }
    }
}

extension DayStat {
    /// Wurde an diesem Tag gelernt?
    public static func active(_ d: DayStat) -> Bool { d.n > 0 || d.xp > 0 || d.t > 0 }
}

/// Gewählter Zeitraum in der Statistik
public enum StatsRange: String, CaseIterable, Identifiable, Sendable {
    case week, month, all

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .week: return tr("7 Tage")
        case .month: return tr("30 Tage")
        case .all: return tr("Gesamt")
        }
    }

    /// Länge in Tagen (nil: seit Beginn)
    public var length: Int? {
        switch self {
        case .week: return 7
        case .month: return 30
        case .all: return nil
        }
    }
}

/// Ein Balken bzw. Punkt im Diagramm: ein Tag, eine Woche oder ein Monat
public struct StatPoint: Identifiable, Equatable, Sendable {
    /// Erster Tag des Abschnitts ("JJJJ-MM-TT")
    public let id: String
    /// Kurz, für die Achse ("Mo", "14.12.", "Dez")
    public let label: String
    /// Ausführlich, für Auswahl und VoiceOver ("Mo, 14.12.", "14.12.–20.12.", "Dezember 2026")
    public let detail: String
    public let stats: PeriodStats
    /// Heute bzw. die laufende Woche oder der laufende Monat
    public let current: Bool
}

/// Kennzahlen eines Zeitraums und des gleich langen Zeitraums davor
public struct PeriodSummary: Equatable {
    public let now: PeriodStats
    /// nil bei „Gesamt“ oder wenn es den Zeitraum davor noch nicht gab
    public let before: PeriodStats?
    /// Erster Tag des Zeitraums
    public let from: String
}

/// Anfang und jetzt im Vergleich (über alle Themen)
public struct Improvement: Equatable {
    public let early: PeriodStats
    public let recent: PeriodStats
    public let earlyFrom: String
    public let earlyTo: String
    public let recentFrom: String
    public let recentTo: String
}

/// Verbesserung in einer Fertigkeit: die ersten gegen die letzten gemessenen Antworten
public struct SkillTrend: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let unit: Int
    public let early: SkillProgress.Window
    public let recent: SkillProgress.Window

    /// Prozentpunkte mehr richtig (negativ: weniger)
    public var accGain: Double { (recent.acc - early.acc) * 100 }
    /// Sekunden schneller (negativ: langsamer)
    public var secGain: Double { (early.ms - recent.ms) / 1000 }
    /// Gesamteindruck: 10 Prozentpunkte zählen so viel wie 1 Sekunde schneller
    public var score: Double { accGain + secGain * 10 }
}

/// Stand einer Fertigkeit für Stärken und Schwächen
public struct SkillStat: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let unit: Int
    public let lv: Int
    public let answers: Int
    /// Aktuelle Trefferquote 0…1 (die letzten Antworten, wenn es genug gibt)
    public let acc: Double
    /// Auf wie vielen Antworten `acc` beruht (weniger als `answers`: nur die letzten)
    public let basis: Int
    public let avgMs: Double?
}

/// Stand einer Einheit
public struct UnitStat: Identifiable, Equatable {
    public let id: Int
    public let title: String
    public let answers: Int
    public let acc: Double?
    public let avgMs: Double?
    /// Fortschritt im Lernpfad 0…1
    public let progress: Double
}

/// Fortschritt im Lernpfad
public struct PathStats: Equatable {
    /// Geschaffte Lektionen (Stufen aller Fertigkeiten + geknackte Tresore)
    public let lessonsDone: Int
    public let lessonsTotal: Int
    public let skillsTotal: Int
    /// Fertigkeiten auf höchster Stufe
    public let mastered: Int
    /// Begonnene Fertigkeiten
    public let started: Int
    public let unitsDone: Int
    public let unitsTotal: Int
    public let reviewsDone: Int
    /// Fertigkeiten je Stufe 0…3
    public let levels: [Int]

    public var remaining: Int { max(0, lessonsTotal - lessonsDone) }
    public var fraction: Double { lessonsTotal > 0 ? Double(lessonsDone) / Double(lessonsTotal) : 0 }
}

/// Wann ist der Lernpfad geschafft?
public struct Forecast: Equatable {
    /// Offene Lektionen
    public let remaining: Int
    /// Lernpfad-Lektionen pro Lerntag
    public let perDay: Double
    /// Lerntage pro Woche
    public let daysPerWeek: Double
    /// Nötige Lerntage
    public let learnDays: Int
    /// Kalendertage bis zum Ziel
    public let calendarDays: Int
    /// Voraussichtlich geschafft am ("JJJJ-MM-TT")
    public let finish: String
    /// true: aus dem bisherigen Tempo; false: geschätzt aus dem Tagesziel
    public let measured: Bool
}

/// Tag mit einem Rekordwert
public struct DayRecord: Equatable {
    public let day: String
    public let value: Int
}

public struct Records: Equatable {
    public let bestStreak: Int
    public let bestXP: DayRecord?
    public let mostAnswers: DayRecord?
    /// Längste Lernzeit an einem Tag (ms)
    public let longestTime: DayRecord?
    /// Schnellster Tag: kleinste Ø Antwortzeit (ms) an einem Tag mit mindestens 20 gemessenen Antworten
    public let fastestDay: DayRecord?
    public let comboBest: Int
    public let blitzBest: Int
    public let perfect: Int
    /// Bestes Ergebnis der Probeprüfung in Punkten
    public let examBest: Int
    /// Tage, an denen alle Tagesaufgaben geschafft waren
    public let questDays: Int
    public let totalMs: Int
    public let totalAnswers: Int
    public let activeDays: Int
}

/// Tageszeit, zu der gelernt wurde
public struct DayPart: Identifiable, Equatable {
    public let id: Int
    public let title: String
    public let hours: String
    public let lessons: Int
}

/// Ein Tag im Lernkalender
public struct CalendarDay: Identifiable, Equatable, Sendable {
    public let id: String
    public let xp: Int
    /// 0 = nicht gelernt, 1 = unter halbem Tagesziel, 2 = unter Tagesziel, 3 = Tagesziel, 4 = doppeltes Tagesziel
    public let level: Int
    /// Liegt nach heute (wird nicht gezeigt)
    public let future: Bool
}

extension AppState {
    // MARK: Zeiträume

    /// Erster Tag mit Daten (oder der Start der App, wenn früher)
    public var firstDay: String {
        let active = days.filter { DayStat.active($0.value) }.keys.min()
        guard let active else { return createdAt }
        return min(active, createdAt)
    }

    /// Werte der Tage `from`…`to` (beide mitgezählt)
    public func period(from: String, to: String) -> PeriodStats {
        var p = PeriodStats()
        for (d, v) in days where d >= from && d <= to { p.add(v) }
        p.days = Day.count(from: from, to: to)
        return p
    }

    /// Kennzahlen des Zeitraums und des Zeitraums davor
    public func summary(_ r: StatsRange, today: String = Day.str()) -> PeriodSummary {
        guard let n = r.length else {
            let from = min(firstDay, today)
            return PeriodSummary(now: period(from: from, to: today), before: nil, from: from)
        }
        let from = Day.add(today, -(n - 1))
        let bTo = Day.add(today, -n)
        let before = period(from: Day.add(today, -(2 * n - 1)), to: bTo)
        // Den Zeitraum davor gab es nur, wenn die App da schon genutzt wurde
        let existed = firstDay <= bTo
        return PeriodSummary(now: period(from: from, to: today), before: existed ? before : nil, from: from)
    }

    /// Punkte fürs Diagramm: 7 bzw. 30 Tage, bei „Gesamt“ Wochen (ab 27 Wochen Monate)
    public func series(_ r: StatsRange, today: String = Day.str()) -> [StatPoint] {
        if let n = r.length {
            return (0 ..< n).map { k in
                let d = Day.add(today, k - (n - 1))
                let label = n <= 7 ? Day.name(d) : Day.short(d)
                return StatPoint(id: d, label: label, detail: "\(Day.name(d)), \(Day.short(d))",
                                 stats: period(from: d, to: d), current: d == today)
            }
        }
        let start = min(firstDay, today)
        let thisWeek = Day.monday(today)
        var weeks = max(1, Day.count(from: Day.monday(start), to: thisWeek) / 7 + 1)
        if weeks <= 26 {
            weeks = max(weeks, 4)
            return (0 ..< weeks).map { k in
                let mon = Day.add(thisWeek, -7 * (weeks - 1 - k))
                let sun = Day.add(mon, 6)
                return StatPoint(id: mon, label: Day.short(mon), detail: "\(Day.short(mon))–\(Day.short(sun))",
                                 stats: period(from: mon, to: sun), current: mon == thisWeek)
            }
        }
        // Monate vom ersten bis zum laufenden (höchstens die letzten 5 Jahre, falls ein Datum unsinnig früh ist)
        var out: [StatPoint] = []
        let last = String(today.prefix(7)) + "-01"
        var m = max(String(start.prefix(7)) + "-01", Self.monthsBack(last, Self.maxMonths - 1))
        while m <= last {
            let next = Self.nextMonth(m)
            let end = Day.add(next, -1)
            let idx = (Int(m.dropFirst(5).prefix(2)) ?? 1) - 1
            out.append(StatPoint(id: m, label: Day.monthName(idx + 1), detail: Day.month(m),
                                 stats: period(from: m, to: end), current: m == last))
            m = next
        }
        return out
    }

    /// Höchstzahl der Monatspunkte bei „Gesamt“
    static let maxMonths = 60

    /// "2026-12-01", 13 → "2025-11-01"
    static func monthsBack(_ m: String, _ n: Int) -> String {
        let p = m.split(separator: "-").compactMap { Int($0) }
        guard p.count >= 2 else { return m }
        let total = p[0] * 12 + (p[1] - 1) - n
        return String(format: "%04d-%02d-01", total / 12, total % 12 + 1)
    }

    /// "2026-12-01" → "2027-01-01"
    static func nextMonth(_ m: String) -> String {
        let p = m.split(separator: "-").compactMap { Int($0) }
        guard p.count >= 2 else { return "9999-12-31" }
        let y = p[1] == 12 ? p[0] + 1 : p[0]
        let mo = p[1] == 12 ? 1 : p[1] + 1
        return String(format: "%04d-%02d-01", y, mo)
    }

    // MARK: Verbesserung

    /// Die ersten und die letzten Lerntage mit je mindestens `minAnswers` Antworten (ohne Überschneidung)
    public func improvement(minAnswers: Int = 40) -> Improvement? {
        let list = days.filter { $0.value.t > 0 }.sorted { $0.key < $1.key }
        guard list.count >= 2 else { return nil }
        var early = PeriodStats()
        var a = 0
        while a < list.count {
            early.add(list[a].value)
            if early.answers >= minAnswers { break }
            a += 1
        }
        var recent = PeriodStats()
        var b = list.count - 1
        while b >= 0 {
            recent.add(list[b].value)
            if recent.answers >= minAnswers { break }
            b -= 1
        }
        guard early.answers >= minAnswers, recent.answers >= minAnswers, a < b else { return nil }
        early.days = Day.count(from: list[0].key, to: list[a].key)
        recent.days = Day.count(from: list[b].key, to: list[list.count - 1].key)
        return Improvement(early: early, recent: recent, earlyFrom: list[0].key, earlyTo: list[a].key,
                           recentFrom: list[b].key, recentTo: list[list.count - 1].key)
    }

    /// Fertigkeiten mit genug Messungen für „Anfang gegen jetzt“, die größte Verbesserung zuerst
    public var skillTrends: [SkillTrend] {
        Curriculum.allSkills.compactMap { sk -> SkillTrend? in
            guard let k = skills[sk.id], k.timed >= 2 * SkillProgress.historyCount,
                  let e = SkillProgress.window(k.early), let r = SkillProgress.window(k.recent) else { return nil }
            return SkillTrend(id: sk.id, title: sk.title, unit: sk.unit, early: e, recent: r)
        }
        .sorted { $0.score > $1.score }
    }

    // MARK: Stärken und Schwächen

    /// Fertigkeiten mit mindestens `minAnswers` Antworten, in Reihenfolge des Lernpfads
    public func skillStats(minAnswers: Int = 8) -> [SkillStat] {
        Curriculum.allSkills.compactMap { sk -> SkillStat? in
            guard let k = skills[sk.id], k.t >= minAnswers, let acc = k.currentAcc else { return nil }
            let basis = k.recent.count >= 5 ? min(k.recent.count, k.t) : k.t
            return SkillStat(id: sk.id, title: sk.title, unit: sk.unit, lv: k.lv, answers: k.t, acc: acc, basis: basis, avgMs: k.avgMs)
        }
    }

    /// Schwächen: unter 85 % richtig, die schwächste zuerst
    public func weaknesses(_ n: Int = 3) -> [SkillStat] {
        Array(skillStats().filter { $0.acc < 0.85 }
            .sorted { $0.acc != $1.acc ? $0.acc < $1.acc : $0.answers > $1.answers }
            .prefix(n))
    }

    /// Stärken: mindestens 85 % richtig, die stärkste zuerst (bei Gleichstand die mit mehr Antworten)
    public func strengths(_ n: Int = 3) -> [SkillStat] {
        Array(skillStats().filter { $0.acc >= 0.85 }
            .sorted { $0.acc != $1.acc ? $0.acc > $1.acc : $0.answers > $1.answers }
            .prefix(n))
    }

    /// Trefferquote und Tempo je Einheit
    public var unitStats: [UnitStat] {
        Curriculum.units.indices.map { u in
            var c = 0, t = 0, ms = 0, k = 0
            for sk in Curriculum.units[u].skills {
                guard let p = skills[sk.id] else { continue }
                c += p.c
                t += p.t
                ms += p.timeMs
                k += p.timed
            }
            return UnitStat(id: u, title: Curriculum.units[u].title, answers: t, acc: t > 0 ? Double(c) / Double(t) : nil,
                            avgMs: k > 0 ? Double(ms) / Double(k) : nil, progress: unitProgress(u))
        }
    }

    // MARK: Fortschritt und Prognose

    public var pathStats: PathStats {
        var levels = Array(repeating: 0, count: Curriculum.levels + 1)
        var steps = 0
        for sk in Curriculum.allSkills {
            let lv = min(max(0, skillLv(sk.id)), Curriculum.levels)
            levels[lv] += 1
            steps += lv
        }
        let reviewIds = Curriculum.nodes.compactMap { n -> String? in
            if case let .review(_, id) = n { return id }
            return nil
        }
        let reviewsDone = reviewIds.filter { !(reviews[$0] ?? "").isEmpty }.count
        return PathStats(lessonsDone: steps + reviewsDone,
                         lessonsTotal: Curriculum.allSkills.count * Curriculum.levels + reviewIds.count,
                         skillsTotal: Curriculum.allSkills.count,
                         mastered: levels[Curriculum.levels],
                         started: Curriculum.allSkills.count - levels[0],
                         unitsDone: Curriculum.units.indices.filter { unitDone($0) }.count,
                         unitsTotal: Curriculum.units.count,
                         reviewsDone: reviewsDone,
                         levels: levels)
    }

    /// Hochrechnung bis zum Ende des Lernpfads (nil, wenn alles geschafft ist)
    public func forecast(today: String = Day.str()) -> Forecast? {
        let remaining = pathStats.remaining
        guard remaining > 0 else { return nil }
        // Tempo: Lernpfad-Lektionen an den letzten 14 Tagen, an denen der Pfad weiterging
        let pathDays = days.filter { $0.value.p > 0 && $0.key <= today }.sorted { $0.key > $1.key }.prefix(14)
        let measured = pathDays.count >= 3
        let perDay: Double
        let daysPerWeek: Double
        if measured {
            perDay = Double(pathDays.reduce(0) { $0 + $1.value.p }) / Double(pathDays.count)
            // Wie oft gelernt wird: Lerntage der letzten 4 Wochen (seit dem Start, falls kürzer)
            let window = max(1, min(28, Day.count(from: firstDay, to: today)))
            let active = period(from: Day.add(today, -(window - 1)), to: today).activeDays
            daysPerWeek = min(7, max(1, Double(active) / Double(window) * 7))
        } else {
            // Noch zu wenig gelernt: eine Lektion bringt etwa 10 XP, das Tagesziel jeden Tag
            perDay = Double(max(1, settings.goal / 10))
            daysPerWeek = 7
        }
        let learnDays = Int((Double(remaining) / perDay).rounded(.up))
        let calendarDays = Int((Double(learnDays) * 7 / daysPerWeek).rounded(.up))
        return Forecast(remaining: remaining, perDay: perDay, daysPerWeek: daysPerWeek, learnDays: learnDays,
                        calendarDays: calendarDays, finish: Day.add(today, calendarDays), measured: measured)
    }

    // MARK: Rekorde, Tageszeiten, Kalender

    public var records: Records {
        var bestXP: DayRecord?
        var most: DayRecord?
        var longest: DayRecord?
        var fastest: DayRecord?
        var totalMs = 0, totalAnswers = 0, active = 0
        // Feste Reihenfolge: bei Gleichstand zählt der frühere Tag
        for (d, v) in days.sorted(by: { $0.key < $1.key }) {
            totalMs += v.ms
            totalAnswers += v.t
            if DayStat.active(v) { active += 1 }
            if v.xp > 0, v.xp > (bestXP?.value ?? 0) { bestXP = DayRecord(day: d, value: v.xp) }
            if v.t > 0, v.t > (most?.value ?? 0) { most = DayRecord(day: d, value: v.t) }
            if v.ms > 0, v.ms > (longest?.value ?? 0) { longest = DayRecord(day: d, value: v.ms) }
            if v.rn >= 20 {
                let avg = Int((Double(v.rt) / Double(v.rn)).rounded())
                if avg < (fastest?.value ?? Int.max) { fastest = DayRecord(day: d, value: avg) }
            }
        }
        return Records(bestStreak: bestStreak, bestXP: bestXP, mostAnswers: most, longestTime: longest, fastestDay: fastest,
                       comboBest: comboBest, blitzBest: blitzBest, perfect: perfect, examBest: examBest, questDays: questDays, totalMs: totalMs,
                       totalAnswers: totalAnswers, activeDays: active)
    }

    /// Lektionen nach Tageszeit
    public var dayParts: [DayPart] {
        let parts: [(String, String, [Int])] = [
            (tr("Morgens"), tr("5–11 Uhr"), Array(5 ..< 11)),
            (tr("Mittags"), tr("11–14 Uhr"), Array(11 ..< 14)),
            (tr("Nachmittags"), tr("14–18 Uhr"), Array(14 ..< 18)),
            (tr("Abends"), tr("18–23 Uhr"), Array(18 ..< 23)),
            (tr("Nachts"), tr("23–5 Uhr"), [23, 0, 1, 2, 3, 4]),
        ]
        return parts.enumerated().map { i, p in
            DayPart(id: i, title: p.0, hours: p.1, lessons: p.2.reduce(0) { $0 + (hours.indices.contains($1) ? hours[$1] : 0) })
        }
    }

    /// Lernkalender: `weeks` Spalten zu je 7 Tagen (Montag oben), die letzte Spalte ist die laufende Woche
    public func activityCalendar(weeks: Int, today: String = Day.str()) -> [[CalendarDay]] {
        let g = max(1, settings.goal)
        let thisWeek = Day.monday(today)
        let weeks = max(1, weeks)
        return (0 ..< weeks).map { w in
            let mon = Day.add(thisWeek, -7 * (weeks - 1 - w))
            return (0 ..< 7).map { k in
                let d = Day.add(mon, k)
                let xp = days[d]?.xp ?? 0
                let level: Int
                if xp <= 0 { level = 0 }
                else if 2 * xp < g { level = 1 }
                else if xp < g { level = 2 }
                else if xp < 2 * g { level = 3 }
                else { level = 4 }
                return CalendarDay(id: d, xp: xp, level: level, future: d > today)
            }
        }
    }
}

// MARK: Zeiten anzeigen

/// Dauer: "45 Sek.", "24 Min.", "1 Std. 5 Min." (in der gewählten Sprache)
public func duration(_ ms: Int) -> String {
    let s = Int((Double(max(0, ms)) / 1000).rounded())
    if s < 60 { return tr("\(s)\(NB)Sek.") }
    let m = Int((Double(s) / 60).rounded())
    if m < 60 { return tr("\(m)\(NB)Min.") }
    let h = m / 60
    let r = m % 60
    return r == 0 ? tr("\(fmt(Double(h)))\(NB)Std.") : tr("\(fmt(Double(h)))\(NB)Std. \(r)\(NB)Min.")
}

/// Sekunden mit einer Nachkommastelle: 6400 → "6,4 s"
public func seconds(_ ms: Double) -> String { tr(fmt(jsRound(max(0, ms) / 100) / 10, 1) + NB + "s") }
