import Foundation

// Fortschritt: Modell, Zusammenführen, abgeleitete Werte (Port von state.js).
// Das JSON-Format entspricht der Web-Version, damit Sicherungscodes („KK1:…“) in beide Richtungen passen.

/// Liest eine Zahl, egal ob sie als Ganzzahl oder Kommazahl gespeichert ist.
private func num<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ k: K) -> Double? {
    if let d = try? c.decodeIfPresent(Double.self, forKey: k) { return d }
    if let b = try? c.decodeIfPresent(Bool.self, forKey: k) { return b ? 1 : 0 }
    if let s = try? c.decodeIfPresent(String.self, forKey: k) { return Double(s) }
    return nil
}

/// Ganzzahl lesen. Werte jenseits von ±10¹⁵ (weit über allem Echten, auch Zeitstempeln in ms) gelten
/// als fehlend: `Int(…)` stürzt sonst bei Riesenzahlen aus einem fremden Sicherungscode ab.
private func int<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ k: K, _ def: Int = 0) -> Int {
    guard let d = num(c, k), d.isFinite, abs(d) <= 1e15 else { return def }
    return Int(d.rounded())
}

/// Wert, der auch unlesbar sein darf
private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from d: Decoder) throws { value = try? T(from: d) }
}

/// Wörterbuch Eintrag für Eintrag lesen: Ein einzelner beschädigter Eintrag geht verloren, nicht gleich alle.
private func entries<T: Decodable, K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ k: K, _: T.Type) -> [String: T] {
    let raw = (try? c.decodeIfPresent([String: Lossy<T>].self, forKey: k)) ?? nil
    return (raw ?? [:]).compactMapValues(\.value)
}

public struct SkillProgress: Codable, Equatable {
    public var lv = 0
    public var c = 0
    public var t = 0
    public var last = ""
    public var seen = false
    // Nur iOS: Antwortzeiten und kurzer Verlauf für die Statistik (fehlen in älteren Ständen)
    /// Summe der gemessenen Antwortzeiten in ms
    public var timeMs = 0
    /// Anzahl der Antworten mit gemessener Zeit
    public var timed = 0
    /// Die ersten `historyCount` gemessenen Antworten (bleiben danach fest), siehe `encode(ok:ms:)`
    public var early: [Int] = []
    /// Die letzten `historyCount` gemessenen Antworten
    public var recent: [Int] = []

    /// Länge der Verläufe „Anfang“ und „zuletzt“
    public static let historyCount = 10

    public init(lv: Int = 0, c: Int = 0, t: Int = 0, last: String = "", seen: Bool = false) {
        self.lv = lv
        self.c = c
        self.t = t
        self.last = last
        self.seen = seen
    }

    enum CodingKeys: String, CodingKey {
        case lv, c, t, last, seen
        case timeMs = "ms", timed = "k", early = "e", recent = "r"
    }

    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        lv = max(0, int(k, .lv)) // negative Stufe → Lektion mit Stufe ≤ 0 → Absturz im Generator
        t = max(0, int(k, .t))
        c = min(t, max(0, int(k, .c))) // nie mehr als 100 % richtig
        last = (try? k.decodeIfPresent(String.self, forKey: .last)) ?? ""
        seen = ((try? k.decodeIfPresent(Bool.self, forKey: .seen)) ?? nil) ?? false
        timeMs = max(0, int(k, .timeMs))
        timed = max(0, int(k, .timed))
        early = history(k, .early)
        recent = history(k, .recent)
    }

    /// Zeitfelder nur schreiben, wenn es welche gibt: Sicherungscodes bleiben kurz und wie bisher.
    public func encode(to e: Encoder) throws {
        var k = e.container(keyedBy: CodingKeys.self)
        try k.encode(lv, forKey: .lv)
        try k.encode(c, forKey: .c)
        try k.encode(t, forKey: .t)
        try k.encode(last, forKey: .last)
        try k.encode(seen, forKey: .seen)
        if timed > 0 {
            try k.encode(timeMs, forKey: .timeMs)
            try k.encode(timed, forKey: .timed)
            try k.encode(early, forKey: .early)
            try k.encode(recent, forKey: .recent)
        }
    }

    /// Antwort kompakt speichern: Zehntelsekunden (höchstens 60 s) × 2, plus 1 wenn richtig.
    public static func encode(ok: Bool, ms: Int) -> Int { min(600, max(0, (ms + 50) / 100)) * 2 + (ok ? 1 : 0) }

    /// Gemessene Antwort eintragen
    public mutating func addTimed(ok: Bool, ms: Int) {
        let v = Self.encode(ok: ok, ms: ms)
        timeMs += max(0, ms)
        timed += 1
        if early.count < Self.historyCount { early.append(v) }
        recent.append(v)
        if recent.count > Self.historyCount { recent.removeFirst(recent.count - Self.historyCount) }
    }

    /// Trefferquote und Tempo eines Verlaufs
    public struct Window: Equatable {
        public let n: Int
        /// 0…1
        public let acc: Double
        /// Ø Antwortzeit in ms
        public let ms: Double
    }

    public static func window(_ a: [Int]) -> Window? {
        guard !a.isEmpty else { return nil }
        let right = a.filter { $0 % 2 == 1 }.count
        let ms = a.reduce(0) { $0 + ($1 / 2) * 100 }
        return Window(n: a.count, acc: Double(right) / Double(a.count), ms: Double(ms) / Double(a.count))
    }

    /// Ø Antwortzeit in ms (nil: noch nichts gemessen)
    public var avgMs: Double? { timed > 0 ? Double(timeMs) / Double(timed) : nil }

    /// Aktuelle Trefferquote: die letzten Antworten, wenn es genug gibt, sonst alle
    public var currentAcc: Double? {
        if recent.count >= 5, let w = Self.window(recent) { return w.acc }
        return t > 0 ? Double(c) / Double(t) : nil
    }
}

/// Verlauf lesen: nur gültige Werte, höchstens `historyCount`
private func history<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ k: K) -> [Int] {
    guard let raw = (try? c.decodeIfPresent([Double].self, forKey: k)) ?? nil else { return [] }
    let ok = raw.filter { $0.isFinite && $0 >= 0 && $0 <= 1201 }.map { Int($0.rounded()) }
    return Array(ok.suffix(SkillProgress.historyCount))
}

public struct DayStat: Codable, Equatable {
    public var xp = 0
    /// Lektionen
    public var n = 0
    /// Richtige Antworten
    public var c = 0
    /// Antworten
    public var t = 0
    /// Aktive Lernzeit in ms
    public var ms = 0
    // Nur iOS (fehlen in älteren Ständen):
    /// Summe der gemessenen Antwortzeiten in ms
    public var rt = 0
    /// Antworten mit gemessener Zeit
    public var rn = 0
    /// Lektionen im Lernpfad (Fertigkeit oder Tresor)
    public var p = 0

    public init(xp: Int = 0, n: Int = 0, c: Int = 0, t: Int = 0, ms: Int = 0, rt: Int = 0, rn: Int = 0, p: Int = 0) {
        self.xp = xp
        self.n = n
        self.c = c
        self.t = t
        self.ms = ms
        self.rt = rt
        self.rn = rn
        self.p = p
    }

    enum CodingKeys: String, CodingKey { case xp, n, c, t, ms, rt, rn, p }

    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        xp = max(0, int(k, .xp))
        n = max(0, int(k, .n))
        t = max(0, int(k, .t))
        c = min(t, max(0, int(k, .c)))
        ms = max(0, int(k, .ms))
        rt = max(0, int(k, .rt))
        rn = max(0, int(k, .rn))
        p = max(0, int(k, .p))
    }

    public func encode(to e: Encoder) throws {
        var k = e.container(keyedBy: CodingKeys.self)
        try k.encode(xp, forKey: .xp)
        try k.encode(n, forKey: .n)
        try k.encode(c, forKey: .c)
        try k.encode(t, forKey: .t)
        try k.encode(ms, forKey: .ms)
        if rn > 0 {
            try k.encode(rt, forKey: .rt)
            try k.encode(rn, forKey: .rn)
        }
        if p > 0 { try k.encode(p, forKey: .p) }
    }
}

public struct Settings: Codable, Equatable {
    /// Zulässige Tagesziele in XP
    static let goalRange = 1 ... 1000

    public var goal = 20
    public var sound = true
    // Nur iOS (die Web-Version lässt unbekannte Einstellungen einfach stehen):
    public var haptics = true
    public var reminder = false
    public var reminderHour = 19
    public var reminderMinute = 0

    public init() {}

    enum CodingKeys: String, CodingKey { case goal, sound, haptics, reminder, reminderHour, reminderMinute }

    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        let g = int(k, .goal, 20)
        goal = Self.goalRange.contains(g) ? g : 20 // Ziel 0 wäre immer schon erreicht
        sound = ((try? k.decodeIfPresent(Bool.self, forKey: .sound)) ?? nil) ?? true
        haptics = ((try? k.decodeIfPresent(Bool.self, forKey: .haptics)) ?? nil) ?? true
        reminder = ((try? k.decodeIfPresent(Bool.self, forKey: .reminder)) ?? nil) ?? false
        reminderHour = min(23, max(0, int(k, .reminderHour, 19)))
        reminderMinute = min(59, max(0, int(k, .reminderMinute, 0)))
    }
}

/// Art einer falsch gelösten Aufgabe: Thema und Stufe. Im Lernstand als „Thema:Stufe“ gespeichert.
public struct MistakeKind: Hashable {
    public let skill: String
    public let lv: Int

    public init(skill: String, lv: Int) {
        self.skill = skill
        self.lv = lv
    }

    /// nil bei unbekanntem Thema, unmöglicher Stufe oder anderer Schreibweise („add:01“ wäre sonst eine zweite „add:1“)
    public init?(key: String) {
        let p = key.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2, let lv = Int(p[1]), 1 ... Curriculum.levels ~= lv, Curriculum.skills[String(p[0])] != nil else { return nil }
        self.init(skill: String(p[0]), lv: lv)
        if self.key != key { return nil }
    }

    public var key: String { "\(skill):\(lv)" }
}

public struct AppState: Codable, Equatable {
    /// So viele offene Fehler zählen je Art höchstens
    public static let mistakeCap = 3

    public var v = 1
    public var createdAt: String
    public var updatedAt = 0
    public var onboarded = false
    public var settings = Settings()
    public var skills: [String: SkillProgress] = [:]
    public var reviews: [String: String] = [:]
    public var days: [String: DayStat] = [:]
    public var perfect = 0
    public var blitzBest = 0
    /// Beste Probeprüfung in Punkten (0–100)
    public var examBest = 0
    public var ach: [String: String] = [:]
    /// Zeitpunkt des letzten Zurücksetzens (ältere Stände anderer Geräte zählen dann nicht mehr)
    public var resetAt = 0
    // Nur iOS:
    /// Abgeschlossene Lektionen je Uhrzeit (0–23 Uhr)
    public var hours: [Int] = Array(repeating: 0, count: 24)
    /// Längste Folge richtiger Antworten in einer Lektion
    public var comboBest = 0
    /// Offene Fehler fürs Fehler-Training: „Thema:Stufe“ → wie viele Aufgaben dieser Art noch richtig zu lösen sind
    public var mistakes: [String: Int] = [:]

    public init(today: String = Day.str()) { createdAt = today }

    enum CodingKeys: String, CodingKey {
        case v, createdAt, updatedAt, onboarded, settings, skills, reviews, days, perfect, blitzBest, ach, resetAt, hours, comboBest, mistakes, examBest
    }

    /// Fehlende Felder werden ergänzt (ältere oder fremde Stände bleiben ladbar).
    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        v = int(k, .v, 1)
        updatedAt = int(k, .updatedAt)
        onboarded = ((try? k.decodeIfPresent(Bool.self, forKey: .onboarded)) ?? nil) ?? false
        settings = ((try? k.decodeIfPresent(Settings.self, forKey: .settings)) ?? nil) ?? Settings()
        skills = entries(k, .skills, SkillProgress.self)
        reviews = entries(k, .reviews, String.self)
        days = entries(k, .days, DayStat.self).filter { Day.number($0.key) != nil }
        // Startdatum fehlt oder ist unlesbar: der erste Lerntag, sonst heute
        let created = ((try? k.decodeIfPresent(String.self, forKey: .createdAt)) ?? nil) ?? ""
        createdAt = Day.number(created) != nil ? created : days.filter { DayStat.active($0.value) }.keys.min() ?? Day.str()
        perfect = max(0, int(k, .perfect))
        blitzBest = max(0, int(k, .blitzBest))
        examBest = min(100, max(0, int(k, .examBest)))
        ach = entries(k, .ach, String.self)
        resetAt = int(k, .resetAt)
        let h = (((try? k.decodeIfPresent([Double].self, forKey: .hours)) ?? nil) ?? []).prefix(24)
            .map { $0.isFinite && $0 >= 0 && $0 <= 1e9 ? Int($0.rounded()) : 0 }
        hours = h + Array(repeating: 0, count: 24 - h.count)
        comboBest = max(0, int(k, .comboBest))
        // Nur bekannte Arten mit gültiger Anzahl – alles andere könnte die nächste Runde nicht stellen
        mistakes = [:]
        for (key, n) in entries(k, .mistakes, Double.self) where n >= 1 && n <= Double(Self.mistakeCap) && MistakeKind(key: key) != nil {
            mistakes[key] = Int(n)
        }
    }

    /// Prüfungsergebnis und offene Fehler nur schreiben, wenn es welche gibt: Sicherungscodes bleiben sonst kurz und wie bisher.
    public func encode(to e: Encoder) throws {
        var k = e.container(keyedBy: CodingKeys.self)
        try k.encode(v, forKey: .v)
        try k.encode(createdAt, forKey: .createdAt)
        try k.encode(updatedAt, forKey: .updatedAt)
        try k.encode(onboarded, forKey: .onboarded)
        try k.encode(settings, forKey: .settings)
        try k.encode(skills, forKey: .skills)
        try k.encode(reviews, forKey: .reviews)
        try k.encode(days, forKey: .days)
        try k.encode(perfect, forKey: .perfect)
        try k.encode(blitzBest, forKey: .blitzBest)
        try k.encode(ach, forKey: .ach)
        try k.encode(resetAt, forKey: .resetAt)
        try k.encode(hours, forKey: .hours)
        try k.encode(comboBest, forKey: .comboBest)
        if examBest > 0 { try k.encode(examBest, forKey: .examBest) }
        if !mistakes.isEmpty { try k.encode(mistakes, forKey: .mistakes) }
    }

    // MARK: Speichern als JSON

    public func json(pretty: Bool = false) -> Data {
        let e = JSONEncoder()
        e.outputFormatting = pretty ? [.sortedKeys, .prettyPrinted] : [.sortedKeys]
        return (try? e.encode(self)) ?? Data("{}".utf8)
    }

    public static func from(json: Data) -> AppState? {
        guard let s = try? JSONDecoder().decode(AppState.self, from: json), s.v == 1 else { return nil }
        return s
    }

    // MARK: Zusammenführen

    /// So viele Aufgaben sind zum Thema eines offenen Fehlers beantwortet
    private func answered(_ key: String) -> Int { MistakeKind(key: key).flatMap { skills[$0.skill]?.t } ?? 0 }

    /// Zwei Stände zusammenführen (z. B. nach dem Einspielen eines Sicherungscodes): Fortschritt geht nie verloren.
    public static func merge(_ a: AppState, _ b: AppState) -> AppState {
        // Wurde auf einem Gerät zurückgesetzt, zählt der ältere Stand des anderen nicht mehr.
        if a.resetAt > b.updatedAt { return a }
        if b.resetAt > a.updatedAt { return b }
        let aNewer = a.updatedAt >= b.updatedAt
        var out = aNewer ? a : b
        // Offene Fehler: Der neuere Stand weiß, was inzwischen erledigt ist. Wurde dort zu dem Thema nichts mehr beantwortet, bleiben
        // die des älteren – auch weil eine ältere App neue Themen nicht kennt und deren Fehler verwirft.
        let old = aNewer ? b : a
        for (k, n) in old.mistakes where old.answered(k) >= out.answered(k) { out.mistakes[k] = max(out.mistakes[k] ?? 0, n) }
        out.onboarded = a.onboarded || b.onboarded
        out.createdAt = a.createdAt < b.createdAt ? a.createdAt : b.createdAt
        out.updatedAt = max(a.updatedAt, b.updatedAt)
        out.resetAt = max(a.resetAt, b.resetAt)
        out.perfect = max(a.perfect, b.perfect)
        out.blitzBest = max(a.blitzBest, b.blitzBest)
        out.examBest = max(a.examBest, b.examBest)
        out.comboBest = max(a.comboBest, b.comboBest)
        out.hours = (0 ..< 24).map { h in max(a.hours.indices.contains(h) ? a.hours[h] : 0, b.hours.indices.contains(h) ? b.hours[h] : 0) }
        for id in Set(a.skills.keys).union(b.skills.keys) {
            let x = a.skills[id] ?? SkillProgress()
            let y = b.skills[id] ?? SkillProgress()
            var m = SkillProgress(lv: max(x.lv, y.lv), c: max(x.c, y.c), t: max(x.t, y.t), last: x.last > y.last ? x.last : y.last, seen: x.seen || y.seen)
            // Zeiten und Verlauf stammen zusammen aus dem Stand mit mehr Messungen
            let z = x.timed >= y.timed ? x : y
            m.timeMs = z.timeMs
            m.timed = z.timed
            m.early = z.early
            m.recent = z.recent
            out.skills[id] = m
        }
        for id in Set(a.reviews.keys).union(b.reviews.keys) {
            out.reviews[id] = a.reviews[id].flatMap { $0.isEmpty ? nil : $0 } ?? b.reviews[id]
        }
        for d in Set(a.days.keys).union(b.days.keys) {
            let x = a.days[d] ?? DayStat()
            let y = b.days[d] ?? DayStat()
            let z = x.rn >= y.rn ? x : y
            out.days[d] = DayStat(xp: max(x.xp, y.xp), n: max(x.n, y.n), c: max(x.c, y.c), t: max(x.t, y.t), ms: max(x.ms, y.ms),
                                  rt: z.rt, rn: z.rn, p: max(x.p, y.p))
        }
        for id in Set(a.ach.keys).union(b.ach.keys) {
            out.ach[id] = a.ach[id].flatMap { $0.isEmpty ? nil : $0 } ?? b.ach[id]
        }
        return out
    }

    /// Abgleich mit gemeinsamem Ausgangsstand (wie `mergeSync` in state.js): Was hier seit dem letzten Abgleich dazukam,
    /// wird zum fremden Stand dazugezählt. So gehen auch zwei Lektionen vom selben Tag nicht verloren, die auf zwei
    /// Geräten ohne Netz entstanden. `base`: Stand nach dem letzten Abgleich dieses Geräts (nil: noch keiner)
    public static func mergeSync(local: AppState, remote: AppState, base: AppState?) -> AppState {
        var out = merge(local, remote)
        // Nach dem Zurücksetzen auf einem der Geräte fehlt der gemeinsame Ausgangsstand
        guard let base, base.resetAt == local.resetAt, base.resetAt == remote.resetAt else { return out }
        func gain(_ now: Int, _ was: Int) -> Int { max(0, now - was) }
        func sum(_ o: Int, _ r: Int, _ l: Int, _ b: Int) -> Int { max(o, r + gain(l, b)) }
        out.perfect = sum(out.perfect, remote.perfect, local.perfect, base.perfect)
        out.hours = (0 ..< 24).map { sum(out.hours[$0], remote.hours[$0], local.hours[$0], base.hours[$0]) }
        for (d, v) in out.days {
            let l = local.days[d] ?? DayStat(), r = remote.days[d] ?? DayStat(), b = base.days[d] ?? DayStat()
            var o = v
            o.xp = sum(o.xp, r.xp, l.xp, b.xp)
            o.n = sum(o.n, r.n, l.n, b.n)
            o.c = sum(o.c, r.c, l.c, b.c)
            o.t = sum(o.t, r.t, l.t, b.t)
            o.ms = sum(o.ms, r.ms, l.ms, b.ms)
            o.p = sum(o.p, r.p, l.p, b.p)
            if l.rn > b.rn, r.rn > b.rn {
                o.rn = r.rn + l.rn - b.rn
                o.rt = r.rt + gain(l.rt, b.rt)
            }
            out.days[d] = o
        }
        for (id, v) in out.skills {
            let l = local.skills[id] ?? SkillProgress(), r = remote.skills[id] ?? SkillProgress(), b = base.skills[id] ?? SkillProgress()
            var o = v
            o.c = sum(o.c, r.c, l.c, b.c)
            o.t = sum(o.t, r.t, l.t, b.t)
            let fresh = l.timed - b.timed
            if fresh > 0, r.timed > b.timed {
                let mine = l.recent.suffix(min(fresh, SkillProgress.historyCount))
                o.timed = r.timed + fresh
                o.timeMs = r.timeMs + gain(l.timeMs, b.timeMs)
                o.early = Array((r.early + mine).prefix(SkillProgress.historyCount))
                o.recent = Array((r.recent + mine).suffix(SkillProgress.historyCount))
            }
            out.skills[id] = o
        }
        out.mistakes = [:]
        // Eine ältere App kennt neue Fertigkeiten nicht und verwirft deren Fehler. Wurde dort nichts dazu beantwortet, ist auch nichts erledigt.
        for k in Set(local.mistakes.keys).union(remote.mistakes.keys) {
            let b = base.mistakes[k] ?? 0
            let r = remote.answered(k) > base.answered(k) ? remote.mistakes[k] ?? 0 : max(remote.mistakes[k] ?? 0, b)
            let n = min(mistakeCap, r + (local.mistakes[k] ?? 0) - b)
            if n > 0 { out.mistakes[k] = n }
        }
        // Einstellungen: was hier geändert wurde, gilt; sonst der fremde Wert
        func pick<T: Equatable>(_ k: WritableKeyPath<Settings, T>) {
            out.settings[keyPath: k] = local.settings[keyPath: k] != base.settings[keyPath: k] ? local.settings[keyPath: k] : remote.settings[keyPath: k]
        }
        pick(\.goal)
        pick(\.sound)
        pick(\.haptics)
        pick(\.reminder)
        pick(\.reminderHour)
        pick(\.reminderMinute)
        return out
    }

    // MARK: Abgeleitete Werte

    /// Anzahl der offenen Fehler
    public var openMistakes: Int { mistakes.values.reduce(0, +) }

    /// Jeder offene Fehler einzeln, häufige Arten zuerst (bei Gleichstand gemischt, damit nicht jede Runde gleich beginnt)
    var mistakeKinds: [MistakeKind] {
        shuffle(mistakes.sorted { $0.key < $1.key })
            .sorted { $0.value > $1.value }
            .flatMap { e in MistakeKind(key: e.key).map { Array(repeating: $0, count: max(0, e.value)) } ?? [] }
    }

    public var totalXP: Int { days.values.reduce(0) { $0 + $1.xp } }
    public var lessonsDone: Int { days.values.reduce(0) { $0 + $1.n } }
    /// Wurde schon etwas gelernt oder freigeschaltet? (Nur dann lohnt sich eine Sicherheitskopie.)
    public var hasProgress: Bool { days.values.contains { $0.n > 0 || $0.xp > 0 } || skills.values.contains { $0.lv > 0 } }
    public func todayXP(_ today: String = Day.str()) -> Int { days[today]?.xp ?? 0 }

    public var accuracy: Double {
        var c = 0, t = 0
        for d in days.values {
            c += d.c
            t += d.t
        }
        return t > 0 ? Double(c) / Double(t) : 0
    }

    /// Aktuelle Serie. Heute noch offen zählt nicht als Bruch.
    public func streak(_ today: String = Day.str()) -> Int { streakInfo(today).run }

    public var bestStreak: Int { StreakWalk(streakDays).best }

    /// Lerntage als aufsteigende Tagesnummern
    private var streakDays: [Int] { days.compactMap { $0.value.xp > 0 ? Day.number($0.key) : nil }.sorted() }

    /// Serie mit Serienschutz: Ein verpasster Tag verbraucht einen Schutz, statt die Serie zu beenden. Alles ergibt sich aus
    /// den Lerntagen selbst – es gibt nichts zu speichern, und beim Abgleich kommen beide Apps auf dasselbe.
    public func streakInfo(_ today: String = Day.str()) -> StreakInfo {
        let list = streakDays
        guard let num = Day.number(today) else { return StreakInfo(run: 0, have: 0, next: StreakInfo.daysPerShield, saved: [], earned: false) }
        // Tage nach heute (Uhr verstellt) zählen nur für den Rekord
        let w = StreakWalk(list.filter { $0 <= num }, end: num)
        return StreakInfo(run: w.run, have: w.have, next: w.have >= StreakInfo.maxShields ? 0 : StreakInfo.daysPerShield - w.step,
                          saved: w.saved.map(Day.string), earned: w.earned)
    }

    public func skillLv(_ id: String) -> Int { skills[id]?.lv ?? 0 }

    public func nodeDone(_ node: PathNode) -> Bool {
        switch node {
        case let .skill(_, skill): return skillLv(skill) >= Curriculum.levels
        case let .review(_, id): return !(reviews[id] ?? "").isEmpty
        }
    }

    /// Index des ersten offenen Knotens (= aktuelle Lektion). nodes.count, wenn alles geschafft ist.
    public var currentNode: Int { Curriculum.nodes.firstIndex { !nodeDone($0) } ?? Curriculum.nodes.count }

    public func unitDone(_ ui: Int) -> Bool { Curriculum.nodes.filter { $0.unit == ui }.allSatisfy { nodeDone($0) } }

    public func unitProgress(_ ui: Int) -> Double {
        let ns = Curriculum.nodes.filter { $0.unit == ui }
        var done = 0.0
        for n in ns {
            if case let .skill(_, id) = n { done += Double(min(skillLv(id), Curriculum.levels)) / Double(Curriculum.levels) }
            else { done += nodeDone(n) ? 1 : 0 }
        }
        return ns.isEmpty ? 0 : done / Double(ns.count)
    }

    /// Erste Einheit, die noch nicht abgeschlossen ist.
    public var currentUnit: Int {
        let i = currentNode
        return i >= Curriculum.nodes.count ? Curriculum.units.count - 1 : Curriculum.nodes[i].unit
    }

    /// Fertigkeiten, die schon begonnen wurden (für Training).
    public var startedSkills: [String] { Curriculum.allSkills.map(\.id).filter { skillLv($0) >= 1 } }

    // MARK: Änderungen

    public mutating func addDay(xp: Int = 0, n: Int = 0, c: Int = 0, t: Int = 0, ms: Int = 0, rt: Int = 0, rn: Int = 0, p: Int = 0,
                                today: String = Day.str())
    {
        var cur = days[today] ?? DayStat()
        cur.xp += xp
        cur.n += n
        cur.c += c
        cur.t += t
        cur.ms += ms
        cur.rt += rt
        cur.rn += rn
        cur.p += p
        days[today] = cur
    }

    /// Antwort für eine Fertigkeit zählen; mit Zeit (ms) auch für Tempo und Verlauf.
    public mutating func recordAnswer(_ skillId: String, _ ok: Bool, ms: Int? = nil, today: String = Day.str()) {
        var k = skills[skillId] ?? SkillProgress()
        k.t += 1
        if ok { k.c += 1 }
        k.last = today
        if let ms { k.addTimed(ok: ok, ms: ms) }
        skills[skillId] = k
    }

    /// Falsch gelöste Aufgabe fürs Fehler-Training merken
    mutating func addMistake(_ k: MistakeKind) {
        mistakes[k.key] = min(Self.mistakeCap, (mistakes[k.key] ?? 0) + 1)
    }

    /// Einen offenen Fehler dieser Art erledigen (false: es war keiner offen)
    mutating func fixMistake(_ k: MistakeKind) -> Bool {
        guard let n = mistakes[k.key] else { return false }
        mistakes[k.key] = n > 1 ? n - 1 : nil
        return true
    }

    /// Lektion der Uhrzeit von `date` zuordnen (für „Wann lernst du?“)
    public mutating func countHour(of date: Date) {
        let h = Day.calendar.component(.hour, from: date)
        if hours.indices.contains(h) { hours[h] += 1 }
    }

    public mutating func setSkillLevel(_ skillId: String, _ lv: Int) {
        var k = skills[skillId] ?? SkillProgress()
        k.lv = max(k.lv, lv)
        skills[skillId] = k
    }

    /// Schließt alle Einheiten vor target ab (bestandener Einstufungstest).
    public mutating func completeUnitsBefore(_ target: Int, today: String = Day.str()) {
        for u in 0 ..< min(target, Curriculum.units.count) {
            for sk in Curriculum.units[u].skills {
                setSkillLevel(sk.id, Curriculum.levels)
                skills[sk.id]?.seen = true
            }
            let uid = Curriculum.units[u].id
            if (reviews[uid] ?? "").isEmpty { reviews[uid] = today }
        }
    }

    // MARK: Erfolge

    /// Neu erreichte Erfolge markieren und zurückgeben.
    public mutating func newAchievements(today: String = Day.str()) -> [Achievement] {
        var out: [Achievement] = []
        for a in Achievement.all where (ach[a.id] ?? "").isEmpty && a.test(self) {
            ach[a.id] = today
            out.append(a)
        }
        return out
    }

    // MARK: Sicherung als Text

    public func exportCode() -> String { "KK1:" + json().base64EncodedString() }

    public enum CodeError: LocalizedError, Equatable {
        case notACode, unknownFormat, damaged
        public var errorDescription: String? {
            switch self {
            case .notACode: return tr("Kein gültiger Sicherungscode.")
            case .unknownFormat: return tr("Unbekanntes Format.")
            case .damaged: return tr("Der Code ist unvollständig oder beschädigt.")
            }
        }
    }

    public static func importCode(_ code: String) throws -> AppState {
        let t = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.hasPrefix("KK1:") else { throw CodeError.notACode }
        var b64 = String(t.dropFirst(4)).filter { !$0.isWhitespace }
        while b64.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw CodeError.damaged }
        guard (obj["v"] as? NSNumber)?.intValue == 1 else { throw CodeError.unknownFormat }
        guard let s = try? JSONDecoder().decode(AppState.self, from: data) else { throw CodeError.damaged }
        return s
    }
}

public struct Achievement: Identifiable {
    public let id: String
    private let name: String
    private let about: String
    /// Symbol-Name wie in der Web-Version (flag, flame, star, coin, bolt, grad, trophy, crown)
    public let icon: String
    public let test: (AppState) -> Bool

    init(id: String, title: String, desc: String, icon: String, test: @escaping (AppState) -> Bool) {
        self.id = id
        name = title
        about = desc
        self.icon = icon
        self.test = test
    }

    public var title: String { tr(name) }
    public var desc: String { tr(about) }

    public static let all: [Achievement] = [
        Achievement(id: "first", title: de("Erste Schritte"), desc: de("Erste Lektion abgeschlossen"), icon: "flag") { $0.lessonsDone >= 1 },
        Achievement(id: "streak3", title: de("Dranbleiber"), desc: de("3 Tage in Folge gelernt"), icon: "flame") { $0.bestStreak >= 3 },
        Achievement(id: "streak7", title: de("Wochenserie"), desc: de("7 Tage in Folge gelernt"), icon: "flame") { $0.bestStreak >= 7 },
        Achievement(id: "streak30", title: de("Monatsserie"), desc: de("30 Tage in Folge gelernt"), icon: "flame") { $0.bestStreak >= 30 },
        Achievement(id: "quests7", title: de("Dreierpack"), desc: de("An 7 Tagen alle Tagesaufgaben geschafft"), icon: "target") { $0.questDays >= 7 },
        Achievement(id: "quests30", title: de("Dauerbrenner"), desc: de("An 30 Tagen alle Tagesaufgaben geschafft"), icon: "target") { $0.questDays >= 30 },
        Achievement(id: "perfect10", title: de("Perfektionist"), desc: de("10 fehlerfreie Lektionen"), icon: "star") { $0.perfect >= 10 },
        Achievement(id: "xp500", title: de("Fleißig"), desc: de("500 XP gesammelt"), icon: "coin") { $0.totalXP >= 500 },
        Achievement(id: "xp2000", title: de("Ehrgeizig"), desc: de("2.000 XP gesammelt"), icon: "coin") { $0.totalXP >= 2000 },
        Achievement(id: "xp5000", title: de("Großverdiener"), desc: de("5.000 XP gesammelt"), icon: "coin") { $0.totalXP >= 5000 },
        Achievement(id: "blitz15", title: de("Blitzmerker"), desc: de("15 Punkte in einer Blitzrunde"), icon: "bolt") { $0.blitzBest >= 15 },
        Achievement(id: "exam1", title: de("Prüfungsreif"), desc: de("Note 1 in der Probeprüfung"), icon: "grad") { $0.examBest >= 92 },
        Achievement(id: "u1", title: de("Solides Fundament"), desc: de("Grundlagen abgeschlossen"), icon: "trophy") { $0.unitDone(0) },
        Achievement(id: "u6", title: de("Prozent-Profi"), desc: de("Prozentrechnung gemeistert"), icon: "trophy") { $0.unitDone(5) },
        Achievement(id: "u8", title: de("Zinsfuchs"), desc: de("Zinsrechnung gemeistert"), icon: "trophy") { $0.unitDone(7) },
        Achievement(id: "u10", title: de("Devisenkenner"), desc: de("Devisen gemeistert"), icon: "trophy") { $0.unitDone(9) },
        Achievement(id: "u12", title: de("Praxisprofi"), desc: de("Bankpraxis gemeistert"), icon: "trophy") { $0.unitDone(11) },
        Achievement(id: "all", title: de("Kopfkapitalist"), desc: de("Alle Einheiten abgeschlossen"), icon: "crown") { $0.currentNode >= Curriculum.nodes.count },
    ]
}

/// Stand der Lernserie an einem Tag
public struct StreakInfo: Equatable {
    /// So viele Lerntage in Folge bringen einen Serienschutz, und so viele lassen sich höchstens ansparen
    public static let daysPerShield = 7
    public static let maxShields = 2

    /// Lerntage der laufenden Serie
    public let run: Int
    /// Serienschutz übrig
    public let have: Int
    /// Lerntage bis zum nächsten Serienschutz (0: Vorrat voll)
    public let next: Int
    /// Verpasste Tage, die ein Serienschutz überbrückt hat
    public let saved: [String]
    /// Heute einen Serienschutz verdient
    public let earned: Bool
}

/// Geht die Lerntage (aufsteigende Tagesnummern) durch; `end`: Tag, bis zu dem verpasste Tage zählen
private struct StreakWalk {
    var run = 0, have = 0, step = 0, best = 0
    var saved: [Int] = []
    var earned = false

    init(_ list: [Int], end: Int? = nil) {
        var prev: Int?
        for d in list {
            bridge(prev, d)
            run += 1
            earned = false
            if have < StreakInfo.maxShields {
                step += 1
                if step == StreakInfo.daysPerShield {
                    earned = true
                    have += 1
                    step = 0
                }
            }
            best = max(best, run)
            prev = d
        }
        if let end, prev != end {
            bridge(prev, end)
            earned = false
        }
    }

    /// Verpasste Tage bis d überbrücken – reicht der Schutz nicht, endet die Serie
    private mutating func bridge(_ prev: Int?, _ d: Int) {
        guard let prev else { return }
        let gap = d - prev - 1
        if gap > have {
            (run, have, step, saved) = (0, 0, 0, [])
        } else if gap > 0 {
            saved += (prev + 1 ..< d)
            have -= gap
        }
    }
}
