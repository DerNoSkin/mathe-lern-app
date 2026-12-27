import Foundation
import XCTest
@testable import KopfkapitalCore

// Fachliche Regeln für Aufgaben, Lösungswege und Lernkarten, über viele Zufallsaufgaben geprüft.

final class ContentTests: XCTestCase {
    private struct Sample {
        let id: String
        let lv: Int
        let raw: Raw
        /// Alle Texte der Aufgabe, wie sie auf dem Bildschirm stehen.
        var texts: [String] { [raw.q, raw.story, raw.label].compactMap { $0 } + raw.steps + (raw.options ?? []) }
    }

    private static let rounds = 150

    private static let samples: [Sample] = {
        var out: [Sample] = []
        for skill in Curriculum.allSkills {
            for lv in 1 ... Curriculum.levels {
                for seed in 1 ... rounds {
                    Rand.setSeed(seed * 97 + lv)
                    out.append(Sample(id: skill.id, lv: lv, raw: skill.generate(lv)))
                }
            }
        }
        Rand.setSeed(nil)
        return out
    }()

    private static let cardTexts: [(id: String, text: String)] = Curriculum.allSkills.flatMap { s in
        s.card.flatMap { block -> [String] in
            switch block {
            case let .p(t), let .f(t), let .tip(t): return [t]
            case let .ex(t, steps): return [t] + steps
            case let .table(rows): return rows.flatMap { $0 }
            }
        }.map { (s.id, $0) }
    }

    override func tearDown() { Rand.setSeed(nil) }

    private func matches(_ pattern: String, _ s: String) -> Bool { s.range(of: pattern, options: .regularExpression) != nil }

    /// Höchstens fünf Beispiele melden, sonst wird die Ausgabe unlesbar.
    private func report(_ found: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(found.isEmpty, "\(found.count) Stellen, z. B.:\n" + found.prefix(5).joined(separator: "\n"), file: file, line: line)
    }

    /// „5 €“, „3 %“ und „12 Monate“ dürfen am Zeilenende nicht auseinanderbrechen.
    func testNumberAndUnitStayTogether() {
        let pattern = "[0-9] (%|€|ct\\b|[A-ZÄÖÜ])|p\\. a\\."
        report(Self.samples.flatMap { s in s.texts.filter { matches(pattern, $0) }.map { "\(s.id)\(s.lv): \($0)" } })
        report(Self.cardTexts.filter { matches(pattern, $0.text) }.map { "Karte \($0.id): \($0.text)" })
    }

    /// „1 Monat“, nicht „1 Monate“.
    func testSingularAfterOne() {
        let pattern = "(?<![0-9.,/])1[ \u{A0}](Monaten?|Tagen?|Jahren?|Raten|Teilen?|Prozentpunkten?|Aktien|Konten)\\b"
        report(Self.samples.flatMap { s in s.texts.filter { matches(pattern, $0) }.map { "\(s.id)\(s.lv): \($0)" } })
        report(Self.cardTexts.filter { matches(pattern, $0.text) }.map { "Karte \($0.id): \($0.text)" })
    }

    /// Jede Gleichung im Lösungsweg und auf den Karten stimmt; gerundet wird nur mit „≈“.
    func testEveryEquationIsExact() {
        var checked = 0
        var wrong: [String] = []
        for s in Self.samples {
            for step in s.raw.steps {
                let (n, ok) = Equation.check(step)
                checked += n
                if !ok { wrong.append("\(s.id)\(s.lv): \(step)") }
            }
        }
        for c in Self.cardTexts {
            let (n, ok) = Equation.check(c.text)
            checked += n
            if !ok { wrong.append("Karte \(c.id): \(c.text)") }
        }
        report(wrong)
        XCTAssertGreaterThan(checked, 20_000, "Die Prüfung erkennt kaum noch Gleichungen")
    }

    /// Der Prüfer selbst muss Fehler finden, sonst sagt der Test oben nichts aus.
    func testEquationCheckFindsMistakes() {
        XCTAssertFalse(Equation.check("36 · 716,67 € = 25.800 €").ok)
        XCTAssertFalse(Equation.check("Zinsen: 12 · 5 € + 3 € = 64 €").ok)
        XCTAssertFalse(Equation.check("1 % = 1 € : 8 = 0,13 €").ok)
        XCTAssertTrue(Equation.check("4/5 = 80/100 = 80 %").ok)
        XCTAssertTrue(Equation.check("Gesamt: 1.200 € + 60,50 € = 1.260,50 €").ok)
        XCTAssertEqual(Equation.check("24 · 550 € = 13.200 €").count, 1)
    }

    /// Falschantworten, die man ohne Rechnen ausschließt: 0, negative Werte, mehr als das Ganze.
    func testWrongAnswersArePossible() {
        // Themen, bei denen nach einem Anteil am Ganzen gefragt wird
        let shares: Set<String> = ["frac", "ps", "bel"]
        report(Self.samples.compactMap { s in
            guard let a = s.raw.a, a > 0, let wrong = s.raw.wrong else { return nil }
            let max: Double = s.raw.unit == "%" && a <= 100 && shares.contains(s.id) ? 100 : .infinity
            return wrong.allSatisfy { $0 > 0 && $0 <= max } ? nil : "\(s.id)\(s.lv): \(s.raw.story ?? "") \(s.raw.q) → \(a), falsch: \(wrong)"
        })
    }

    /// Wer ein Thema wiederholt, soll nicht dauernd dieselbe Aufgabe sehen.
    func testEnoughDifferentQuestions() {
        var seen: [String: Set<String>] = [:]
        for s in Self.samples { seen["\(s.id)\(s.lv)", default: []].insert((s.raw.story ?? "") + s.raw.q) }
        XCTAssertEqual(seen.count, Curriculum.allSkills.count * Curriculum.levels)
        report(seen.filter { $0.value.count < 10 }.map { "\($0.key): nur \($0.value.count) verschiedene Aufgaben" }.sorted())
    }
}

/// Rechnet Gleichungen wie „24 · 550 € = 13.200 €“ nach. Texte ohne Rechenzeichen („3 Monate = 1/4 Jahr“) werden übersprungen.
enum Equation {
    private static let num = "[0-9]+(?:\\.[0-9]+)?"
    private static let expr = "\(num)(?:(?: [·:+−] |/)\(num))*"

    static func check(_ text: String) -> (count: Int, ok: Bool) {
        let parts = text.replacingOccurrences(of: "\u{A0}", with: " ").components(separatedBy: " = ")
        var n = 0
        for (l, r) in zip(parts, parts.dropFirst()) {
            let left = plain(l), right = plain(r)
            guard let lr = left.range(of: "\(expr)$", options: .regularExpression), let rr = right.range(of: "^−?\(expr)", options: .regularExpression) else { continue }
            let le = String(left[lr])
            // Nur echte Rechnungen, und nur wenn links nichts abgeschnitten ist („: 100 =“, „(5 + 3) · 2“)
            guard le.range(of: "[·:+−/]", options: .regularExpression) != nil,
                  l.range(of: "/[0-9]+ Jahr$", options: .regularExpression) == nil, // „1/4 Jahr = 3 Monate“ rechnet Einheiten um
                  left[..<lr.lowerBound].range(of: "(^| )[·:+−≈] $|[(/−0-9.,)]$", options: .regularExpression) == nil else { continue }
            let a = value(le), b = value(String(right[rr]))
            n += 1
            // „4/5 = 80 %“: links Bruch, rechts Prozent
            let percent = l.contains("%") || r.contains("%")
            if abs(a - b) > 1e-6, !(percent && (abs(a * 100 - b) < 1e-6 || abs(a - b * 100) < 1e-6)) { return (n, false) }
        }
        return (n, true)
    }

    /// Einheiten nach Zahlen, Tausenderpunkte und Dezimalkommas entfernen.
    private static func plain(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "(?<=[0-9])\\.(?=[0-9]{3})", with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: "(?<=[0-9]),(?=[0-9])", with: ".", options: .regularExpression)
        return t.replacingOccurrences(of: "(?<=[0-9]) (?:€|%|ct\\b|[A-ZÄÖÜ][A-Za-zÄÖÜäöüß-]*)", with: "", options: .regularExpression)
    }

    /// Wert eines Ausdrucks aus + − · : / (Punkt vor Strich).
    private static func value(_ s: String) -> Double {
        var t = s.replacingOccurrences(of: "/", with: " : ")
        let negative = t.hasPrefix("−")
        if negative { t.removeFirst() }
        var sum = 0.0, sign = negative ? -1.0 : 1.0, product = 1.0, op = "·"
        for token in t.split(separator: " ") {
            if let x = Double(token) {
                product = op == ":" ? product / x : product * x
            } else if token == "+" || token == "−" {
                sum += sign * product
                sign = token == "+" ? 1 : -1
                product = 1
                op = "·"
            } else {
                op = String(token)
            }
        }
        return sum + sign * product
    }
}
