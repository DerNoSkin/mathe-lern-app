import Foundation

/// Lehrplan: Einheiten → Fertigkeiten. Jede Fertigkeit hat 3 Stufen.
public enum Curriculum {
    public static let levels = 3

    public static let units: [LearnUnit] = {
        let us: [LearnUnit] = [U01.unit, U02.unit, U03.unit, U04.unit, U05.unit, U06.unit, U07.unit, U08.unit, U09.unit, U10.unit, U11.unit, U12.unit].map(nonBreaking)
        for (ui, u) in us.enumerated() {
            u.index = ui
            for (si, s) in u.skills.enumerated() {
                s.unit = ui
                s.index = si
            }
        }
        return us
    }()

    /// Karten und Aufgaben mit geschützten Leerzeichen zwischen Zahl und Einheit.
    private static func nonBreaking(_ u: LearnUnit) -> LearnUnit {
        LearnUnit(id: u.id, title: u.title, desc: u.desc, color: u.color, skills: u.skills.map { s in
            Skill(id: s.id, title: s.title, sym: s.sym, icon: s.icon, desc: s.desc, card: s.card.map(\.nonBreaking), gen: { s.generate($0).nonBreaking })
        })
    }

    /// Alle Fertigkeiten in Lernreihenfolge.
    public static let allSkills: [Skill] = units.flatMap(\.skills)

    public static let skills: [String: Skill] = Dictionary(uniqueKeysWithValues: allSkills.map { ($0.id, $0) })

    /// Lernpfad: alle Knoten in Reihenfolge (Fertigkeiten + Tresor-Wiederholung je Einheit).
    public static let nodes: [PathNode] = units.flatMap { u in
        u.skills.map { PathNode.skill(unit: u.index, skill: $0.id) } + [PathNode.review(unit: u.index, id: u.id)]
    }

    public static func skill(_ id: String) -> Skill { skills[id]! }
}
