import Foundation

/// Unterbrochene Lektion: iOS beendet Apps im Hintergrund. Damit eine angefangene Lektion dann nicht weg ist, liegt sie nach
/// jeder Antwort örtlich auf dem Gerät – nicht im abgeglichenen Lernstand. Dieselben Regeln wie in der Web-App (js/saved.js).
public struct SavedLesson: Codable {
    /// Hochzählen, wenn sich der Aufbau ändert: Ältere Lektionen werden dann nicht mehr angeboten
    static let version = 1
    /// Fortsetzen geht am selben Tag, über Mitternacht hinweg höchstens so lange
    static let keep: TimeInterval = 3 * 3600

    private let v: Int
    /// Zeitpunkt der Sicherung
    public let at: Date
    /// Letztes Zurücksetzen des Lernstands (siehe `AppState.resetAt`)
    private let reset: Int
    /// Brachte die Lektion beim Sichern noch etwas Neues?
    private let fresh: Bool
    public let lesson: LessonSession

    /// nil: Die Blitzrunde läuft gegen die Uhr, und ohne Antwort ist nichts verloren
    public init?(_ lesson: LessonSession, state: AppState, now: Date = Date()) {
        guard Self.resumable(lesson) else { return nil }
        v = Self.version
        at = now
        reset = state.resetAt
        fresh = !Self.achieved(lesson, state)
        self.lesson = lesson
    }

    private static func resumable(_ l: LessonSession) -> Bool { l.kind != .blitz && l.phase != .over && !l.log.isEmpty }

    public func data() -> Data? { try? JSONEncoder().encode(self) }

    /// Gesicherte Lektion einlesen; nil bei allem, was nicht stimmt (kaputt, ältere Version)
    public init?(data: Data) {
        guard let s = try? JSONDecoder().decode(SavedLesson.self, from: data), s.v == Self.version, Self.resumable(s.lesson), s.lesson.isSound
        else { return nil }
        self = s
    }

    /// Bringt die Lektion nichts Neues mehr? Dann ist sie inzwischen (auf einem anderen Gerät) geschafft.
    private static func achieved(_ l: LessonSession, _ S: AppState) -> Bool {
        switch l.kind {
        case .skill: return l.skill.map { S.skillLv($0) >= l.lv } ?? false
        case .review: return l.unit.map { S.reviews[Curriculum.units[$0].id] != nil } ?? false
        case .jump: return l.target.map { S.currentUnit >= $0 } ?? false
        case .mistakes: return S.openMistakes == 0
        default: return false
        }
    }

    /// Darf sie noch angeboten werden? Nicht nach dem Zurücksetzen, nicht zu spät und nicht, wenn sie inzwischen geschafft ist.
    public func isValid(_ S: AppState, now: Date = Date()) -> Bool {
        reset == S.resetAt && (Day.str(at) == Day.str(now) || abs(now.timeIntervalSince(at)) < Self.keep) && !(fresh && Self.achieved(lesson, S))
    }

    /// Weitermachen: Die Pause zählt nicht mit, und nach einer richtigen Antwort geht es gleich mit der nächsten Aufgabe weiter
    public func resumed(now: Date = Date()) -> LessonSession {
        var l = lesson
        l.skip(now.timeIntervalSince(at))
        if l.phase == .feedback && l.ok == true { _ = l.next(now: now) }
        return l
    }
}

extension LessonSession {
    /// Lässt sich mit den eingelesenen Werten weiterrechnen, ohne dass etwas ins Leere greift?
    var isSound: Bool {
        func skillOK(_ id: String, _ lv: Int) -> Bool { Curriculum.skills[id] != nil && (0 ... Curriculum.levels).contains(lv) }
        func questionOK(_ q: Question) -> Bool {
            guard skillOK(q.skill, q.level), q.level > 0, !q.steps.isEmpty else { return false }
            switch q.type {
            case .input: return q.answer?.isFinite == true
            case .choice: return q.options.map { $0.indices.contains(q.correctIndex ?? -1) } ?? false
            case .tf: return q.correctBool != nil
            }
        }
        // Mit Obergrenze: Beim Weiterzählen darf nichts überlaufen
        func count(_ n: Int, max: Int = 1_000_000) -> Bool { (0 ... max).contains(n) }
        guard slots > 0, slots <= items.count, items.indices.contains(i), blitzEnd == nil,
              items.allSatisfy({ questionOK($0.q) && (0 ... slots).contains($0.slot) }),
              [done, right, wrong, retries, combo, best, score, hints].allSatisfy({ count($0) }), count(activeMs, max: 1_000_000_000),
              log.allSatisfy({ skillOK($0.skill, $0.lv) && $0.lv > 0 && count($0.ms) }), missed.allSatisfy({ questionOK($0.q) }),
              input.allSatisfy({ $0 == "," || ("0" ... "9").contains($0) }), phase == .ask || ok != nil
        else { return false }
        if kind == .skill || skill != nil, !skillOK(skill ?? "", lv) { return false }
        if kind == .review || unit != nil, !Curriculum.units.indices.contains(unit ?? -1) { return false }
        return kind != .jump || Curriculum.units.indices.contains(target ?? -1)
    }
}
