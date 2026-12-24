/// Was ist neu? Erscheint nach jedem Update einmal und steht im Profil zum Nachlesen.
/// Neueste Version zuerst. Dieselbe Liste steht in js/news.js (tests/news.test.mjs vergleicht beide und die Nummer in project.yml).
public enum News {
    public enum Tint: String, Equatable { case pri, gold, ok, flame, bad }

    public struct Item: Equatable {
        /// Symbol-Name wie in der Web-App
        public let icon: String
        public let tint: Tint
        public let title: String
        public let text: String
    }

    public struct Release: Equatable {
        public let version: String
        public let date: String
        public let items: [Item]
    }

    public static let releases: [Release] = [
        Release(version: "2.1", date: "2026-12-24", items: [
            Item(icon: "sparkles", tint: .pri, title: "Alles Neue auf einen Blick", text: "Nach jedem Update zeigt dir Kopfkapital hier einmal, was dazugekommen ist."),
            Item(icon: "grad", tint: .gold, title: "Probeprüfung", text: "20 gemischte Aufgaben aus allem, was du gelernt hast – am Ende mit Punkten und Note."),
            Item(icon: "bulb", tint: .ok, title: "Fehler ansehen", text: "Lies nach jeder Lektion deine falschen Aufgaben mit Lösung und Rechenweg nach."),
            Item(icon: "shield", tint: .flame, title: "Serienschutz", text: "Für 7 Lerntage in Folge bekommst du einen Schutz. Verpasst du einen Tag, bleibt deine Serie bestehen."),
        ]),
    ]

    public static var version: String { releases[0].version }

    /// Alles, was seit der zuletzt gesehenen Version neu ist. Unbekannt (älter als diese Liste): nur die neueste Version.
    public static func since(_ seen: String?) -> [Release] {
        guard let k = releases.firstIndex(where: { $0.version == seen }) else { return Array(releases.prefix(1)) }
        return Array(releases.prefix(k))
    }
}
