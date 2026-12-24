import Foundation

// Einheit 10: Devisen (Port von u10-devisen.js)

enum U10 {
    /// Kurse mit zwei Nachkommastellen anzeigen (1,10 statt 1,1).
    static func rf(_ r: Double) -> String { isInt(r) ? fmt(r) : fmt(r, 2) }

    // Beispielkurse (Mengennotierung: 1 € = x Fremdwährung), Reihenfolge wie im JS-Objekt
    static let CUR: [(c: String, n: String, r: [[Double]])] = [
        ("USD", "US-Dollar", [[1.1, 1.2, 1.25], [1.08, 1.15, 1.05], [1.12, 1.15, 1.08]]),
        ("CHF", "Schweizer Franken", [[0.9], [0.95], [0.96, 0.94]]),
        ("GBP", "Britische Pfund", [[0.8], [0.85], [0.88, 0.84]]),
        ("JPY", "Yen", [[], [160, 150], [160, 165, 155]]),
        ("SEK", "Schwedische Kronen", [[], [11], [11.2, 11.5]]),
        ("CZK", "Tschechische Kronen", [[], [25], [24.5, 25.5]]),
        ("NOK", "Norwegische Kronen", [[], [], [11.5, 12]]),
        ("PLN", "Złoty", [[], [], [4.3, 4.25]]),
        ("DKK", "Dänische Kronen", [[], [], [7.5]]),
    ]

    static func name(_ c: String) -> String { CUR.first { $0.c == c }!.n }

    static func pickRate(_ lv: Int) -> (String, Double) {
        var options: [(String, Double)] = []
        for v in CUR { for r in v.r[lv - 1] { options.append((v.c, r)) } }
        return pick(options)
    }

    /// Kurs in Stellenwerte zerlegen: 1,15 → 1 + 0,1 + 0,05; 155 → 100 + 50 + 5 (0,25 bleibt zusammen).
    static func rateParts(_ rate: Double) -> [Double] {
        var P: [Double] = []
        var rest = rate
        for s in [100.0, 10, 1, 0.1, 0.01] {
            if s == 0.1, rest == 0.25 {
                P.append(rest)
                break
            }
            let d = floor(clean(rest / s))
            if d != 0 { P.append(clean(d * s)) }
            rest = clean(rest - d * s)
        }
        return P
    }

    /// Lösungsweg für Euro · Kurs.
    static func fxSteps(_ rate: Double, _ e: Double) -> [String] {
        let r = clean(rate * e)
        if rate >= 0.9, rate < 1 {
            let d = clean(1 - rate)
            return ["\(fmt(rate)) = 1 − \(fmt(d))", "\(fmt(d)) · \(fmt(e)) = \(fmt(d * e))", "\(fmt(e)) − \(fmt(d * e)) = \(fmt(r))"]
        }
        if rate > 24, rate < 26 {
            // 25 = 100 : 4
            let q = 25 * e
            var S = ["100 · \(fmt(e)) = \(fmt(100 * e))", "25 · \(fmt(e)) = \(fmt(100 * e)) : 4 = \(fmt(q))"]
            if rate != 25 { S += ["0,5 · \(fmt(e)) = \(fmt(e / 2))", "\(fmt(q)) \(rate > 25 ? "+" : "−") \(fmt(e / 2)) = \(fmt(r))"] }
            return S
        }
        let P = rateParts(rate)
        if P.count == 1 { return ["\(fmt(rate * 10)) · \(fmt(e)) = \(fmt(rate * 10 * e))", ": 10 → \(fmt(rate)) · \(fmt(e)) = \(fmt(r))"] }
        return P.map { "\(fmt($0)) · \(fmt(e)) = \(fmt($0 * e))" } + ["\(P.map { fmt($0 * e) }.joined(separator: " + ")) = \(fmt(r))"]
    }

    /// Typische Fehler beim Umrechnen in Euro: malgenommen oder 1 : 1 gerechnet bzw. Komma und gerundeter Kurs.
    static func euroWrong(_ f: Double, _ rate: Double, _ e: Double) -> [Double] {
        rate < 2 ? [jsRound(f * rate), f] : [e * 10, jsRound(f / rateParts(rate)[0])]
    }

    static let EUR_AMOUNTS: [[Double]] = [
        [100, 200, 300, 400, 500, 600, 800, 1000],
        [100, 200, 250, 400, 500, 800, 1000, 2000],
        [150, 250, 350, 400, 600, 750, 1200, 1500, 2500],
    ]

    static let fx1 = Skill(
        id: "fx1", title: "Euro in Fremdwährung", sym: "€→$", desc: "Mengennotierung: malnehmen",
        card: [
            .p("Im Euroraum gilt die **Mengennotierung**: Der Kurs gibt an, wie viele Einheiten der Fremdwährung man für 1 € bekommt, z. B. 1 € = 1,10 USD."),
            .f("Fremdwährung = Euro · Kurs"),
            .ex("300 € in USD bei einem Kurs von 1,10", ["1 · 300 = 300", "0,1 · 300 = 30", "300 + 30 = 330 USD"]),
            .tip("Knapp unter 1? Abziehen: 0,95 · 400 = 400 − 20 = 380."),
            .tip("Euro → Fremdwährung: **malnehmen**. Alle Kurse in den Aufgaben sind runde Beispielkurse."),
        ],
        gen: { lv in
            var c = "", rate = 0.0, e = 0.0, r = 0.0
            var t = 0
            repeat {
                (c, rate) = pickRate(lv)
                e = pick(EUR_AMOUNTS[lv - 1])
                r = clean(e * rate)
                t += 1
            } while !isInt(r) && t < 100
            let P = rateParts(rate)
            return Raw(q: "Wie viele \(c) erhält er?", story: "Kurs: 1 € = \(rf(rate)) \(c). Ein Kunde tauscht \(eur(e)) in \(name(c)).", a: r, unit: c,
                       steps: tagLast(fxSteps(rate, e), c),
                       // Typische Fehler: geteilt, Komma verschoben, letzte Stelle des Kurses vergessen (unter 1: addiert statt abgezogen)
                       wrong: [rate < 2 ? jsRound(e / rate) : jsRound(r / 10), clean(r * 10), rate < 1 ? clean(2 * e - r) : clean(r - P[P.count - 1] * e)])
        }
    )

    static let fx2 = Skill(
        id: "fx2", title: "Fremdwährung in Euro", sym: "$→€", desc: "Mengennotierung: teilen",
        card: [
            .f("Euro = Fremdwährung : Kurs"),
            .ex("550 USD in Euro bei einem Kurs von 1,10", ["Komma verschieben: 550 : 1,1 = 5.500 : 11", "55 : 11 = 5, also 5.500 : 11 = 500", "Probe: 500 · 1,1 = 550 ✓"]),
            .tip("Bei 1,25 hilft Erweitern: 375 : 1,25 = 1.500 : 5 = 300 (beides mal 4)."),
            .tip("Fremdwährung → Euro: **teilen**. Die Probe (Ergebnis · Kurs) zeigt sofort, ob es stimmt."),
        ],
        gen: { lv in
            let E: [[Double]] = [[100, 200, 300, 400, 500, 600, 1000], [100, 200, 300, 400, 500, 1000], [250, 400, 500, 750, 1000, 2000]]
            var c = "", rate = 0.0, e = 0.0, f = 0.0
            var t = 0
            repeat {
                (c, rate) = pickRate(lv)
                e = pick(E[lv - 1])
                f = clean(e * rate)
                t += 1
            } while !isInt(f) && t < 100
            return Raw(q: "Wie viele Euro erhält sie?", story: "Kurs: 1 € = \(rf(rate)) \(c). Eine Kundin tauscht \(fmt(f)) \(c) in Euro.", a: e, unit: "€",
                       steps: divRateSteps(f, rate, c, "€"), wrong: euroWrong(f, rate, e) + [clean(e / 10)])
        }
    )

    static let PAIRS: [(String, Double, Double)] = [
        ("USD", 1.08, 1.12),
        ("USD", 1.1, 1.14),
        ("USD", 1.05, 1.09),
        ("CHF", 0.92, 0.96),
        ("GBP", 0.84, 0.88),
        ("GBP", 0.85, 0.89),
        ("CHF", 0.94, 0.98),
        ("PLN", 4.2, 4.3),
        ("DKK", 7.4, 7.5),
        ("SEK", 11.2, 11.5),
    ]
    static let EASY_PAIRS = Array(PAIRS.prefix(7))

    /// Dritter Fall: „in Schwedischen Kronen“ (Beträge und Konten).
    static func dat(_ c: String) -> String { name(c).replacingOccurrences(of: "sche ", with: "schen ") }
    static func BUY(_ n: String) -> [String] {
        ["Eine Firma überweist eine Rechnung in \(n) von ihrem Eurokonto.", "Ein Kunde überweist seiner Tochter im Ausland Geld in \(n). Sein Konto wird in Euro geführt."]
    }
    static func SELL(_ n: String) -> [String] {
        ["Eine Firma erhält eine Zahlung in \(n) und lässt sie in Euro gutschreiben.", "Eine Kundin bekommt Zinsen in \(n). Der Betrag wird ihrem Eurokonto gutgeschrieben."]
    }

    /// Ergibt der Betrag krumme Fremdwährung (250 · 1,05), wird er verdoppelt.
    static func wholeAmount(_ e: Double, _ g: Double, _ b: Double) -> Double { isInt(clean(e * g)) && isInt(clean(e * b)) ? e : e * 2 }

    static let fx3 = Skill(
        id: "fx3", title: "Geld- und Briefkurs", sym: "G|B", desc: "Welcher Kurs gilt für den Kunden?",
        card: [
            .p("Für **Devisen** (Guthaben in Fremdwährung) nennen Banken zwei Kurse: den **Geldkurs** und den **Briefkurs**. Bei der Mengennotierung ist der Geldkurs der niedrigere."),
            .f("Kunde kauft Devisen → Geldkurs"),
            .f("Kunde verkauft Devisen → Briefkurs"),
            .p("**Kunde kauft Devisen** (er überweist z. B. eine Rechnung in US-Dollar): Die Bank rechnet mit dem **Geldkurs** – der Kunde bekommt weniger Dollar je Euro."),
            .p("**Kunde verkauft Devisen** (er erhält z. B. eine Zahlung in US-Dollar und lässt sie in Euro gutschreiben): Die Bank rechnet mit dem **Briefkurs** – er braucht mehr Dollar für jeden Euro."),
            .ex("Geld 1,08 / Brief 1,12: Kunde kauft für 500 € Dollar", ["Kunde kauft → Geldkurs 1,08", "500 · 1,08 = 540 USD"]),
            .tip("Bargeld in Fremdwährung heißt **Sorten**. Dafür gelten eigene, für den Kunden meist ungünstigere Kurse."),
            .tip("Merke: Für den Kunden gilt immer der **ungünstigere** Kurs. Die Differenz zwischen beiden Kursen ist der Verdienst der Bank."),
        ],
        gen: { lv in
            let (c, g, b) = pick(lv == 2 ? EASY_PAIRS : PAIRS)
            let head = "Kurse für \(c): Geld \(rf(g)) / Brief \(rf(b))."
            let k = lv == 1 ? pick(["which", "which", "tf"]) : lv == 2 ? pick(["buy", "sell", "which"]) : pick(["need", "buy", "sell"])
            if k == "which" {
                let buy = chance(0.5)
                let opts = shuffle(["Geldkurs", "Briefkurs"])
                return Raw(q: lv == 1 ? (buy ? "Kunde kauft Devisen" : "Kunde verkauft Devisen") : "Geldkurs oder Briefkurs?",
                           story: pick(buy ? BUY(dat(c)) : SELL(dat(c))),
                           label: "Welcher Kurs gilt?", a: 0,
                           steps: buy
                               ? ["Kunde kauft Devisen → die Bank verkauft sie", "Es gilt der Geldkurs (der niedrigere): weniger Fremdwährung je Euro"]
                               : ["Kunde verkauft Devisen → die Bank kauft sie", "Es gilt der Briefkurs (der höhere): mehr Fremdwährung je Euro"],
                           options: opts, correct: opts.firstIndex(of: buy ? "Geldkurs" : "Briefkurs"))
            }
            if k == "tf" {
                let st = pick([
                    ("Für den Kunden gilt immer der für ihn günstigere Kurs.", false, "Falsch: Es gilt immer der für den Kunden ungünstigere Kurs."),
                    ("Kauft ein Kunde Devisen, rechnet die Bank mit dem Geldkurs.", true, "Richtig: Kunde kauft → Geldkurs (weniger Fremdwährung je Euro)."),
                    ("Verkauft ein Kunde Devisen, rechnet die Bank mit dem Geldkurs.", false, "Falsch: Kunde verkauft → Briefkurs."),
                    ("Bei der Mengennotierung ist der Briefkurs höher als der Geldkurs.", true, "Richtig: z. B. Geld 1,08 / Brief 1,12."),
                    ("Für Bargeld in Fremdwährung gelten dieselben Kurse wie für Devisen.", false, "Falsch: Bargeld heißt Sorten. Dafür gelten eigene, meist ungünstigere Kurse."),
                    ("Überweist ein Kunde eine Rechnung in US-Dollar, kauft er Devisen.", true, "Richtig: Er zahlt Euro und braucht Dollar, es gilt der Geldkurs."),
                ])
                return Raw(q: st.0, label: "Stimmt das?", a: 0, steps: [st.2], tf: st.1)
            }
            if k == "buy" {
                let e = wholeAmount(pick([100.0, 200, 250, 300, 400, 500, 1000]), g, b)
                let r = clean(e * g)
                return Raw(q: "Wie viele \(c) kommen an?", story: "\(head) Eine Kundin überweist \(eur(e)) auf ein Konto, das in \(dat(c)) geführt wird.", a: r, unit: c,
                           steps: ["Kundin kauft Devisen → Geldkurs " + rf(g)] + tagLast(fxSteps(g, e), c),
                           wrong: [clean(e * b), g < 2 ? jsRound(e / g) : jsRound(r / 10), clean(r * 10)])
            }
            if k == "sell" {
                let e = wholeAmount(pick([100.0, 200, 250, 300, 400, 500, 1000]), g, b)
                let f = clean(e * b)
                return Raw(q: "Wie viele Euro werden gutgeschrieben?", story: "\(head) Ein Kunde erhält eine Zahlung über \(fmt(f)) \(c) auf sein Eurokonto.", a: e, unit: "€",
                           steps: ["Kunde verkauft Devisen → Briefkurs " + rf(b)] + divRateSteps(f, b, c, "€"), wrong: [jsRound(f / g)] + euroWrong(f, b, e))
            }
            let e = wholeAmount(pick([500.0, 1000, 250, 750, 2000]), g, b)
            let f = clean(e * g)
            return Raw(q: "Wie viele Euro werden ihrem Konto belastet?", story: "\(head) Eine Firma muss genau \(fmt(f)) \(c) an einen Lieferanten überweisen.", a: e, unit: "€",
                       steps: ["Die Firma kauft Devisen → Geldkurs " + rf(g)] + divRateSteps(f, g, c, "€"), wrong: [jsRound(f / b)] + euroWrong(f, g, e))
        }
    )

    static let unit = LearnUnit(id: "u10", title: "Devisen", desc: "Euro in Fremdwährung und zurück – mit Geld- und Briefkurs.", color: "#0e7490", skills: [fx1, fx2, fx3])
}
