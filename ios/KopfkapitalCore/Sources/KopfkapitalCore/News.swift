/// Was ist neu? Erscheint nach jedem Update einmal und steht im Profil zum Nachlesen.
/// Neueste Version zuerst. Dieselbe Liste steht in js/news.js (tests/news.test.mjs vergleicht beide und die Nummer in project.yml).
public enum News {
    public enum Tint: String, Equatable { case pri, gold, ok, flame, bad }

    public struct Item: Equatable {
        /// Symbol-Name wie in der Web-App
        public let icon: String
        public let tint: Tint
        private let name: String
        private let about: String

        init(icon: String, tint: Tint, title: String, text: String) {
            self.icon = icon
            self.tint = tint
            name = title
            about = text
        }

        public var title: String { tr(name) }
        public var text: String { tr(about) }
    }

    public struct Release: Equatable {
        public let version: String
        public let date: String
        public let items: [Item]
    }

    public static let releases: [Release] = [
        Release(version: "2.3", date: "2026-12-27", items: [
            Item(icon: "globe", tint: .pri, title: de("Englisch und Polnisch"), text: de("Kopfkapital spricht jetzt drei Sprachen. Umstellen kannst du im Profil unter „Sprache“.")),
        ]),
        Release(version: "2.2", date: "2026-12-24", items: [
            Item(icon: "pie", tint: .ok, title: de("Einheit 12: Bankpraxis"), text: de("Rechne mit Fonds, Abgeltungsteuer, Skonto und Bilanzkennzahlen, wie in Beratung und Prüfung.")),
            Item(icon: "target", tint: .gold, title: de("Tagesaufgaben"), text: de("Erledige jeden Tag drei kleine Aufgaben. Den Stand siehst du oben im Lernpfad.")),
            Item(icon: "bulb", tint: .pri, title: de("Tipps beim Rechnen"), text: de("Steckst du fest? Die Glühbirne zeigt dir den nächsten Schritt, aber nie die Lösung.")),
            Item(icon: "refresh", tint: .ok, title: de("Weitermachen"), text: de("Unterbrochen? Deine angefangene Lektion wartet im Lernpfad, bis du weitermachst.")),
            Item(icon: "sliders", tint: .pri, title: de("Eigenes Training"), text: de("Bestimme Themen, Länge und Schwierigkeit selbst. Du findest es im Tab „Training“.")),
            Item(icon: "calendar", tint: .flame, title: de("Wochenrückblick"), text: de("Montags siehst du, wie deine letzte Woche lief, verglichen mit der Woche davor.")),
            Item(icon: "search", tint: .gold, title: de("Suche und Formelsammlung"), text: de("Finde im Tab „Wissen“ jedes Thema per Suche und alle Formeln auf einen Blick.")),
        ]),
        Release(version: "2.1", date: "2026-12-24", items: [
            Item(icon: "sparkles", tint: .pri, title: de("Alles Neue auf einen Blick"), text: de("Nach jedem Update zeigt dir Kopfkapital hier einmal, was dazugekommen ist.")),
            Item(icon: "grad", tint: .gold, title: de("Probeprüfung"), text: de("20 gemischte Aufgaben aus allem, was du gelernt hast – am Ende mit Punkten und Note.")),
            Item(icon: "bulb", tint: .ok, title: de("Fehler ansehen"), text: de("Lies nach jeder Lektion deine falschen Aufgaben mit Lösung und Rechenweg nach.")),
            Item(icon: "shield", tint: .flame, title: de("Serienschutz"), text: de("Für 7 Lerntage in Folge bekommst du einen Schutz. Verpasst du einen Tag, bleibt deine Serie bestehen.")),
        ]),
    ]

    public static var version: String { releases[0].version }

    /// Alles, was seit der zuletzt gesehenen Version neu ist. Unbekannt (älter als diese Liste): nur die neueste Version.
    public static func since(_ seen: String?) -> [Release] {
        guard let k = releases.firstIndex(where: { $0.version == seen }) else { return Array(releases.prefix(1)) }
        return Array(releases.prefix(k))
    }
}
