import Foundation

// Tagesaufgaben: jeden Tag drei kleine Ziele – ein leichtes, ein mittleres, ein forderndes. Alles ergibt sich aus Datum und
// Lerntag, gespeichert wird nichts. Wie in der Web-App (js/quests.js).

public struct Quest: Equatable, Identifiable {
    /// Alle Werte wachsen nur: Geschafftes bleibt geschafft
    public enum Kind: Character {
        case xp = "x", lessons = "l", correct = "c", minutes = "m", path = "p", training = "t"

        /// Ziel für leicht, mittel und fordernd
        var goals: [Int] {
            switch self {
            case .xp: return [20, 30, 45]
            case .lessons: return [2, 3, 4]
            case .correct: return [12, 25, 35]
            case .minutes: return [2, 4, 6]
            case .path, .training: return [1, 2, 3]
            }
        }

        func value(_ d: DayStat) -> Int {
            switch self {
            case .xp: return d.xp
            case .lessons: return d.n
            case .correct: return d.c
            case .minutes: return d.ms / 60_000
            case .path: return d.p
            case .training: return max(0, d.n - d.p) // alles außerhalb des Lernpfads
            }
        }
    }

    public let kind: Kind
    public let goal: Int
    public let value: Int

    public var id: Kind { kind }
    public var done: Bool { value >= goal }

    /// `finished`: Der Lernpfad ist durchgespielt – dann zählen wiederholte Tresore weiter als Lernpfad
    public func text(finished: Bool = false) -> String {
        let lessons = goal == 1 ? "1\(NB)Lektion" : "\(goal)\(NB)Lektionen"
        switch kind {
        case .xp: return "Sammle \(goal) XP"
        case .lessons: return "Schließe \(goal) Lektionen ab"
        case .correct: return "Löse \(goal) Aufgaben richtig"
        case .minutes: return "Lerne \(goal) Minuten"
        case .path: return finished ? "Wiederhole \(goal)\(NB)\(goal == 1 ? "Tresor" : "Tresore")" : "Mach \(lessons) im Lernpfad"
        case .training: return "Mach \(lessons) im Training"
        }
    }

    /// Tag für Tag die Arten für leicht, mittel und fordernd, nach 52 Tagen von vorn (kein Vielfaches von 7, also hat kein
    /// Wochentag immer dieselben). Mindestens ein Ziel lenkt auf Lernpfad oder Training, XP und Lektionen kommen nie zusammen
    /// und liegen über dem, was Lernpfad und Training ohnehin bringen. Kein Ziel folgt am nächsten Tag noch einmal.
    /// Bitte nicht ändern: Sonst hätten auch vergangene Tage andere Aufgaben.
    static let plan: [[Kind]] = ("mpt ctx plc mtp tcx ptm tlc pcx tpm ctl pmc tpx cmt pcl txm ptc mpl tcm pxc tmp cpl pct tlm cpx mtc plm tpc mtx cmp tpl mct pxm "
        + "ctp tml cpm ptx mcp ptl tmc mpx ctm pml cpt tmx mpc tcl pmt txc pcm mtl tcp pmx")
        .split(separator: " ").map { $0.compactMap { Kind(rawValue: $0) } }

    /// Der allererste Lerntag ist überschaubar: nach etwa drei Lektionen geschafft
    static let first: [(Kind, Int)] = [(.path, 1), (.xp, 20), (.correct, 20)]

    static func list(_ day: String, _ d: DayStat, firstDay: String?) -> [Quest] {
        guard let firstDay, day > firstDay else {
            return first.map { Quest(kind: $0.0, goal: $0.1, value: $0.0.value(d)) }
        }
        let n = plan.count
        let kinds = plan[((Day.number(day) ?? 0) % n + n) % n]
        return kinds.enumerated().map { i, k in Quest(kind: k, goal: k.goals[i], value: k.value(d)) }
    }
}

extension AppState {
    private var firstLearned: String? { days.filter { DayStat.active($0.value) }.keys.min() }

    /// Die drei Aufgaben eines Tages
    public func quests(_ day: String = Day.str()) -> [Quest] {
        Quest.list(day, days[day] ?? DayStat(), firstDay: firstLearned)
    }

    /// An so vielen Tagen waren alle drei geschafft
    public var questDays: Int {
        let first = firstLearned
        return days.filter { day, d in Quest.list(day, d, firstDay: first).allSatisfy(\.done) }.count
    }
}
