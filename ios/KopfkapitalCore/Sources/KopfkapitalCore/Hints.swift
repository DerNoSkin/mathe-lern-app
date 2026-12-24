import Foundation

// Tipps: der Lösungsweg Schritt für Schritt, aber nie das Ergebnis. Im Schritt, in dem es zum ersten Mal steht, steht
// stattdessen „…“; danach kommt nichts mehr. Dieselben Regeln wie in der Web-App (js/hints.js).

extension Question {
    /// Schritte, die sich vor dem Antworten zeigen lassen (leer: Es gibt keinen, der weiterhilft)
    public var hints: [String] {
        let res = result
        let goal = Self.isNumber(res) ? Self.numbers(res).first : nil
        let text = "\(story) \(prompt)"
        // Bei „28 : 4 = 7 – stimmt das?“ gehört die Behauptung nicht zu den gegebenen Zahlen
        let task = Self.numbers(type == .tf && claim == nil ? text.components(separatedBy: " = ")[0] : text)
        var out: [String] = []
        for s in steps {
            // Ergebnis in Worten oder als Bruch („Briefkurs“, „2/5“)
            if !res.isEmpty, goal == nil, s.contains(res) { return out }
            let hits = goal.map { Self.reveals(s, $0, task) } ?? []
            if hits.isEmpty {
                out.append(s)
                continue
            }
            var masked = Array(s)
            for n in hits.reversed() { masked.replaceSubrange(n.at ..< n.to, with: ["…"]) }
            let line = String(masked)
            // „6 · 8 = …“ steht schon in der Aufgabe, „= … %“ sagt gar nichts
            let known = " \(line)".components(separatedBy: " = …")[0].trimmingCharacters(in: .whitespaces)
            if !known.isEmpty, !text.contains(known) { out.append(line) }
            return out
        }
        // Das Ergebnis war nicht zu erkennen: Der letzte Schritt könnte es verraten, ohne bekanntes Ergebnis jeder weitere
        return Array(out.prefix(max(0, min(out.count - 1, res.isEmpty ? 1 : out.count))))
    }

    /// Das richtige Ergebnis, wie es in den Schritten steht (leer: unbekannt)
    private var result: String {
        guard type == .tf else { return answerText }
        let parts: [String]
        if correctBool != true { parts = answerText.components(separatedBy: "richtig ist ") }
        else if let claim { return claim.replacingOccurrences(of: "Antwort: ", with: "") }
        // Beim Plausibilitätscheck (kein expr) unbekannt wie bei „Stimmt nicht“: Sonst verriete die Zahl der Tipps die Antwort
        else { parts = expr ? prompt.components(separatedBy: " = ") : [] }
        return parts.count > 1 ? parts[1] : ""
    }

    /// Eine Zahl im Text: Stelle, Wert und Einheit (nur % und €)
    private struct Number {
        let at: Int
        let to: Int
        let v: Double
        let u: Character?
        /// Zähler eines Hundertstel-Bruchs
        let of100: Bool
    }

    /// Alle Zahlen eines Textes außer Brüchen („1/6 Jahr“) und Ordnungszahlen („der 31. zählt“). Hundertstel zählen als
    /// Prozent: „8/100“ verrät 8 %.
    private static func numbers(_ text: String) -> [Number] {
        let s = Array(text)
        func digit(_ i: Int) -> Bool { i < s.count && ("0" ... "9").contains(s[i]) }
        var out: [Number] = []
        var i = 0
        while i < s.count {
            guard digit(i) else {
                i += 1
                continue
            }
            let at = i
            while digit(i) { i += 1 }
            while i < s.count, s[i] == ".", digit(i + 1), digit(i + 2), digit(i + 3) { i += 4 }
            if i < s.count, s[i] == ",", digit(i + 1) {
                i += 1
                while digit(i) { i += 1 }
            }
            let of100 = s.count >= i + 4 && String(s[i ..< i + 4]) == "/100" && !digit(i + 4)
            let ordinal = i < s.count && s[i] == "." && (i + 1 == s.count || s[i + 1].isWhitespace)
            if (at > 0 && s[at - 1] == "/") || (i < s.count && s[i] == "/" && !of100) || ordinal { continue }
            let raw = String(s[at ..< i]).replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            let k = i < s.count && s[i].isWhitespace ? i + 1 : i
            let u: Character? = of100 ? "%" : k < s.count && (s[k] == "%" || s[k] == "€") ? s[k] : nil
            out.append(Number(at: at, to: i, v: Double(raw) ?? 0, u: u, of100: of100))
        }
        return out
    }

    /// Besteht der Text aus einer einzigen Zahl, höchstens mit Einheit? („≈ 12 Jahre“)
    private static func isNumber(_ text: String) -> Bool {
        text.range(of: "^[≈−]?\\s?[0-9][0-9.,]*(\\s[^0-9]+)?$", options: .regularExpression) != nil
    }

    /// Welche Zahlen des Schritts das Ergebnis verraten
    private static func reveals(_ s: String, _ goal: Number, _ task: [Number]) -> [Number] {
        let all = numbers(s)
        let hits = all.filter { $0.v == goal.v && ($0.u == nil || $0.u == goal.u) }
        guard let eq = Array(s).lastIndex(of: "=") else { return hits }
        let right = hits.filter { $0.at > eq || $0.of100 }
        if !right.isEmpty { return right }
        // Links vom Gleichheitszeichen nur bei einer Umkehraufgabe: „6 · 3 = 18“ für 18 : 6, nicht „6 · 5 = 30“ als Zwischenschritt
        let given = task.filter { $0.v == goal.v }.count
        let known = all.contains { g in g.at > eq && task.contains { $0.v == g.v } }
        return hits.count > given && known ? Array(hits.suffix(1)) : []
    }
}
