import Foundation

// Eigenes Training: was man auswählt (Themen, Länge, Schwierigkeit) und was sich daraus ergibt.
// Dieselben Regeln wie in der Web-App (js/custom.js).

public struct TrainingChoice: Codable, Equatable, Sendable {
    public enum Mode: String, Codable, CaseIterable, Sendable {
        case easy, reached, hard

        public var title: String {
            switch self {
            case .easy: return tr("Leicht")
            case .reached: return tr("Wie erreicht")
            case .hard: return tr("Schwer")
            }
        }

        public var hint: String {
            switch self {
            case .easy: return tr("Alles auf Stufe 1, zum Aufwärmen und für mehr Tempo.")
            case .reached: return tr("Jedes Thema auf der Stufe, die du geschafft hast.")
            case .hard: return tr("Alles auf Stufe \(Curriculum.levels), auch wo du noch nicht so weit bist.")
            }
        }
    }

    /// Eine Schnellauswahl („Alle“, „Schwächen“ …)
    public struct Preset: Equatable, Identifiable {
        public let id: String
        public let title: String
        public let skills: [String]
    }

    public static let counts = [10, 20, 30]
    /// So viele Tage ohne Übung gelten als lange
    public static let staleDays = 14

    /// In der Reihenfolge des Lernpfads
    public let skills: [String]
    public let count: Int
    public let mode: Mode
    /// Zu welchem Lernstand die Auswahl gehört
    public let resetAt: Int

    public init(_ s: AppState, _ ids: Set<String>, count: Int, mode: Mode) {
        skills = s.startedSkills.filter { ids.contains($0) }
        self.count = count
        self.mode = mode
        resetAt = s.resetAt
    }

    /// Gemerkte Auswahl prüfen: Es zählen nur begonnene Themen (nil: nichts übrig, oder inzwischen wurde zurückgesetzt)
    public func checked(_ s: AppState) -> TrainingChoice? {
        guard resetAt == s.resetAt, Self.counts.contains(count) else { return nil }
        let out = TrainingChoice(s, Set(skills), count: count, mode: mode)
        return out.skills.isEmpty ? nil : out
    }

    /// Vorschlag, solange nichts gemerkt ist: Gibt es erst eine Einheit, ist sie schon gewählt.
    public static func first(_ s: AppState) -> TrainingChoice {
        let ids = s.startedSkills
        let one = Set(ids.map { Curriculum.skill($0).unit }).count == 1
        return TrainingChoice(s, one ? Set(ids) : [], count: counts[0], mode: .reached)
    }

    /// Gewählte Themen mit der Stufe ihrer Aufgaben
    public func pool(_ s: AppState) -> [Engine.PoolItem] {
        skills.map { id in
            let lv: Int
            switch mode {
            case .easy: lv = 1
            case .reached: lv = min(Curriculum.levels, s.skillLv(id))
            case .hard: lv = Curriculum.levels
            }
            return Engine.PoolItem(id: id, lv: lv, w: 1)
        }
    }

    /// XP für n Aufgaben: je Aufgabe einer, wie im Tagestraining. Leichter als schon geschafft zählt halb – sonst wären viele
    /// leichte Aufgaben der bequemste Weg zu XP.
    static func xp(_ s: AppState, _ tasks: [MistakeKind], _ n: Int) -> Int {
        tasks.contains { $0.lv < min(Curriculum.levels, s.skillLv($0.skill)) } ? (n + 1) / 2 : n
    }

    public func xp(_ s: AppState) -> Int {
        Self.xp(s, pool(s).map { MistakeKind(skill: $0.id, lv: $0.lv) }, count)
    }

    /// Auswahl in Worten: ganze Einheiten mit ihrem Namen, sonst die Themen
    public func name(_ s: AppState) -> String {
        let ids = s.startedSkills
        if skills.count == ids.count, ids.count > 1 { return tr("Alle Themen") }
        return Curriculum.units.flatMap { u -> [String] in
            let mine = u.skills.filter { ids.contains($0.id) }
            let on = mine.filter { skills.contains($0.id) }
            return on.count > 1 && on.count == mine.count ? [tr(u.title)] : on.map { tr($0.title) }
        }.joined(separator: ", ")
    }

    /// Schnellauswahl; was leer wäre, fehlt
    public static func presets(_ s: AppState, today: String = Day.str()) -> [Preset] {
        let ids = s.startedSkills
        let weak = Set(s.weaknesses(.max).map(\.id))
        let now = Day.number(today) ?? 0
        let stale = ids.filter { id in
            guard let last = Day.number(s.skills[id]?.last ?? "") else { return true }
            return now - last >= staleDays
        }
        return [
            Preset(id: "all", title: tr("Alle"), skills: ids),
            Preset(id: "weak", title: tr("Schwächen"), skills: ids.filter { weak.contains($0) }),
            Preset(id: "stale", title: tr("Lange nicht geübt"), skills: stale),
        ].filter { !$0.skills.isEmpty }
    }
}
