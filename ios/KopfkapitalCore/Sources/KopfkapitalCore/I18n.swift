import Foundation

// Sprachen. Gerechnet, gespeichert und abgeglichen wird immer auf Deutsch; übersetzt wird erst beim Anzeigen – mit denselben
// Regeln und Wörterbüchern wie in der Web-App (js/i18n.js, js/lang/). Die JSON-Dateien in Lang/ erzeugt `node tools/ios-lang.mjs`.
//
// Schlüssel im Wörterbuch ist der deutsche Text, in dem jede Zahl (samt €, % oder USD) durch # und jedes Datum durch @ ersetzt
// ist: „In # Monaten fließen #.“ So passt ein Eintrag auf jede Aufgabe dieser Art, auch auf gespeicherte Lektionen.

public enum Lang: String, CaseIterable, Identifiable {
    case de, en, pl

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .de: return "Deutsch"
        case .en: return "English"
        case .pl: return "Polski"
        }
    }

    /// Für Datumsauswahl und andere Bausteine des Systems
    public var locale: Locale {
        switch self {
        case .de: return Locale(identifier: "de_DE")
        case .en: return Locale(identifier: "en_GB")
        case .pl: return Locale(identifier: "pl_PL")
        }
    }

    /// Sprache beim Start. `shown`: in dieser Sprache zeigt iOS die App (Einstellungen des iPhones oder die Wahl im Profil).
    /// `known`: Die Sprache wurde schon einmal festgelegt – dann gilt immer `shown`.
    /// Sonst: Wer schon auf Deutsch lernt (`german`), behält Deutsch; wer eine andere Sprache spricht, bekommt Englisch.
    /// `fix`: Die Wahl weicht von iOS ab und muss dort hinterlegt werden.
    public static func start(shown: String?, spoken: [String], known: Bool, german: Bool) -> (lang: Lang, fix: Bool) {
        func pick(_ s: String) -> Lang? { Lang(rawValue: String(s.prefix(2)).lowercased()) }
        let now = shown.flatMap(pick)
        if known { return (now ?? .de, false) }
        let want: Lang = german ? .de : spoken.contains { pick($0) != nil } ? now ?? .en : .en
        return (want, want != now)
    }
}

/// Eigenheiten einer Sprache
struct LangRules {
    let group: String
    let comma: String
    let weekdays: [String]
    /// Zwei Buchstaben, für den engen Lernkalender
    let days: [String]
    let months: [String]
    let monthsShort: [String]
    let dayMonth: (Int, Int) -> String
    let dayYear: (Int, Int, Int) -> String
    let long: (Int, Int, Int) -> String
    /// Aussprache der Rechenzeichen (VoiceOver)
    let spoken: [(String, String)]
    /// Welche Form passt zur Zahl? (Zahl, Anzahl der Formen)
    let form: (Double, Int) -> Int
    /// Rechenzeichen einer reinen Rechnung
    let math: (String) -> String
    /// Letzter Schliff am fertigen Text
    let polish: (String) -> String

    static let of: [Lang: LangRules] = [.de: de, .en: en, .pl: pl]

    static let de = LangRules(
        group: ".", comma: ",",
        weekdays: ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"],
        days: ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"],
        months: Day.months,
        monthsShort: Day.monthsShort,
        dayMonth: { d, m in "\(d).\(m)." },
        dayYear: { d, m, y in "\(d).\(m).\(y)" },
        long: { d, m, y in "\(d). \(Day.months[m - 1]) \(y)" },
        spoken: [(" · ", " mal "), (" : ", " geteilt durch "), (" − ", " minus "), (" ≈ ", " ungefähr "), (" → ", ", also "),
                 ("ⁿ", " hoch n"), ("₁", " 1"), ("₂", " 2")],
        form: { n, _ in n == 1 ? 0 : 1 },
        math: { $0 },
        polish: { $0 }
    )

    private static let enMonths = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    static let en = LangRules(
        group: ",", comma: ".",
        weekdays: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"],
        days: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"],
        months: enMonths,
        monthsShort: enMonths.map { String($0.prefix(3)) },
        dayMonth: { d, m in "\(d)\(NB)\(enMonths[m - 1].prefix(3))" },
        dayYear: { d, m, y in "\(d)\(NB)\(enMonths[m - 1].prefix(3))\(NB)\(y)" },
        long: { d, m, y in "\(d) \(enMonths[m - 1]) \(y)" },
        spoken: [(" × ", " times "), (" ÷ ", " divided by "), (" − ", " minus "), (" ≈ ", " approximately "), (" → ", ", so "),
                 ("ⁿ", " to the power of n"), ("₁", " 1"), ("₂", " 2")],
        form: { n, _ in n == 1 ? 0 : 1 },
        math: { s in
            guard s.contains("·") || s.contains(":") else { return s }
            return s.replacingOccurrences(of: " · ", with: " × ").replacingOccurrences(of: " : ", with: " ÷ ")
                .swap(startTimes, "$1× ").swap(startBy, "$1÷ ")
        },
        // 1.234,50 € → €1,234.50 und 12 % → 12%
        polish: { s in
            var t = s
            if t.contains("€") { t = t.swap(euro, "€$1") }
            if t.contains(" %") { t = t.swap(percent, "$1%") }
            if t.contains(" ct") { t = t.swap(cent, "$1c") }
            return t
        }
    )

    private static let plMonths = ["styczeń", "luty", "marzec", "kwiecień", "maj", "czerwiec", "lipiec", "sierpień", "wrzesień", "październik", "listopad", "grudzień"]
    private static let plOf = ["stycznia", "lutego", "marca", "kwietnia", "maja", "czerwca", "lipca", "sierpnia", "września", "października", "listopada", "grudnia"]
    static let pl = LangRules(
        group: NB, comma: ",",
        weekdays: ["nd.", "pon.", "wt.", "śr.", "czw.", "pt.", "sob."],
        days: ["nd", "pn", "wt", "śr", "cz", "pt", "so"],
        months: plMonths,
        monthsShort: ["sty", "lut", "mar", "kwi", "maj", "cze", "lip", "sie", "wrz", "paź", "lis", "gru"],
        dayMonth: { d, m in "\(d).\(m < 10 ? "0" : "")\(m)" },
        dayYear: { d, m, y in "\(d).\(m < 10 ? "0" : "")\(m).\(y)" },
        long: { d, m, y in "\(d) \(plOf[m - 1]) \(y)" },
        spoken: [(" · ", " razy "), (" : ", " podzielić przez "), (" − ", " minus "), (" ≈ ", " około "), (" → ", ", więc "),
                 ("ⁿ", " do potęgi n"), ("₁", " 1"), ("₂", " 2")],
        // 1 dzień, 2 dni, 5 dni, 22 dni; 2,5 dnia (vierte Form, sonst wie die dritte)
        form: { n, count in
            guard isInt(n) else { return n.isNaN || count <= 3 ? 2 : 3 }
            if n == 1 { return 0 }
            let ten = n % 10
            let hundred = n % 100
            return ten >= 2 && ten <= 4 && !(hundred >= 12 && hundred <= 14) ? 1 : 2
        },
        math: { $0 },
        // 12 % → 12%; „ze 120 €“, aber „z 20 €“; kurze Wörter („w“, „z“, „i“) bleiben nicht allein am Zeilenende stehen
        polish: { s in
            var t = s
            if t.contains(" %") { t = t.swap(percent, "$1%") }
            return t.swap(ze, "$1$2e").swap(shortWord, "$1$2\(NB)")
        }
    )

    private static let startTimes = regex("(^|\\()· ")
    private static let startBy = regex("(^|\\(): ")
    private static let euro = regex("(\\d(?:[\\d.,]*\\d)?|…) ?€")
    private static let percent = regex("(\\d|…) %")
    private static let cent = regex("(\\d) ct(?![a-z])")
    private static let ze = regex("(^|[ \\u00a0(„])([zZ])(?=[ \\u00a0]1\\d\\d(?!\\d))")
    private static let shortWord = regex("(^|[ („])([aiouwzAIOUWZ]) (?=\\S)")
}

private func regex(_ p: String) -> NSRegularExpression {
    // Die Muster stehen fest und werden von den Tests alle benutzt
    // swiftlint:disable:next force_try
    try! NSRegularExpression(pattern: p)
}

private extension String {
    func swap(_ r: NSRegularExpression, _ to: String) -> String {
        r.stringByReplacingMatches(in: self, range: NSRange(startIndex..., in: self), withTemplate: to)
    }
}

/// Die aktuelle Sprache und ihr Wörterbuch
public enum I18n {
    struct Dictionary: Decodable {
        var text: [String: String] = [:]
        /// Zusätzliche Suchwörter je Thema
        var words: [String: [String]]?
        /// Füllwörter in ganzen Fragen
        var filler: String?
        /// Zeichen der Themen auf dem Lernpfad
        var symbols: [String: String]?
    }

    public private(set) static var lang = Lang.de
    static var rules = LangRules.de
    static var dict = Dictionary()
    /// Texte ohne Übersetzung (für die Tests); angezeigt wird dann der deutsche Text
    public private(set) static var missing: Set<String> = []
    private static var cache: [String: String] = [:]
    /// Erinnerungen und Schnellstart fragen auch außerhalb des Hauptthreads
    private static let lock = NSLock()

    /// Sprache wechseln. Ist das Wörterbuch nicht lesbar, bleibt es bei Deutsch.
    public static func use(_ l: Lang) {
        let d: Dictionary? = l == .de ? Dictionary() : read(l)
        set(d == nil ? .de : l, d ?? Dictionary())
    }

    static func set(_ l: Lang, _ d: Dictionary) {
        lock.lock()
        defer { lock.unlock() }
        lang = l
        rules = LangRules.of[l] ?? .de
        dict = d
        cache = [:]
        missing = []
    }

    static func read(_ l: Lang) -> Dictionary? {
        guard let url = Bundle.module.url(forResource: l.rawValue, withExtension: "json", subdirectory: "Lang"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Dictionary.self, from: data)
    }

    /// Zeichen eines Themas („G?“ → „B?“)
    public static func symbol(_ s: String) -> String { dict.symbols?[s] ?? s }

    static func translate(_ s: String) -> String {
        guard lang != .de, !s.isEmpty else { return s }
        lock.lock()
        defer { lock.unlock() }
        return look(s)
    }

    private static func look(_ s: String) -> String {
        if let done = cache[s] { return done }
        let out: String
        if let t = find(s) { out = t } else {
            missing.insert(split(s).key)
            out = s
        }
        if cache.count > 3000 { cache = [:] }
        cache[s] = out
        return out
    }

    /// Anfänge, hinter denen ein eigener Text folgt
    private static let leads = ["Antwort: ", "Stimmt nicht – richtig ist "]

    private static func find(_ s: String) -> String? {
        for gaps in s.contains("…") ? [false, true] : [false] {
            let (key, slots) = split(s, gaps: gaps)
            if let t = dict.text[key] { return fill(t, slots) }
        }
        if isMath(split(s, gaps: true).key) { return tidy(replaceTokens(rules.math(plain(s)))) }
        for a in leads where s.hasPrefix(a) {
            if let t = dict.text[a + "%a"] { return t.replacingOccurrences(of: "%a", with: look(String(s.dropFirst(a.count)))) }
        }
        return nil
    }

    // MARK: Zerlegen

    private static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
    }

    /// „1 Monat“ und „3 Monate“ teilen sich einen Eintrag, in Tipps auch „… Monat“
    private static let one: [([Unicode.Scalar], [Unicode.Scalar])] = [
        (" Monat", " Monate"), (" Tag", " Tage"), (" Jahr", " Jahre"), (" Rate", " Raten"), (" Teil", " Teile"),
        (" Prozentpunkt", " Prozentpunkte"),
    ].map { (Array($0.0.unicodeScalars), Array($0.1.unicodeScalars)) }

    /// Währungen der Aufgaben
    private static let codes = ["USD", "CHF", "GBP", "SEK", "DKK", "NOK", "PLN", "CZK", "JPY"].map { Array($0.unicodeScalars) }
    private static let same: Set<String> = ["USD", "CHF", "GBP", "SEK", "DKK", "NOK", "PLN", "CZK", "JPY", "XP", "ct"]

    private static func digit(_ c: Unicode.Scalar) -> Bool { c.value >= 48 && c.value <= 57 }
    private static func letter(_ c: Unicode.Scalar) -> Bool {
        (c.value >= 65 && c.value <= 90) || (c.value >= 97 && c.value <= 122) || "ÄÖÜäöüß".unicodeScalars.contains(c)
    }

    private static func starts(_ t: [Unicode.Scalar], _ i: Int, _ w: [Unicode.Scalar]) -> Bool {
        guard i + w.count <= t.count else { return false }
        for k in w.indices where t[i + k] != w[k] { return false }
        return true
    }

    private static func many(_ t: [Unicode.Scalar], _ gaps: Bool) -> [Unicode.Scalar] {
        var out: [Unicode.Scalar] = []
        out.reserveCapacity(t.count + 4)
        var i = 0
        while i < t.count {
            out.append(t[i])
            let single = t[i] == "1" ? i == 0 || !(digit(t[i - 1]) || t[i - 1] == "." || t[i - 1] == ",") : gaps && t[i] == "…"
            i += 1
            if single, i < t.count, t[i] == " ",
               let (o, m) = one.first(where: { starts(t, i, $0.0) && (i + $0.0.count == t.count || !letter(t[i + $0.0.count])) })
            {
                out += m
                i += o.count
            }
        }
        return out
    }

    /// Ende einer Zahl oder eines Datums ab Stelle i (samt €, % oder Währung), sonst nil
    private static func token(_ t: [Unicode.Scalar], _ i: Int, gaps: Bool) -> Int? {
        var k = i
        if gaps, t[i] == "…" { k += 1 } else {
            guard digit(t[i]) else { return nil }
            func at(_ n: Int) -> Unicode.Scalar? { n < t.count ? t[n] : nil }
            func isDigit(_ n: Int) -> Bool { at(n).map(digit) ?? false }
            if isDigit(i + 1), at(i + 2) == ".", isDigit(i + 3), isDigit(i + 4), at(i + 5) == ".", !isDigit(i + 6) { return i + 6 }
            while isDigit(k) { k += 1 }
            while at(k) == ".", isDigit(k + 1), isDigit(k + 2), isDigit(k + 3), !isDigit(k + 4) { k += 4 }
            if at(k) == ",", isDigit(k + 1) {
                k += 1
                while isDigit(k) { k += 1 }
            }
        }
        if k + 1 < t.count, t[k] == " " {
            if t[k + 1] == "€" || t[k + 1] == "%" { return k + 2 }
            if codes.contains(where: { starts(t, k + 1, $0) }), k + 4 == t.count || !letter(t[k + 4]) { return k + 4 }
        }
        return k
    }

    private static func isDate(_ x: String) -> Bool { x.count == 6 && x.hasSuffix(".") && x.dropFirst(2).hasPrefix(".") }

    /// Deutscher Text → Schlüssel und Zahlen
    static func split(_ s: String, gaps: Bool = false) -> (key: String, slots: [String]) {
        let t = many(Array(plain(s).unicodeScalars), gaps)
        var key = String.UnicodeScalarView()
        var slots: [String] = []
        var i = 0
        while i < t.count {
            guard let end = token(t, i, gaps: gaps) else {
                key.append(t[i])
                i += 1
                continue
            }
            let x = string(t[i ..< end])
            slots.append(x)
            key.append(isDate(x) ? "@" : "#")
            i = end
        }
        return (String(key), slots)
    }

    private static func string(_ t: ArraySlice<Unicode.Scalar>) -> String {
        var v = String.UnicodeScalarView()
        v.append(contentsOf: t)
        return String(v)
    }

    /// Alle Zahlen und Daten in der Schreibweise der Sprache
    private static func replaceTokens(_ s: String) -> String {
        let t = Array(s.unicodeScalars)
        var out = ""
        var i = 0
        while i < t.count {
            if let end = token(t, i, gaps: true) {
                out += show(string(t[i ..< end]))
                i = end
            } else {
                out.unicodeScalars.append(t[i])
                i += 1
            }
        }
        return out
    }

    /// Reine Rechnung: nichts zu übersetzen, nur Zahlen und Rechenzeichen anders zu schreiben
    static func isMath(_ key: String) -> Bool {
        let t = Array(key.unicodeScalars)
        var i = 0
        while i < t.count {
            if t[i] == "%", i + 1 < t.count, t[i + 1].value >= 97, t[i + 1].value <= 100 {
                i += 2
                continue
            }
            guard letter(t[i]) else {
                i += 1
                continue
            }
            var k = i
            while k < t.count, letter(t[k]) { k += 1 }
            if !same.contains(string(t[i ..< k])) { return false }
            i = k
        }
        return true
    }

    // MARK: Zusammensetzen

    /// Zahl in der Schreibweise der Sprache
    static func show(_ x: String) -> String {
        if isDate(x), let d = Int(x.prefix(2)), let m = Int(x.dropFirst(3).prefix(2)), m >= 1, m <= 12 { return rules.dayMonth(d, m) }
        guard x.contains(".") || x.contains(",") else { return x }
        return x.map { $0 == "." ? rules.group : $0 == "," ? rules.comma : String($0) }.joined()
    }

    private static func value(_ x: String) -> Double {
        let v = Double(x.filter { ("0" ... "9").contains($0) || $0 == "," }.replacingOccurrences(of: ",", with: ".")) ?? .nan
        return v == 0 ? .nan : v
    }

    /// Zwischen Zahl und Wort ein geschütztes Leerzeichen
    private static func tidy(_ s: String) -> String {
        var t = Array(rules.polish(s).unicodeScalars)
        if t.count > 2 {
            for i in 1 ..< t.count - 1 where t[i] == " " && digit(t[i - 1]) && (t[i + 1] == "€" || t[i + 1].properties.isAlphabetic) { t[i] = "\u{00A0}" }
        }
        return string(t[...])
    }

    /// Übersetzung mit Platzhaltern + Zahlen → fertiger Text: {1} ist die erste Zahl, {1:Tag|Tage} die Form passend zu ihr
    static func fill(_ pattern: String, _ slots: [String]) -> String {
        guard pattern.contains("{") else { return tidy(pattern) }
        var out = ""
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "{") {
            out += rest[..<open]
            guard let close = rest[open...].firstIndex(of: "}") else { break }
            let inner = rest[rest.index(after: open) ..< close]
            let parts = inner.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            if let k = Int(parts[0]), k >= 1, k <= slots.count {
                if parts.count == 1 { out += show(slots[k - 1]) } else {
                    let forms = parts[1].split(separator: "|", omittingEmptySubsequences: false)
                    out += forms[min(rules.form(value(slots[k - 1]), forms.count), forms.count - 1)]
                }
            } else { out += rest[open ... close] }
            rest = rest[rest.index(after: close)...]
        }
        return tidy(out + rest)
    }
}

// MARK: Für die Oberfläche

/// Deutschen Text in der gewählten Sprache zeigen. Zahlen in `tr("…\(n)…")` stehen immer deutsch (`fmt`), %a, %b … stehen für `words`:
/// schon übersetzte Namen, Daten und Ähnliches.
public func tr(_ s: String, _ words: String...) -> String {
    let t = I18n.translate(s)
    guard !words.isEmpty else { return t }
    // In einem Durchgang ersetzen: Ein eingesetztes Wort darf selbst ein %-Zeichen enthalten
    var out = ""
    var rest = Substring(t)
    while let p = rest.firstIndex(of: "%") {
        let n = rest.index(after: p)
        if n < rest.endIndex, let k = "abcd".firstIndex(of: rest[n]).map({ "abcd".distance(from: "abcd".startIndex, to: $0) }), k < words.count {
            out += rest[..<p] + words[k]
            rest = rest[rest.index(after: n)...]
        } else {
            out += rest[...p]
            rest = rest[n...]
        }
    }
    return out + rest
}

/// Markiert einen deutschen Text, der erst beim Anzeigen mit `tr` übersetzt wird (für `tools/ios-lang.mjs`)
public func de(_ s: String) -> String { s }

/// Deutsch: „1 Tag“ / „3 Tage“ – zum Einsetzen in `tr("…\(plural(n, "Tag", "Tage"))…")`
public func plural(_ n: Int, _ one: String, _ many: String) -> String { "\(fmt(Double(n)))\(NB)\(n == 1 ? one : many)" }

/// „1 Tag“ / „3 Tage“ in der gewählten Sprache
public func counted(_ n: Int, _ one: String, _ many: String) -> String { tr(plural(n, one, many)) }

/// Zahl in der gewählten Sprache (nicht innerhalb von `tr`)
public func num(_ n: Int) -> String { tr(fmt(Double(n))) }
public func num(_ x: Double) -> String { tr(fmt(x)) }

/// Getippte Ziffern („1250,5“) mit den Trennzeichen der Sprache
public func typing(_ s: String) -> String { I18n.lang == .de ? fmtTyping(s) : I18n.show(fmtTyping(s)) }

/// Komma-Taste: „,“ oder „.“
public var decimalSign: String { I18n.rules.comma }

extension Day {
    /// Kurzer Name des Wochentags, an dem `s` liegt
    public static func name(_ s: String) -> String { I18n.rules.weekdays[weekday(s)] }
    /// Zwei Buchstaben, für den engen Lernkalender
    public static func initials(_ s: String) -> String { I18n.rules.days[weekday(s)] }
    /// Uhrzeit: "14:05 Uhr", in den anderen Sprachen "14:05"
    public static func clock(_ hour: Int, _ minute: Int) -> String {
        String(format: "%02d:%02d", hour, minute) + (I18n.lang == .de ? " Uhr" : "")
    }
    /// Kurzer Name eines Monats (1–12)
    public static func monthName(_ m: Int) -> String { I18n.rules.monthsShort[max(1, min(12, m)) - 1] }
}

/// Rechenzeichen für VoiceOver aussprechbar machen („·“ → „mal“, „:“ → „geteilt durch“ …), **fett** entfernen
public func spoken(_ s: String) -> String {
    var t = " " + s.replacingOccurrences(of: "**", with: "") + " "
    for (a, b) in I18n.rules.spoken { t = t.replacingOccurrences(of: a, with: b) }
    return t.trimmingCharacters(in: .whitespaces)
}
