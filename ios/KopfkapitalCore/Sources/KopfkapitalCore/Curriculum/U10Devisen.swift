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

    static let EUR_AMOUNTS: [[Double]] = [
        [100, 200, 300, 400, 500, 1000],
        [100, 200, 250, 400, 500, 800, 1000, 2000],
        [150, 250, 350, 400, 600, 750, 1200, 1500, 2500],
    ]

    static let fx1 = Skill(
        id: "fx1", title: "Euro in Fremdwährung", sym: "€→$", desc: "Mengennotierung: malnehmen",
        card: [
            .p("Im Euroraum gilt die **Mengennotierung**: Der Kurs gibt an, wie viele Einheiten der Fremdwährung man für 1 € bekommt, z. B. 1 € = 1,10 USD."),
            .f("Fremdwährung = Euro · Kurs"),
            .ex("300 € in USD bei einem Kurs von 1,10", ["1 · 300 = 300", "0,1 · 300 = 30", "300 + 30 = 330 USD"]),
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
            } while !hasMaxDec(r, 2) && t < 100
            let w0 = clean(e / rate) != 0 && hasMaxDec(e / rate, 2) ? clean(e / rate) : clean(r + e / 10)
            return Raw(q: "Wie viele \(c) erhält er?", story: "Kurs: 1 € = \(rf(rate)) \(c). Ein Kunde tauscht \(eur(e)) in \(name(c)).", a: r, unit: c,
                       steps: tagLast(mulSteps(rate, e), c), wrong: [w0, clean(r * 10), clean(r + rate)])
        }
    )

    static let fx2 = Skill(
        id: "fx2", title: "Fremdwährung in Euro", sym: "$→€", desc: "Mengennotierung: teilen",
        card: [
            .f("Euro = Fremdwährung : Kurs"),
            .ex("550 USD in Euro bei einem Kurs von 1,10", ["Komma verschieben: 550 : 1,1 = 5.500 : 11", "5.500 : 11 = 500", "Probe: 500 · 1,1 = 550 ✓"]),
            .tip("Fremdwährung → Euro: **teilen**. Die Probe (Ergebnis · Kurs) zeigt sofort, ob es stimmt."),
        ],
        gen: { lv in
            let E: [[Double]] = [[100, 200, 300, 500], [100, 200, 400, 500, 1000], [250, 400, 500, 750, 1000, 2000]]
            var c = "", rate = 0.0, e = 0.0, f = 0.0
            var t = 0
            repeat {
                (c, rate) = pickRate(lv)
                e = pick(E[lv - 1])
                f = clean(e * rate)
                t += 1
            } while !hasMaxDec(f, 2) && t < 100
            let w0 = clean(f * rate) != 0 && hasMaxDec(f * rate, 2) ? clean(f * rate) : e + 50
            return Raw(q: "Wie viele Euro erhält sie?", story: "Kurs: 1 € = \(rf(rate)) \(c). Eine Kundin tauscht \(fmt(f)) \(c) in Euro.", a: e, unit: "€",
                       steps: divRateSteps(f, rate, c, "€"), wrong: [w0, clean(e * 10), clean(e + rate * 10)])
        }
    )

    static let PAIRS: [(String, Double, Double)] = [
        ("USD", 1.08, 1.12),
        ("USD", 1.1, 1.14),
        ("USD", 1.05, 1.09),
        ("CHF", 0.92, 0.96),
        ("GBP", 0.84, 0.88),
    ]

    static let fx3 = Skill(
        id: "fx3", title: "Geld- und Briefkurs", sym: "G|B", desc: "Welcher Kurs gilt für den Kunden?",
        card: [
            .p("Banken nennen zwei Kurse: den **Geldkurs** und den **Briefkurs**. Bei der Mengennotierung ist der Geldkurs der niedrigere."),
            .p("**Kunde kauft Devisen** (z. B. Dollar für die Reise): Die Bank rechnet mit dem **Geldkurs** – der Kunde bekommt weniger Dollar je Euro."),
            .p("**Kunde verkauft Devisen** (tauscht Dollar zurück): Die Bank rechnet mit dem **Briefkurs** – der Kunde muss mehr Dollar je Euro abgeben."),
            .ex("Geld 1,08 / Brief 1,12: Kunde kauft für 500 € Dollar", ["Kunde kauft → Geldkurs 1,08", "500 · 1,08 = 540 USD"]),
            .tip("Merke: Für den Kunden gilt immer der **ungünstigere** Kurs. Die Differenz zwischen beiden Kursen ist der Verdienst der Bank."),
        ],
        gen: { lv in
            let (c, g, b) = pick(PAIRS)
            let head = "Kurse für \(c): Geld \(rf(g)) / Brief \(rf(b))."
            let k = lv == 1 ? pick(["which", "which", "tf"]) : lv == 2 ? pick(["buy", "sell", "which"]) : pick(["need", "buy", "sell", "tf"])
            if k == "which" {
                let buy = chance(0.5)
                let opts = shuffle(["Geldkurs", "Briefkurs"])
                return Raw(q: buy ? "Kunde kauft Devisen" : "Kunde verkauft Devisen",
                           story: buy ? "Ein Kunde kauft \(name(c)) für seine Reise (er zahlt in Euro)." : "Ein Kunde bringt \(name(c)) von der Reise mit und tauscht sie in Euro zurück.",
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
                ])
                return Raw(q: st.0, label: "Stimmt das?", a: 0, steps: [st.2], tf: st.1)
            }
            if k == "buy" {
                let e = pick([100.0, 200, 250, 500, 1000])
                let r = clean(e * g)
                let w2 = clean(e / g) != 0 && hasMaxDec(e / g, 2) ? clean(e / g) : clean(r - 5)
                return Raw(q: "Wie viele \(c) erhält er?", story: "\(head) Ein Kunde kauft für \(eur(e)) \(name(c)).", a: r, unit: c,
                           steps: ["Kunde kauft Devisen → Geldkurs " + rf(g)] + tagLast(mulSteps(g, e), c), wrong: [clean(e * b), clean(r + 10), w2])
            }
            if k == "sell" {
                let e = pick([100.0, 200, 250, 500, 1000])
                let f = clean(e * b)
                let w0 = clean(f / g) != 0 && hasMaxDec(f / g, 2) ? clean(f / g) : e + 20
                return Raw(q: "Wie viele Euro erhält er?", story: "\(head) Ein Kunde verkauft \(fmt(f)) \(c) an die Bank.", a: e, unit: "€",
                           steps: ["Kunde verkauft Devisen → Briefkurs " + rf(b)] + divRateSteps(f, b, c, "€"), wrong: [w0, clean(f * b), e + 10])
            }
            let e = pick([500.0, 1000, 250, 2000])
            let f = clean(e * g)
            let w0 = clean(f / b) != 0 && hasMaxDec(f / b, 2) ? clean(f / b) : e - 20
            return Raw(q: "Wie viel Euro muss er bezahlen?", story: "\(head) Ein Kunde benötigt genau \(fmt(f)) \(c) für eine Reise.", a: e, unit: "€",
                       steps: ["Kunde kauft Devisen → Geldkurs " + rf(g)] + divRateSteps(f, g, c, "€"), wrong: [w0, clean(f * g), e + 40])
        }
    )

    static let unit = LearnUnit(id: "u10", title: "Devisen", desc: "Euro in Fremdwährung und zurück – mit Geld- und Briefkurs.", color: "#0e7490", skills: [fx1, fx2, fx3])
}
