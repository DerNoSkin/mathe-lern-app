import Foundation

/// Rohaufgabe, wie sie ein Generator liefert (entspricht dem Objekt aus den JS-Lerninhalten).
public struct Raw {
    public var q: String
    public var story: String?
    public var label: String?
    public var a: Double?
    public var unit: String?
    public var expr: Bool
    public var steps: [String]
    public var wrong: [Double]?
    public var options: [String]?
    public var correct: Int?
    public var tf: Bool?
    public var dec: Int?
    public var noMC: Bool
    public var noTF: Bool

    public init(q: String, story: String? = nil, label: String? = nil, a: Double? = nil, unit: String? = nil,
                expr: Bool = false, steps: [String] = [], wrong: [Double]? = nil, options: [String]? = nil,
                correct: Int? = nil, tf: Bool? = nil, dec: Int? = nil, noMC: Bool = false, noTF: Bool = false)
    {
        self.q = q
        self.story = story
        self.label = label
        self.a = a
        self.unit = unit
        self.expr = expr
        self.steps = steps
        self.wrong = wrong
        self.options = options
        self.correct = correct
        self.tf = tf
        self.dec = dec
        self.noMC = noMC
        self.noTF = noTF
    }
}

/// Baustein einer Lernkarte.
public enum CardBlock: Equatable {
    /// Absatz (mit **fett**)
    case p(String)
    /// Formel
    case f(String)
    /// Beispiel mit Lösungsschritten
    case ex(String, [String])
    /// Tipp
    case tip(String)
    /// Tabelle (Zeilen mit Zellen)
    case table([[String]])
}

/// Eine Fertigkeit mit drei Stufen.
public final class Skill {
    public let id: String
    public let title: String
    /// Rechenzeichen als Symbol (z. B. "+") – oder
    public let sym: String?
    /// Name eines Symbols (z. B. "chart")
    public let icon: String?
    public let desc: String
    public let card: [CardBlock]
    let gen: (Int) -> Raw
    public internal(set) var unit = 0
    public internal(set) var index = 0

    init(id: String, title: String, sym: String? = nil, icon: String? = nil, desc: String, card: [CardBlock], gen: @escaping (Int) -> Raw) {
        self.id = id
        self.title = title
        self.sym = sym
        self.icon = icon
        self.desc = desc
        self.card = card
        self.gen = gen
    }

    /// Neue Rohaufgabe auf Stufe 1…3.
    public func generate(_ level: Int) -> Raw { gen(level) }
}

/// Eine Einheit des Lernpfads.
public final class LearnUnit {
    public let id: String
    public let title: String
    public let desc: String
    /// Farbe als "#rrggbb"
    public let color: String
    public let skills: [Skill]
    public internal(set) var index = 0

    init(id: String, title: String, desc: String, color: String, skills: [Skill]) {
        self.id = id
        self.title = title
        self.desc = desc
        self.color = color
        self.skills = skills
    }
}

/// Knoten im Lernpfad: eine Fertigkeit oder die Wiederholung („Tresor“) am Ende einer Einheit.
public enum PathNode: Equatable {
    case skill(unit: Int, skill: String)
    case review(unit: Int, id: String)

    public var unit: Int {
        switch self {
        case let .skill(u, _), let .review(u, _): return u
        }
    }

    /// Fertigkeit des Knotens (nil beim Tresor)
    public var skillId: String? {
        if case let .skill(_, id) = self { return id }
        return nil
    }
}
