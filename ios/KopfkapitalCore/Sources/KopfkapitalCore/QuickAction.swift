// Schnellstart: langes Drücken auf das App-Symbol, Siri, Spotlight und Aktionstaste (siehe QuickStart.swift).

public enum QuickAction: String, CaseIterable {
    case next, daily, blitz, mistakes

    public var title: String {
        switch self {
        case .next: return tr("Weiterlernen")
        case .daily: return tr("Tagestraining")
        case .blitz: return tr("Blitzrunde")
        case .mistakes: return tr("Fehler wiederholen")
        }
    }

    /// Was mit diesem Lernstand geht, in der Reihenfolge des Menüs
    public static func available(_ s: AppState) -> [QuickAction] {
        guard s.onboarded else { return [] }
        return allCases.filter { a in
            switch a {
            case .next: return s.currentNode < Curriculum.nodes.count
            case .daily, .blitz: return !s.startedSkills.isEmpty
            case .mistakes: return s.openMistakes > 0
            }
        }
    }

    /// Hinweis, wenn es gerade nicht geht (Siri kennt den Lernstand nicht)
    public var unavailable: String {
        switch self {
        case .next: return tr("Du hast alle Lektionen geschafft")
        case .daily, .blitz: return tr("Schließe erst eine Lektion ab")
        case .mistakes: return tr("Keine Fehler offen")
        }
    }

    public enum Decision { case run, wait, drop }

    /// Jetzt starten? `busy`: Es läuft etwas, das der Wunsch nicht unterbrechen darf (Lektion, offenes Blatt) – dann verfällt er.
    /// `covered`: Lernkarte, Ergebnis oder Einstieg sind offen – dann geht es danach los.
    public static func decide(active: Bool, onboarded: Bool, busy: Bool, covered: Bool) -> Decision {
        if busy { return .drop }
        return active && onboarded && !covered ? .run : .wait
    }
}
