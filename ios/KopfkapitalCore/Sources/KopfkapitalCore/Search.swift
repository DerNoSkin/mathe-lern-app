import Foundation

// Nachschlagen: Suche in den Lernkarten und Formelsammlung.
// Gegenstück: js/search.js – beide liefern dieselben Treffer (`testSameSearch` in SearchTests).

/// Ein gefundenes Thema: Titel und die passendste Stelle seiner Lernkarte, zerlegt in Stücke
public struct SearchHit: Equatable, Identifiable {
    public struct Piece: Equatable {
        public let text: String
        /// Fundstelle (wird hervorgehoben)
        public let hit: Bool
    }

    /// Woher die gezeigte Stelle stammt (`f` = Formel, `word` = Stichwort, das nicht auf der Karte steht)
    public enum Kind: String { case title, desc, p, f, ex, step, tip, table, word, unit }

    public let id: String
    public let kind: Kind
    public let title: [Piece]
    public let text: [Piece]
}

public enum CardSearch {
    /// Übliche Begriffe, die so nicht auf der Karte stehen. Ein Thema ohne Eintrag wird über seine Texte gefunden.
    static let words: [String: [String]] = [
        "add": ["Addition", "Plus", "Summe"],
        "sub": ["Subtraktion", "Minus", "Differenz"],
        "mul": ["Multiplikation", "Mal", "Produkt"],
        "div": ["Division", "Geteilt", "Quotient"],
        "dbl": ["Doppelt", "Halb"],
        "est": ["Schätzen", "Näherung", "Überschlagsrechnung"],
        "eadd": ["Addition", "Geld", "Summe"],
        "chg": ["Kasse", "Restgeld", "Herausgeben"],
        "dmul": ["Dezimalzahl", "Multiplikation"],
        "ddiv": ["Division", "Dividieren", "Geld"],
        "prop": ["Direkter Dreisatz", "Verhältnis"],
        "anti": ["Antiproportional", "Indirekter Dreisatz"],
        "avg": ["Mittel", "Gewichteter Durchschnitt", "Durchschnittskurs"],
        "split": ["Verteilungsschlüssel", "Aufteilung", "Gewinnverteilung", "Gesellschafter"],
        "frac": ["Bruchrechnen", "Anteil"],
        "p10": ["Prozentrechnen"],
        "pw": ["Prozentrechnen", "Provision", "Anteil"],
        "ps": ["Prozentrechnen", "Prozentsätze", "Anteil"],
        "gw": ["Prozentrechnen", "Ausgangswert"],
        "bn": ["Mehrwertsteuer", "Umsatzsteuer", "USt", "Nachlass", "Preisnachlass", "Zuschlag", "Preiserhöhung", "Kalkulation"],
        "pp": ["Steigerung", "Rückgang", "Zunahme", "Wachstum", "Zinserhöhung"],
        "zj": ["p.a.", "Guthabenzinsen", "Habenzinsen", "Sparbuch", "Festgeld", "Zinsformel"],
        "zm": ["Quartal", "Festgeld", "Zinsformel", "Teiler 1.200"],
        "zt": ["Datum", "Tageberechnung", "act/360"],
        "ztz": ["Dispokredit", "Dispozinsen", "Überziehungszinsen", "Sollzinsen", "Verzugszinsen", "Tagesgeld", "Zinsformel", "Teiler 36.000"],
        "zzz": ["Zinsdivisor", "Dispokredit", "Dispozinsen", "Überziehungszinsen", "Sollzinsen", "Kontoabschluss", "Kaufmännische Zinsformel"],
        "zp": ["Zinssätze", "Effektivzins", "Zinsfuß", "Verzinsung", "Rendite"],
        "zk": ["Startkapital", "Anfangskapital", "Anlagebetrag"],
        "zd": ["Dauer", "Zeitraum", "Anlagedauer"],
        "zz": ["Zinseszinsformel", "Aufzinsen", "Sparen"],
        "r72": ["Regel 72", "Kapital verdoppeln", "Geldentwertung"],
        "akt": ["Börse", "Wertpapiere", "Depot", "Kursgewinn", "Ausschüttung"],
        "anl": ["Wertpapiere", "Rentenpapiere", "Bundesanleihe", "Pfandbrief", "Obligation", "Schuldverschreibung", "Bond", "Rendite"],
        "fx1": ["Wechselkurs", "Währung umrechnen", "Dollar", "Franken", "Pfund", "Devisenkurs"],
        "fx2": ["Wechselkurs", "Währung umrechnen", "Dollar", "Franken", "Pfund", "Devisenkurs"],
        "fx3": ["Wechselkurs", "Ankaufskurs", "Verkaufskurs", "Spread", "Währung"],
        "rate": ["Ratenkredit", "Konsumentenkredit", "Effektivzins", "Finanzierung", "Sparrate"],
        "ann": ["Anuität", "Hypothek", "Immobilienkredit", "Baufinanzierung", "Tilgungsplan"],
        "bel": ["Hypothek", "Immobilienkredit", "Grundschuld", "Hauskauf", "Kreditsicherheit"],
        "fon": ["ETF", "Fonds", "Agio", "Wertpapiere", "Depot", "Fondssparplan", "Ausgabepreis"],
        "abg": ["Kapitalertragsteuer", "KESt", "Solidaritätszuschlag", "Sparerpauschbetrag", "Freibetrag", "Zinsabschlag", "Steuern"],
        "skt": ["Skontoabzug", "Zahlungsziel", "Lieferantenkredit", "Verkäuferkredit", "Effektivzins"],
        "kez": ["EK-Quote", "Rentabilität", "Rendite", "Bilanzanalyse", "Return on Investment", "ROI"],
    ]
    /// Füllwörter in ganzen Fragen („Wie berechne ich den Grundwert?“)
    private static let filler = "wie was viel der die das den dem des ein eine einen ist sind und oder von vom fur mit in im zu zum zur ich man berechne berechnet berechnen berechnung rechne rechnet rechnen formel formeln"

    // MARK: Vergleichen

    // Gerechnet wird mit denselben 16-Bit-Zeichen wie in JavaScript: schnell, und die Fundstellen stimmen überein.
    typealias Units = [UInt16]

    /// ä → a, × → · …: immer ein Zeichen für ein Zeichen, damit die Fundstellen zum Text passen
    private static let same: [UInt16: UInt16] = {
        let pairs: [(String, String)] = [
            ("ä", "a"), ("ö", "o"), ("ü", "u"), ("ß", "s"), ("\u{00A0}", " "), ("\u{202F}", " "), ("\t", " "), ("\n", " "),
            ("−", "-"), ("–", "-"), ("×", "·"), ("*", "·"), ("÷", ":"), ("„", "\""), ("“", "\""), ("”", "\""),
            ("ą", "a"), ("ć", "c"), ("ę", "e"), ("ł", "l"), ("ń", "n"), ("ó", "o"), ("ś", "s"), ("ź", "z"), ("ż", "z"),
        ]
        return Dictionary(uniqueKeysWithValues: pairs.map { ($0.0.utf16.first!, $0.1.utf16.first!) })
    }()

    static func fold(_ s: String) -> Units {
        s.precomposedStringWithCanonicalMapping.lowercased().utf16.map { same[$0] ?? $0 }
    }

    private static func code(_ c: Character) -> UInt16 { c.utf16.first! }
    private static let space = code(" "), dot = code("."), comma = code(","), hyphen = code("-"), times = code("·"), x = code("x")
    private static let e = code("e"), s = code("s"), vowels = Units("aou".utf16), percent = Units("%€".utf16)
    private static let before = Units("\"'(".utf16), after = Units(".,;:!?\"')".utf16)

    private static func digit(_ c: UInt16) -> Bool { c >= 48 && c <= 57 }
    private static func letter(_ c: UInt16) -> Bool { (c >= 97 && c <= 122) || digit(c) }

    /// Steht an Stelle i ein Tausendertrennzeichen? 1.250, englisch 1,250, polnisch 1 250
    private static func grouped(_ t: Units, _ i: Int) -> Bool {
        guard i > 0, i < t.count, t[i] == group, digit(t[i - 1]) else { return false }
        guard t[i] == space else { return true }
        return i + 3 < t.count && digit(t[i + 1]) && digit(t[i + 2]) && digit(t[i + 3]) && !(i + 4 < t.count && digit(t[i + 4]))
    }

    /// Steht word im Text t ab Stelle i? Ergebnis: Ende der Fundstelle. „ae“ und „ss“ gelten auch für ä und ß, 36000 auch für 36.000.
    private static func at(_ t: Units, _ i: Int, _ word: Units) -> Int? {
        var k = i
        for j in word.indices {
            let c = word[j]
            if k > i, digit(c), grouped(t, k) { k += 1 }
            if k < t.count, t[k] == c {
                k += 1
            } else if !(j > 0 && ((c == e && vowels.contains(word[j - 1])) || (c == s && word[j - 1] == s))) {
                return nil
            }
        }
        return k
    }

    private struct Place {
        let from: Int
        let to: Int
        let whole: Bool
    }

    /// Punkt, Komma oder Tausender-Leerzeichen innerhalb einer Zahl
    private static func inNumber(_ t: Units, _ i: Int) -> Bool {
        if i < t.count, t[i] == space { return grouped(t, i) }
        return i > 0 && i + 1 < t.count && (t[i] == dot || t[i] == comma) && digit(t[i - 1]) && digit(t[i + 1])
    }

    /// Alle Fundstellen. Kurze Wörter zählen nur am Wortanfang, Zahlen nur ganz: „5“ steckt weder in 250 noch in 5.000.
    private static func places(_ t: Units, _ word: Units) -> [Place] {
        var out: [Place] = []
        let number = digit(word[0])
        let anywhere = !letter(word[0]) || (!number && word.count > 3)
        var i = 0
        while i < t.count {
            defer { i += 1 }
            let inside = i > 0 && (letter(t[i - 1]) || (number && inNumber(t, i - 1)))
            if inside && !anywhere { continue }
            guard let end = at(t, i, word) else { continue }
            let more = end < t.count && letter(t[end])
            if digit(word[word.count - 1]), (more && digit(t[end])) || inNumber(t, end) { continue }
            out.append(Place(from: i, to: end, whole: !inside && !more))
            i = end - 1
        }
        return out
    }

    /// Suchtext (schon vereinheitlicht) → einzelne Wörter. „19%“ zählt wie „19 %“, „US-Dollar“ wie zwei Wörter, „x“ allein als Malzeichen.
    private static func split(_ typed: Units, _ filler: Set<Units>) -> [Units] {
        var text: Units = []
        for (i, c) in typed.enumerated() {
            let last = i > 0 ? typed[i - 1] : space
            if percent.contains(c), digit(last) { text.append(space) }
            let next = i + 1 < typed.count ? typed[i + 1] : space
            text.append(c == hyphen && letter(last) && letter(next) && !digit(next) ? space : c)
        }
        let all: [Units] = text.split(separator: space).map { part in
            if part.count == 1, part.first == x { return [times] }
            var w = part.drop { before.contains($0) }
            while let c = w.last, after.contains(c) { w = w.dropLast() }
            return w.isEmpty ? Units(part) : Units(w)
        }
        let main = all.filter { !filler.contains($0) }
        return main.isEmpty ? all : main
    }

    // MARK: Suchen

    private struct Passage {
        let kind: SearchHit.Kind
        let text: String
        let t: Units

        init(_ kind: SearchHit.Kind, _ s: String) {
            self.kind = kind
            text = s.replacingOccurrences(of: "**", with: "")
            t = CardSearch.fold(text)
        }
    }

    private struct Topic {
        let id: String
        let desc: String
        let texts: [Passage]
    }

    /// Alle Texte in einer Sprache. Wird bei der ersten Suche angelegt und nach einem Sprachwechsel neu.
    private struct Index {
        let lang: Lang
        let filler: Set<Units>
        var topics: [Topic] = []

        init() {
            lang = I18n.lang
            filler = Set((I18n.dict.filler ?? CardSearch.filler).split(separator: " ").map { Units($0.utf16) })
            let words = I18n.dict.words ?? CardSearch.words
            topics = Curriculum.allSkills.map { s in
                let desc = tr(s.desc)
                var texts = [Passage(.title, tr(s.title)), Passage(.desc, desc)]
                for b in s.card {
                    switch b {
                    case let .p(t): texts.append(Passage(.p, tr(t)))
                    case let .f(t): texts.append(Passage(.f, tr(t)))
                    case let .tip(t): texts.append(Passage(.tip, tr(t)))
                    case let .ex(q, steps): texts += [Passage(.ex, tr(q))] + steps.map { Passage(.step, tr($0)) }
                    case let .table(rows): texts += rows.map { r in Passage(.table, r.map { tr($0) }.joined(separator: ": ")) }
                    }
                }
                texts += (words[s.id] ?? []).map { Passage(.word, $0) }
                texts.append(Passage(.unit, tr("Einheit \(s.unit + 1) · %a", tr(Curriculum.units[s.unit].title))))
                return Topic(id: s.id, desc: desc, texts: texts)
            }
        }
    }

    private static var made: Index?
    /// Tausendertrennzeichen der Sprache, in der zuletzt gesucht wurde
    private static var group = dot

    private static func index() -> Index {
        if let m = made, m.lang == I18n.lang { return m }
        let new = Index()
        made = new
        group = fold(I18n.rules.group).first ?? 0
        return new
    }

    /// Gewicht einer Fundstelle je nach Art des Textes
    private static func weight(_ k: SearchHit.Kind) -> Int {
        switch k {
        case .title: return 10
        case .word: return 8
        case .f, .desc: return 6
        case .ex, .table, .tip, .p: return 3
        case .step, .unit: return 2
        }
    }

    /// Findet sich ein Wort nirgends, fallen hinten Buchstaben weg, bis es passt („Prozentsätze“ → „Prozentsatz“) –
    /// mindestens fünf und drei Fünftel bleiben.
    private static func known(_ word: Units, _ topics: [Topic]) -> Units? {
        var n = word.count
        while n == word.count || (n >= 5 && n * 5 >= word.count * 3) {
            let w = Units(word.prefix(n))
            if topics.contains(where: { x in x.texts.contains { !places($0.t, w).isEmpty } }) { return w }
            n -= 1
        }
        return nil
    }

    private struct Found {
        let topic: Topic
        let count: Int
        let score: Int
        var show: (rank: Int, passage: Passage, places: [[Place]])?
    }

    /// Lernkarten zum Suchtext, die passendste zuerst. Gezeigt werden die Themen, in denen die meisten Wörter vorkommen.
    public static func find(_ query: String) -> [SearchHit] {
        var typed = Units(fold(query).drop { $0 == space }.prefix(60))
        while typed.last == space { typed.removeLast() }
        let index = index()
        let words = split(typed, index.filler).compactMap { known($0, index.topics) }
        guard !words.isEmpty else { return [] }
        let hits = index.topics.map { look(in: $0, words, typed) }
        let most = hits.map(\.count).max() ?? 0
        return hits.enumerated()
            .filter { $0.element.count == most }
            .sorted { $0.element.score != $1.element.score ? $0.element.score > $1.element.score : $0.offset < $1.offset }
            .map { hit($0.element, words) }
    }

    private static func look(in x: Topic, _ words: [Units], _ typed: Units) -> Found {
        var best = words.map { _ in 0 }
        var show: (rank: Int, passage: Passage, places: [[Place]])?
        for p in x.texts {
            let found = words.map { places(p.t, $0) }
            let value = found.map { f in f.isEmpty ? 0 : weight(p.kind) * (f.contains(where: \.whole) ? 5 : 4) }
            for i in best.indices { best[i] = max(best[i], value[i]) }
            let count = value.filter { $0 > 0 }.count
            if count == 0 || p.kind == .title { continue }
            // Am liebsten eine Formel zeigen; Stichwort und Einheit stehen nicht auf der Karte: nur, wenn sonst nichts passt
            let own = p.kind == .word || p.kind == .unit ? 0 : value.reduce(p.kind == .f ? 500 : 0, +)
            let rank = count * 1000 + own
            if show == nil || rank > show!.rank { show = (rank, p, found) }
        }
        // „Fremdwährung in Euro“ ist nicht „Euro in Fremdwährung“: der Reihe nach getippter Titel zuerst
        let start = words.count > 1 && x.texts[0].t.starts(with: typed) ? 100 : 0
        return Found(topic: x, count: best.filter { $0 > 0 }.count, score: best.reduce(start, +), show: show)
    }

    private static func hit(_ h: Found, _ words: [Units]) -> SearchHit {
        let t = h.topic.texts[0]
        let title = pieces(t.text, marks(t.t, words.map { places(t.t, $0) }))
        guard let s = h.show else {
            return SearchHit(id: h.topic.id, kind: .desc, title: title, text: [.init(text: h.topic.desc, hit: false)])
        }
        let full = s.passage.text
        let cut = s.passage.kind == .f ? repeated(t.text, full) : 0
        let found = marks(s.passage.t, s.places).filter { $0.upperBound > cut }.map { max(0, $0.lowerBound - cut) ..< $0.upperBound - cut }
        let text = pieces(String(full.dropFirst(cut)), found)
        let lead = s.passage.kind == .word ? [SearchHit.Piece(text: h.topic.desc + " · ", hit: false)] : []
        return SearchHit(id: h.topic.id, kind: s.passage.kind, title: title, text: lead + text)
    }

    /// Fundstellen aller Wörter der Reihe nach; benachbarte („19“ und „%“) werden eine
    private static func marks(_ t: Units, _ found: [[Place]]) -> [Range<Int>] {
        var out: [Range<Int>] = []
        for p in found.joined().sorted(by: { $0.from != $1.from ? $0.from < $1.from : $0.to < $1.to }) {
            if let last = out.last, p.from <= last.upperBound || (p.from == last.upperBound + 1 && t[last.upperBound] == space) {
                out[out.count - 1] = last.lowerBound ..< max(last.upperBound, p.to)
            } else {
                out.append(p.from ..< p.to)
            }
        }
        return out
    }

    private static let long = 90

    /// Text in Stücke teilen. Lange Texte werden auf die Umgebung der ersten Fundstelle gekürzt.
    private static func pieces(_ text: String, _ marks: [Range<Int>]) -> [SearchHit.Piece] {
        let t = Units(text.utf16)
        let first = marks.first?.lowerBound ?? 0
        var from = 0
        var to = t.count
        if to > long, first > 40 {
            let gap = t[(first - 30) ..< first].firstIndex(of: space)
            from = gap.map { $0 + 1 } ?? first
        }
        if to - from > long {
            to = t[...(from + long)].lastIndex(of: space) ?? 0
            if to <= first { to = from + long }
        }
        var out: [SearchHit.Piece] = from > 0 ? [.init(text: "… ", hit: false)] : []
        func add(_ a: Int, _ b: Int, _ hit: Bool) {
            if a < b { out.append(.init(text: String(decoding: t[a ..< b], as: UTF16.self), hit: hit)) }
        }
        var k = from
        for m in marks {
            if m.lowerBound >= to { break }
            add(k, m.lowerBound, false)
            add(m.lowerBound, min(m.upperBound, to), true)
            k = m.upperBound
        }
        add(k, to, false)
        if to < t.count { out.append(.init(text: " …", hit: false)) }
        return out
    }
}

// MARK: Formelsammlung

/// Unter dem Titel „Grundwert“ genügt „= Prozentwert · 100 : Prozentsatz“: so viele Zeichen der Formel wiederholen den Titel
private func repeated(_ title: String, _ f: String) -> Int { f.hasPrefix(title + " = ") ? title.count + 1 : 0 }

/// Die Formeln einer Einheit
public struct FormulaGroup: Identifiable {
    public struct Topic: Identifiable {
        public let id: String
        public let formulas: [String]
    }

    public let unit: Int
    public let topics: [Topic]
    public var id: Int { unit }

    /// Alle Formeln der Lernkarten nach Einheiten, in der gewählten Sprache. Was keine Formel hat, fehlt.
    public static var all: [FormulaGroup] {
        if let made, made.lang == I18n.lang { return made.list }
        let list = make()
        made = (I18n.lang, list)
        return list
    }

    private static var made: (lang: Lang, list: [FormulaGroup])?

    private static func make() -> [FormulaGroup] { Curriculum.units.compactMap { u in
        let topics: [Topic] = u.skills.compactMap { s in
            let list: [String] = s.card.compactMap { b in
                guard case let .f(t) = b else { return nil }
                let f = tr(t).replacingOccurrences(of: "**", with: "")
                return String(f.dropFirst(repeated(tr(s.title), f)))
            }
            return list.isEmpty ? nil : Topic(id: s.id, formulas: list)
        }
        return topics.isEmpty ? nil : FormulaGroup(unit: u.index, topics: topics)
    } }
}
