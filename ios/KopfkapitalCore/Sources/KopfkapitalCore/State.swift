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

public struct SkillProgress: Codable, Equatable {
    public var lv = 0
    public var c = 0
    public var t = 0
    public var last = ""
    public var seen = false

    public init(lv: Int = 0, c: Int = 0, t: Int = 0, last: String = "", seen: Bool = false) {
        self.lv = lv
        self.c = c
        self.t = t
        self.last = last
        self.seen = seen
    }

    enum CodingKeys: String, CodingKey { case lv, c, t, last, seen }

    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        lv = max(0, int(k, .lv)) // negative Stufe → Lektion mit Stufe ≤ 0 → Absturz im Generator
        c = int(k, .c)
        t = int(k, .t)
        last = (try? k.decodeIfPresent(String.self, forKey: .last)) ?? ""
        seen = ((try? k.decodeIfPresent(Bool.self, forKey: .seen)) ?? nil) ?? false
    }
}

public struct DayStat: Codable, Equatable {
    public var xp = 0
    public var n = 0
    public var c = 0
    public var t = 0
    public var ms = 0

    public init(xp: Int = 0, n: Int = 0, c: Int = 0, t: Int = 0, ms: Int = 0) {
        self.xp = xp
        self.n = n
        self.c = c
        self.t = t
        self.ms = ms
    }

    enum CodingKeys: String, CodingKey { case xp, n, c, t, ms }

    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        xp = int(k, .xp)
        n = int(k, .n)
        c = int(k, .c)
        t = int(k, .t)
        ms = int(k, .ms)
    }
}

public struct Settings: Codable, Equatable {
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
        goal = int(k, .goal, 20)
        sound = ((try? k.decodeIfPresent(Bool.self, forKey: .sound)) ?? nil) ?? true
        haptics = ((try? k.decodeIfPresent(Bool.self, forKey: .haptics)) ?? nil) ?? true
        reminder = ((try? k.decodeIfPresent(Bool.self, forKey: .reminder)) ?? nil) ?? false
        reminderHour = min(23, max(0, int(k, .reminderHour, 19)))
        reminderMinute = min(59, max(0, int(k, .reminderMinute, 0)))
    }
}

public struct AppState: Codable, Equatable {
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
    public var ach: [String: String] = [:]
    /// Zeitpunkt des letzten Zurücksetzens (ältere Stände anderer Geräte zählen dann nicht mehr)
    public var resetAt = 0

    public init(today: String = Day.str()) { createdAt = today }

    enum CodingKeys: String, CodingKey { case v, createdAt, updatedAt, onboarded, settings, skills, reviews, days, perfect, blitzBest, ach, resetAt }

    /// Fehlende Felder werden ergänzt (ältere oder fremde Stände bleiben ladbar).
    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        v = int(k, .v, 1)
        createdAt = ((try? k.decodeIfPresent(String.self, forKey: .createdAt)) ?? nil) ?? Day.str()
        updatedAt = int(k, .updatedAt)
        onboarded = ((try? k.decodeIfPresent(Bool.self, forKey: .onboarded)) ?? nil) ?? false
        settings = ((try? k.decodeIfPresent(Settings.self, forKey: .settings)) ?? nil) ?? Settings()
        skills = ((try? k.decodeIfPresent([String: SkillProgress].self, forKey: .skills)) ?? nil) ?? [:]
        reviews = ((try? k.decodeIfPresent([String: String].self, forKey: .reviews)) ?? nil) ?? [:]
        days = ((try? k.decodeIfPresent([String: DayStat].self, forKey: .days)) ?? nil) ?? [:]
        perfect = int(k, .perfect)
        blitzBest = int(k, .blitzBest)
        ach = ((try? k.decodeIfPresent([String: String].self, forKey: .ach)) ?? nil) ?? [:]
        resetAt = int(k, .resetAt)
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

    /// Zwei Stände zusammenführen (z. B. nach dem Einspielen eines Sicherungscodes): Fortschritt geht nie verloren.
    public static func merge(_ a: AppState, _ b: AppState) -> AppState {
        // Wurde auf einem Gerät zurückgesetzt, zählt der ältere Stand des anderen nicht mehr.
        if a.resetAt > b.updatedAt { return a }
        if b.resetAt > a.updatedAt { return b }
        var out = a.updatedAt >= b.updatedAt ? a : b
        out.onboarded = a.onboarded || b.onboarded
        out.createdAt = a.createdAt < b.createdAt ? a.createdAt : b.createdAt
        out.updatedAt = max(a.updatedAt, b.updatedAt)
        out.resetAt = max(a.resetAt, b.resetAt)
        out.perfect = max(a.perfect, b.perfect)
        out.blitzBest = max(a.blitzBest, b.blitzBest)
        for id in Set(a.skills.keys).union(b.skills.keys) {
            let x = a.skills[id] ?? SkillProgress()
            let y = b.skills[id] ?? SkillProgress()
            out.skills[id] = SkillProgress(lv: max(x.lv, y.lv), c: max(x.c, y.c), t: max(x.t, y.t), last: x.last > y.last ? x.last : y.last, seen: x.seen || y.seen)
        }
        for id in Set(a.reviews.keys).union(b.reviews.keys) {
            out.reviews[id] = a.reviews[id].flatMap { $0.isEmpty ? nil : $0 } ?? b.reviews[id]
        }
        for d in Set(a.days.keys).union(b.days.keys) {
            let x = a.days[d] ?? DayStat()
            let y = b.days[d] ?? DayStat()
            out.days[d] = DayStat(xp: max(x.xp, y.xp), n: max(x.n, y.n), c: max(x.c, y.c), t: max(x.t, y.t), ms: max(x.ms, y.ms))
        }
        for id in Set(a.ach.keys).union(b.ach.keys) {
            out.ach[id] = a.ach[id].flatMap { $0.isEmpty ? nil : $0 } ?? b.ach[id]
        }
        return out
    }

    // MARK: Abgeleitete Werte

    public var totalXP: Int { days.values.reduce(0) { $0 + $1.xp } }
    public var lessonsDone: Int { days.values.reduce(0) { $0 + $1.n } }
    public func todayXP(_ today: String = Day.str()) -> Int { days[today]?.xp ?? 0 }

    public var accuracy: Double {
        var c = 0, t = 0
        for d in days.values {
            c += d.c
            t += d.t
        }
        return t > 0 ? Double(c) / Double(t) : 0
    }

    /// Aktuelle Serie (Tage in Folge mit Lernaktivität). Heute noch offen zählt nicht als Bruch.
    public func streak(_ today: String = Day.str()) -> Int {
        var d = today
        if !((days[d]?.xp ?? 0) > 0) { d = Day.add(d, -1) }
        var n = 0
        while (days[d]?.xp ?? 0) > 0 {
            n += 1
            d = Day.add(d, -1)
        }
        return n
    }

    public var bestStreak: Int {
        let list = days.keys.filter { (days[$0]?.xp ?? 0) > 0 }.sorted()
        var best = 0, run = 0
        var prev: String?
        for d in list {
            run = prev != nil && Day.add(prev!, 1) == d ? run + 1 : 1
            best = max(best, run)
            prev = d
        }
        return best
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

    public mutating func addDay(xp: Int = 0, n: Int = 0, c: Int = 0, t: Int = 0, ms: Int = 0, today: String = Day.str()) {
        var cur = days[today] ?? DayStat()
        cur.xp += xp
        cur.n += n
        cur.c += c
        cur.t += t
        cur.ms += ms
        days[today] = cur
    }

    public mutating func recordAnswer(_ skillId: String, _ ok: Bool, today: String = Day.str()) {
        var k = skills[skillId] ?? SkillProgress()
        k.t += 1
        if ok { k.c += 1 }
        k.last = today
        skills[skillId] = k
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
            case .notACode: return "Kein gültiger Sicherungscode."
            case .unknownFormat: return "Unbekanntes Format."
            case .damaged: return "Der Code ist unvollständig oder beschädigt."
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
    public let title: String
    public let desc: String
    /// Symbol-Name wie in der Web-Version (flag, flame, star, coin, bolt, trophy, crown)
    public let icon: String
    public let test: (AppState) -> Bool

    public static let all: [Achievement] = [
        Achievement(id: "first", title: "Erste Schritte", desc: "Erste Lektion abgeschlossen", icon: "flag") { $0.lessonsDone >= 1 },
        Achievement(id: "streak3", title: "Dranbleiber", desc: "3 Tage in Folge gelernt", icon: "flame") { $0.bestStreak >= 3 },
        Achievement(id: "streak7", title: "Wochenserie", desc: "7 Tage in Folge gelernt", icon: "flame") { $0.bestStreak >= 7 },
        Achievement(id: "streak30", title: "Monatsserie", desc: "30 Tage in Folge gelernt", icon: "flame") { $0.bestStreak >= 30 },
        Achievement(id: "perfect10", title: "Perfektionist", desc: "10 fehlerfreie Lektionen", icon: "star") { $0.perfect >= 10 },
        Achievement(id: "xp500", title: "Fleißig", desc: "500 XP gesammelt", icon: "coin") { $0.totalXP >= 500 },
        Achievement(id: "xp2000", title: "Ehrgeizig", desc: "2.000 XP gesammelt", icon: "coin") { $0.totalXP >= 2000 },
        Achievement(id: "blitz15", title: "Blitzmerker", desc: "15 Punkte in einer Blitzrunde", icon: "bolt") { $0.blitzBest >= 15 },
        Achievement(id: "u1", title: "Solides Fundament", desc: "Grundlagen abgeschlossen", icon: "trophy") { $0.unitDone(0) },
        Achievement(id: "u6", title: "Prozent-Profi", desc: "Prozentrechnung gemeistert", icon: "trophy") { $0.unitDone(5) },
        Achievement(id: "u8", title: "Zinsfuchs", desc: "Zinsrechnung gemeistert", icon: "trophy") { $0.unitDone(7) },
        Achievement(id: "u10", title: "Devisenkenner", desc: "Devisen gemeistert", icon: "trophy") { $0.unitDone(9) },
        Achievement(id: "all", title: "Kopfkapitalist", desc: "Alle Einheiten abgeschlossen", icon: "crown") { $0.currentNode >= Curriculum.nodes.count },
    ]
}
