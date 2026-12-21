import Foundation

// Einheit 6: Prozent-Profi (Port von u06-prozentprofi.js)

enum U06 {
    /// Lösungsweg Prozentsatz: W von G als Bruch auf 100 bringen.
    static func rateSteps(_ W: Double, _ G: Double, _ u: String = "€") -> [String] {
        let p = clean((W / G) * 100)
        let (a, b) = reduceFrac(W, G)
        var S = ["\(F(W, u)) von \(F(G, u)) = \(fmt(W))/\(fmt(G))\(a != W || b != G ? " = \(js(a))/\(js(b))" : "")"]
        if 100 % b == 0 { S.append("= \(fmt((a * 100) / b))/100 = \(pc(p))") }
        else { S.append("= \(js(a)) : \(js(b)) = \(fmt(a / b)) = \(pc(p))") }
        return S
    }

    static let ps = Skill(
        id: "ps", title: "Prozentsatz", sym: "?%", desc: "Wie viel Prozent sind das?",
        card: [
            .f("Prozentsatz = Prozentwert : Grundwert · 100"),
            .ex("30 € von 200 €", ["30/200 = 15/100", "= 15 %"]),
            .tip("Bringe den Grundwert auf 100: 30 von 200 ist wie 15 von 100 – also 15 %."),
        ],
        gen: { lv in
            let Gs: [Double] = lv == 1 ? [100, 200, 50, 20, 10, 25, 500, 1000] : lv == 2 ? [40, 80, 250, 400, 120, 150, 300, 800] : [120, 160, 180, 240, 360, 75, 125, 1250, 2400, 3600]
            let Ps: [Double] = lv == 1 ? [5, 10, 20, 25, 30, 40, 50, 60, 75, 80] : lv == 2 ? [5, 10, 15, 20, 25, 30, 35, 40, 60, 75, 2, 4] : [2.5, 3, 6, 7.5, 12.5, 15, 18, 35, 45, 62.5]
            let ctx: (String?, String?, String) = pick([
                ("credit", "Wie viel Prozent sind getilgt?", "€"),
                ("customers", "Wie viel Prozent sind das?", ""),
                ("depot", "Wie hoch ist der Aktienanteil in Prozent?", "€"),
                (nil, nil, "€"),
            ])
            var G = 0.0, p = 0.0, W = 0.0
            var t = 0
            repeat {
                G = pick(Gs)
                p = pick(Ps)
                W = clean((G * p) / 100)
                t += 1
            } while (!(ctx.2 == "" ? isInt(W) : hasMaxDec(W, 1)) || W <= 0 || W >= G) && t < 400
            if t >= 400 { (G, p, W) = (200, 15, 30) }
            let scale: Double = ctx.2 == "€" ? (G < 1000 ? pick([10.0, 100]) : 1) : G < 100 ? 10 : 1
            G = clean(G * scale)
            W = clean(W * scale)
            let stories = [
                "credit": "Von \(eur(G)) Kreditsumme sind bereits \(eur(W)) zurückgezahlt.",
                "customers": "Von \(fmt(G)) Kunden einer Filiale nutzen \(fmt(W)) das Online-Banking.",
                "depot": "Ein Depot ist \(eur(G)) wert, davon sind \(eur(W)) in Aktien angelegt.",
            ]
            let story = ctx.0.flatMap { stories[$0] }
            let steps = rateSteps(W, G, ctx.2)
            let inv = clean((G / W) * 100)
            let wrong = [inv < 1000 ? inv : p + 10, clean(p * 2), clean(p + 5), clean(p / 2)]
            guard let story else {
                return Raw(q: "\(eur(W)) von \(eur(G))", label: "Wie viel Prozent sind das?", a: p, unit: "%", steps: steps, wrong: wrong)
            }
            return Raw(q: ctx.1!, story: story, a: p, unit: "%", steps: steps, wrong: wrong)
        }
    )

    /// Grundwert über einen bequemen Zwischenschritt.
    static func baseSteps(_ p: Double, _ W: Double, _ u: String = "€") -> [String] {
        let G = clean((W * 100) / p)
        for t in [50.0, 25, 20, 12.5, 10, 5, 2.5, 2, 1, 0.5] {
            let k = clean(p / t)
            if isInt(k) && k >= 1 && hasMaxDec(W / k, 2) {
                var S: [String] = []
                if k > 1 { S.append("\(pc(t)) = \(F(W, u)) : \(js(k)) = \(F(W / k, u))") }
                else { S.append("\(pc(t)) = \(F(W, u))") }
                S.append("100 % = \(F(W / k, u)) · \(fmt(100 / t)) = \(F(G, u))")
                return S
            }
        }
        return ["1 % = \(F(W, u)) : \(fmt(p)) = \(F(W / p, u))", "100 % = \(F(G, u))"]
    }

    static let gw = Skill(
        id: "gw", title: "Grundwert", sym: "G?", desc: "Vom Teil auf das Ganze",
        card: [
            .f("Grundwert = Prozentwert · 100 : Prozentsatz"),
            .ex("20 % sind 50 €. Wie viel sind 100 %?", ["20 % = 1/5", "100 % = 5 · 50 € = 250 €"]),
            .p("Oder über 1 %: 1 % = 50 € : 20 = 2,50 € → 100 % = 250 €."),
            .tip("Frage dich immer: **Was ist gegeben, was ist gesucht?** Der Grundwert ist das Ganze (100 %)."),
        ],
        gen: { lv in
            let Ps: [Double] = lv == 1 ? [10, 50, 25, 20] : lv == 2 ? [5, 1, 75, 40, 30, 2] : [15, 12.5, 60, 35, 19, 2.5, 8, 45]
            var p = 0.0, G = 0.0, W = 0.0
            var t = 0
            repeat {
                p = pick(Ps)
                G = lv == 1 ? 10 * ri(2, 99) * pick([1.0, 10]) : pick([200.0, 300, 400, 500, 600, 800, 1000, 1200, 1500, 1600, 2000, 2400, 2500, 3000, 4000, 5000, 6000, 8000])
                W = clean((G * p) / 100)
                t += 1
            } while (!hasMaxDec(W, 2) || W < 1) && t < 400
            let steps = baseSteps(p, W)
            let w0 = clean((W * p) / 100)
            let wrong = [w0 != 0 ? w0 : clean(W * 2), clean(W + (W * p) / 100), clean(G * 2), clean(G / 2)]
            let ctx = pick([
                ("\(pc(p)) eines Betrags sind \(eur(W)).", "Wie hoch ist der Betrag?"),
                ("Die Provision von \(pc(p)) beträgt \(eur(W)).", "Wie hoch war der Umsatz?"),
                ("\(eur(W)) sind \(pc(p)) eines Monatsgehalts.", "Wie hoch ist das Gehalt?"),
                ("Ein Rabatt von \(pc(p)) macht \(eur(W)) aus.", "Wie hoch war der ursprüngliche Preis?"),
            ])
            return Raw(q: ctx.1, story: ctx.0, a: G, unit: "€", steps: steps, wrong: wrong)
        }
    )

    static let bn = Skill(
        id: "bn", title: "Aufschlag, Rabatt & MwSt", sym: "±%", desc: "Vermehrter und verminderter Grundwert",
        card: [
            .p("**Vermehrter Grundwert:** Betrag plus Aufschlag (z. B. 19 % Mehrwertsteuer). **Verminderter Grundwert:** Betrag minus Rabatt oder Skonto."),
            .f("+ 19 % → · 1,19"),
            .f("− 3 % → · 0,97"),
            .ex("Netto 300 € + 19 % MwSt", ["19 % von 300 € = 57 €", "300 € + 57 € = 357 €"]),
            .tip("**Rückwärts** nie Prozent vom Endbetrag abziehen! Brutto 119 € entspricht 119 % → Netto sind 100 € (nicht 119 € − 19 %)."),
        ],
        gen: { lv in
            let k = lv == 1 ? pick(["up", "down"]) : lv == 2 ? pick(["up", "down", "mwst", "skonto"]) : pick(["back", "back", "mwstin", "skontoback"])
            if k == "up" || k == "down" {
                let p = pick(k == "up" ? [10.0, 50, 20, 25] : [10.0, 50, 20, 25])
                let G = p == 25 ? 4 * ri(5, 60) * pick([1.0, 5]) : 10 * ri(4, 90)
                let d = clean((G * p) / 100)
                let r = k == "up" ? G + d : G - d
                let story = k == "up" ? "Ein Preis von \(eur(G)) steigt um \(pc(p))." : "Auf einen Preis von \(eur(G)) gibt es \(pc(p)) Rabatt."
                return Raw(q: "Wie hoch ist der neue Preis?", story: story, a: clean(r), unit: "€",
                           steps: pctSteps(p, G, "€") + ["\(eur(G)) \(k == "up" ? "+" : "−") \(eur(d)) = \(eur(r))"],
                           wrong: [clean(k == "up" ? G - d : G + d), d, clean(r + 10)])
            }
            if k == "mwst" {
                let p = pick([19.0, 19, 7])
                let G = p == 19 ? pick([100.0, 200, 300, 400, 500, 1000, 50, 150, 250, 600]) : pick([100.0, 200, 300, 400, 500, 50, 1000])
                let d = clean((G * p) / 100)
                let r = clean(G + d)
                return Raw(q: "Wie hoch ist der Bruttobetrag?", story: "Ein Nettobetrag von \(eur(G)) zuzüglich \(pc(p)) Mehrwertsteuer.", a: r, unit: "€",
                           steps: pctSteps(p, G, "€") + ["\(eur(G)) + \(eur(d)) = \(eur(r))"], wrong: [d, clean(G - d), clean(r + 10)])
            }
            if k == "skonto" {
                let p = pick([2.0, 3])
                let G = 50 * ri(4, 40)
                let d = clean((G * p) / 100)
                let r = clean(G - d)
                return Raw(q: "Wie hoch ist der Zahlbetrag?", story: "Eine Rechnung über \(eur(G)) wird innerhalb der Frist mit \(pc(p)) Skonto bezahlt.", a: r, unit: "€",
                           steps: pctSteps(p, G, "€") + ["\(eur(G)) − \(eur(d)) = \(eur(r))"], wrong: [d, clean(G + d), clean(G - p)])
            }
            if k == "mwstin" {
                let G = pick([100.0, 200, 300, 400, 500, 1000, 50, 150, 250])
                let B = clean(G * 1.19)
                let t = clean(B - G)
                return Raw(q: "Wie viel Mehrwertsteuer ist enthalten?", story: "Ein Bruttobetrag von \(eur(B)) enthält 19 % Mehrwertsteuer.", a: t, unit: "€",
                           steps: ["Brutto = 119 % = \(eur(B))", "1 % = \(eur(B)) : 119 = \(eur(B / 119))", "19 % = 19 · \(eur(B / 119)) = \(eur(t))"],
                           wrong: [clean((B * 19) / 100), clean(t * 2), clean(B - t * 2)])
            }
            if k == "skontoback" {
                let p = pick([2.0, 3])
                let G = 100 * ri(2, 30)
                let Z = clean((G * (100 - p)) / 100)
                return Raw(q: "Wie hoch war der Rechnungsbetrag?", story: "Ein Kunde zahlt nach Abzug von \(pc(p)) Skonto \(eur(Z)).", a: G, unit: "€",
                           steps: ["\(eur(Z)) entsprechen \(js(100 - p)) %", "1 % = \(eur(Z)) : \(js(100 - p)) = \(eur(Z / (100 - p)))", "100 % = \(eur(G))"],
                           wrong: [clean(Z + (Z * p) / 100), clean(Z - (Z * p) / 100), G + 100])
            }
            // back: Rückrechnung von Brutto / nach Rabatt / nach Erhöhung
            let kind = pick(["brutto", "rabatt", "erh"])
            if kind == "brutto" {
                let N = pick([100.0, 200, 300, 400, 500, 50, 1000, 600])
                let B = clean(N * 1.19)
                return Raw(q: "Wie hoch ist der Nettobetrag?", story: "Ein Bruttobetrag von \(eur(B)) enthält 19 % Mehrwertsteuer.", a: N, unit: "€",
                           steps: ["Brutto = 119 % = \(eur(B))", "1 % = \(eur(B)) : 119 = \(eur(B / 119))", "100 % = \(eur(N))"],
                           wrong: [clean(B * 0.81), clean(B - 19), clean(N + 19)])
            }
            if kind == "rabatt" {
                let p = pick([20.0, 25, 10, 40])
                let G = pick([80.0, 100, 120, 160, 200, 240, 300, 400, 500, 800])
                let Z = clean((G * (100 - p)) / 100)
                let steps = baseSteps(100 - p, Z).enumerated().map { i, s in i == 0 ? "\(eur(Z)) = \(js(100 - p)) % → " + s : s }
                return Raw(q: "Wie hoch war der ursprüngliche Preis?", story: "Nach \(pc(p)) Rabatt kostet etwas \(eur(Z)).", a: G, unit: "€",
                           steps: steps, wrong: [clean(Z * (1 + p / 100)), clean(Z + p), G + 20])
            }
            let p = pick([25.0, 20, 50, 10])
            let G = p == 25 ? 4 * ri(2, 50) : 10 * ri(2, 50)
            let Z = clean((G * (100 + p)) / 100)
            let steps = baseSteps(100 + p, Z).enumerated().map { i, s in i == 0 ? "\(eur(Z)) = \(js(100 + p)) % → " + s : s }
            return Raw(q: "Wie viel kostete sie vorher?", story: "Nach einer Erhöhung um \(pc(p)) kostet die Kontoführung \(eur(Z)) im Jahr.", a: G, unit: "€",
                       steps: steps, wrong: [clean(Z * (1 - p / 100)), clean(Z - p), G + 10])
        }
    )

    static let pp = Skill(
        id: "pp", title: "Prozentpunkte & Veränderung", sym: "pp", desc: "Prozent ist nicht gleich Prozentpunkt",
        card: [
            .p("**Prozentpunkte** sind die einfache Differenz zwischen zwei Prozentsätzen. Die **prozentuale Veränderung** setzt die Differenz ins Verhältnis zum Ausgangswert."),
            .f("Veränderung in % = (Neu − Alt) : Alt · 100"),
            .ex("Zins steigt von 2 % auf 3 %", ["3 % − 2 % = 1 Prozentpunkt", "1 : 2 = 0,5 → um 50 % gestiegen"]),
            .tip("Nach −50 % braucht es +100 %, um wieder beim Ausgangswert zu sein. Verluste wiegen schwerer als gleich große Gewinne."),
        ],
        gen: { lv in
            let k = lv == 1 ? pick(["pp", "pp", "chg1"]) : lv == 2 ? pick(["pp", "rel", "chg"]) : pick(["rel", "chg", "twice", "recover"])
            if k == "pp" {
                let a = pick([0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4])
                var b: Double
                repeat { b = pick([1.0, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 6]) } while b <= a
                let d = clean(b - a)
                return Raw(q: "Um wie viele Prozentpunkte ist er gestiegen?", story: "Der Zinssatz für Tagesgeld steigt von \(pc(a)) auf \(pc(b)).", a: d, unit: "Prozentpunkte",
                           steps: ["\(pc(b)) − \(pc(a)) = \(fmt(d)) Prozentpunkte"], wrong: [clean((d / a) * 100), clean(d + 1), clean(a + b)])
            }
            if k == "rel" {
                let ab = pick([[2.0, 3], [4, 5], [2, 2.5], [1, 1.5], [4, 3], [5, 4], [2, 1.5], [1, 2], [3, 4.5], [4, 6], [5, 3]])
                let (a, b) = (ab[0], ab[1])
                let up = b > a
                let ch = clean((abs(b - a) / a) * 100)
                return Raw(q: "Um wie viel Prozent ist er \(up ? "gestiegen" : "gesunken")?", story: "Ein Zinssatz \(up ? "steigt" : "sinkt") von \(pc(a)) auf \(pc(b)).", a: ch, unit: "%",
                           steps: ["Differenz: \(fmt(abs(b - a))) Prozentpunkte", "\(fmt(abs(b - a))) von \(fmt(a)) = \(fmt(abs(b - a) / a)) = \(pc(ch))"],
                           wrong: [clean(abs(b - a)), clean((abs(b - a) / b) * 100), clean(ch * 2)])
            }
            if k == "chg" || k == "chg1" {
                let pcts: [Double] = k == "chg1" ? [10, 50, 100] : [20, 25, 40, 75, 10, 30]
                var a = 0.0, p = 0.0, b = 0.0, up = false
                var t = 0
                repeat {
                    a = pick([8.0, 10, 12, 16, 20, 24, 40, 50, 60, 80, 120, 200, 400])
                    p = pick(pcts)
                    up = p == 100 ? true : chance(0.6)
                    b = clean(up ? a * (1 + p / 100) : a * (1 - p / 100))
                    t += 1
                } while (!hasMaxDec(b, 2) || b <= 0) && t < 200
                let story = pick([
                    "Die Kontoführungsgebühr \(up ? "steigt" : "sinkt") von \(eur(a)) auf \(eur(b)).",
                    "Der Kurs einer Aktie \(up ? "steigt" : "fällt") von \(eur(a)) auf \(eur(b)).",
                ])
                return Raw(q: "Um wie viel Prozent \(up ? "ist der Wert gestiegen" : "ist der Wert gesunken")?", story: story, a: p, unit: "%",
                           steps: ["Differenz: \(eur(abs(b - a)))", "\(eur(abs(b - a))) von \(eur(a)) = \(fmt(abs(b - a) / a)) = \(pc(p))"],
                           wrong: [clean(abs(b - a)), clean((abs(b - a) / b) * 100), clean(p * 2)].filter { $0 != p })
            }
            if k == "twice" {
                let tw: (Double, Double, Double, [Double]?) = pick([
                    (10, 10, 21, nil),
                    (20, 20, 44, nil),
                    (50, 50, 125, nil),
                    (10, 20, 32, nil),
                    (25, -20, 0, nil),
                    (100, -50, 0, nil),
                    (20, -20, -4, [-4, 0, 4, -2]),
                    (50, -50, -25, [-25, 0, 25, -50]),
                ])
                let (p1, p2, r, opts) = tw
                let sg = { (v: Double) in (v > 0 ? "+" : "−") + pc(abs(v)) }
                let story = "Ein Depot verändert sich erst um \(sg(p1)), danach um \(sg(p2))."
                let steps = ["Aus 100 € werden \(eur(100 * (1 + p1 / 100)))", "danach \(eur(100 * (1 + p1 / 100) * (1 + p2 / 100)))"]
                if let opts {
                    let o = shuffle(opts)
                    return Raw(q: "Wie hoch ist die Veränderung insgesamt?", story: story, a: r, steps: steps + ["Veränderung insgesamt: \(sg(r))"],
                               options: o.map { ($0 > 0 ? "+" : $0 < 0 ? "−" : "±") + pc(abs($0)) }, correct: o.firstIndex(of: r))
                }
                let w0 = abs(p1 + p2)
                return Raw(q: "Um wie viel Prozent ist es insgesamt gestiegen?", story: story, a: r, unit: "%",
                           steps: steps + [r == 0 ? "Insgesamt: keine Veränderung (0 %)" : "Insgesamt: +\(pc(r))"],
                           wrong: [w0 != 0 ? w0 : 5, r + 1, r + 10])
            }
            let dn = pick(Array([[50.0, 100], [20, 25], [75, 300], [60, 150], [80, 400], [10, 11.1]].prefix(5)))
            let (drop, need) = (dn[0], dn[1])
            return Raw(q: "Um wie viel Prozent muss sie steigen, um den Verlust auszugleichen?", story: "Eine Aktie verliert \(pc(drop)) ihres Werts.", a: need, unit: "%",
                       steps: ["Aus 100 € werden \(eur(100 - drop))", "Zurück auf 100 € fehlen \(eur(drop))", "\(eur(drop)) von \(eur(100 - drop)) = \(pc(need))"],
                       wrong: [drop, drop * 2 == need ? drop + 10 : drop * 2, need + 25])
        }
    )

    static let unit = LearnUnit(id: "u6", title: "Prozent-Profi", desc: "Prozentsatz, Grundwert, Brutto und Netto, Prozentpunkte.", color: "#0369a1", skills: [ps, gw, bn, pp])
}
