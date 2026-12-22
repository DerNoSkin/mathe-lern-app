import Foundation

// Einheit 11: Kredite (Port von u11-kredite.js)

enum U11 {
    static let rate = Skill(
        id: "rate", title: "Raten & Sparpläne", sym: "Σ", desc: "Summen, Raten, Kreditkosten",
        card: [
            .f("Sparsumme = Sparrate · Anzahl der Raten"),
            .f("Rate = Kreditbetrag : Anzahl der Raten (ohne Zinsen)"),
            .f("Kreditkosten = Summe aller Raten − Kreditbetrag"),
            .ex("24 Raten zu 550 € für einen Kredit über 12.000 €", ["24 · 550 € = 13.200 €", "13.200 € − 12.000 € = 1.200 € Kosten"]),
            .tip("24 · 550 rechnest du im Kopf als 24 · 500 + 24 · 50 = 12.000 + 1.200."),
        ],
        gen: { lv in
            let k = lv == 1 ? pick(["save", "loan"]) : lv == 2 ? pick(["loan", "cost", "months"]) : pick(["cost", "flat", "months"])
            if k == "save" {
                let r = pick([25.0, 50, 75, 100, 150, 200, 250])
                let y = pick([1.0, 2, 3, 5])
                let n = y * 12
                let s = r * n
                return Raw(q: "Wie viel hat er nach \(js(y)) \(y == 1 ? "Jahr" : "Jahren") eingezahlt?", story: "Ein Kunde spart monatlich \(eur(r)) in einem Sparplan.", a: s, unit: "€",
                           steps: ["\(js(y)) \(y == 1 ? "Jahr" : "Jahre") = \(js(n)) Monate", "\(js(n)) · \(eur(r)) = \(eur(s))"], wrong: [r * y, s + r * 12, s - r])
            }
            if k == "loan" {
                let n = lv == 1 ? pick([10.0, 12, 20, 24]) : pick([36.0, 48, 60, 24])
                let r = pick([100.0, 125, 150, 200, 250, 300, 400, 500])
                let K = r * n
                return Raw(q: "Wie hoch ist eine Rate?", story: "Ein Kredit über \(eur(K)) wird in \(js(n)) gleichen Monatsraten zurückgezahlt (ohne Zinsen).", a: r, unit: "€",
                           steps: divSteps(K, n, "€"),
                           // Falsche Laufzeit: ein Jahr zu viel oder zu wenig, falls das glatt ist
                           wrong: [r * 2, n > 12 && isInt(K / (n - 12)) ? K / (n - 12) : isInt(K / (n + 12)) ? K / (n + 12) : r - 50, r + 50])
            }
            if k == "cost" {
                let n = pick([12.0, 24, 36, 48])
                var K = pick([6000.0, 12000, 9000, 18000, 24000])
                // 6.000, 12.000 und 24.000 € ergeben bei 36 Raten keine glatte Grundrate; das 1,5-Fache schon
                if !hasMaxDec(K / n, 2) { K = K * 3 / 2 }
                let base = K / n
                let add = pick([10.0, 20, 25, 30, 50])
                let r = base + add
                let sum = r * n
                return Raw(q: "Wie hoch sind die Kreditkosten insgesamt?", story: "Ein Kredit über \(eur(K)) wird mit \(js(n)) Monatsraten zu je \(eur(r)) zurückgezahlt.", a: sum - K, unit: "€",
                           steps: ["Summe der Raten: \(js(n)) · \(eur(r)) = \(eur(sum))", "\(eur(sum)) − \(eur(K)) = \(eur(sum - K))"], wrong: [sum, add, (sum - K) * 2])
            }
            if k == "months" {
                let r = pick([150.0, 200, 250, 300, 400, 500])
                let n = pick([6.0, 9, 12, 15, 18, 20, 24])
                let goal = r * n
                return Raw(q: "Wie viele Monate braucht sie (ohne Zinsen)?", story: "Für ein Sparziel von \(eur(goal)) legt eine Kundin jeden Monat \(eur(r)) zurück.", a: n, unit: "Monate",
                           steps: divTo(goal, r, "Monate"), wrong: [n + 1, n * 2, max(1, n - 2)])
            }
            // flat: vereinfachter Ratenkredit (Zinsen auf den Ursprungsbetrag)
            let x = pick([[12000.0, 5, 2], [6000, 4, 2], [12000, 3, 2], [24000, 5, 1], [9000, 4, 1], [18000, 6, 2], [24000, 4, 2], [12000, 4, 1], [6000, 5, 2], [18000, 4, 1]])
            let (K, p, y) = (x[0], x[1], x[2])
            let n = y * 12
            let Z = clean((K * p * y) / 100)
            let r = clean((K + Z) / n)
            return Raw(q: "Wie hoch ist eine Rate?",
                       story: "Vereinfachte Rechnung: Ein Kredit über \(eur(K)) kostet \(pa(p)) auf den Kreditbetrag. Laufzeit \(js(y)) \(y == 1 ? "Jahr" : "Jahre"), \(js(n)) gleiche Monatsraten.",
                       a: r, unit: "€",
                       steps: (y == 1 ? ["Zinsen: \(pc(p)) von \(eur(K)) = \(eur(Z))"] : ["Zinsen pro Jahr: \(pc(p)) von \(eur(K)) = \(eur(Z / y))", "\(js(y)) Jahre: \(js(y)) · \(eur(Z / y)) = \(eur(Z))"])
                           + ["Gesamt: \(eur(K)) + \(eur(Z)) = \(eur(K + Z))", "\(eur(K + Z)) : \(js(n)) = \(eur(r))"],
                       wrong: [clean(K / n), clean((K + Z / y) / n), clean(r + 50)])
        }
    )

    static let ann = Skill(
        id: "ann", title: "Annuitätendarlehen", icon: "house", desc: "Zins und Tilgung",
        card: [
            .p("Bei einem **Annuitätendarlehen** bleibt die Rate (Annuität) gleich. Sie besteht aus Zins und Tilgung. Mit jeder Rate sinkt die Restschuld – der Zinsanteil wird kleiner, der Tilgungsanteil größer."),
            .f("Jahresrate = Darlehen · (Zinssatz + Tilgungssatz) : 100"),
            .f("Monatsrate = Jahresrate : 12"),
            .ex("240.000 €, 3 % Zins, 2 % anfängliche Tilgung", ["3 % + 2 % = 5 %", "5 % von 240.000 € = 12.000 € pro Jahr", "12.000 € : 12 = 1.000 € pro Monat"]),
            .tip("Erster Monat: Zinsanteil = Darlehen · Zinssatz : 100 : 12. Der Rest der Rate ist Tilgung."),
        ],
        gen: { lv in
            let combos: [[Double]] = [
                [200000, 3, 2], [240000, 3, 2], [300000, 3.5, 2.5], [180000, 4, 2], [360000, 3, 1],
                [150000, 4, 2], [120000, 3, 3], [400000, 3.5, 1.5], [480000, 3, 2], [250000, 2.5, 2.5],
                [240000, 3.5, 2.5], [270000, 4, 2], [210000, 3.5, 2.5], [300000, 3, 2], [360000, 3.5, 1.5], [180000, 3, 2],
            ]
            var K = 0.0, z = 0.0, t = 0.0
            var tries = 0
            repeat {
                let x = pick(combos)
                (K, z, t) = (x[0], x[1], x[2])
                tries += 1
            } while lv >= 2 && (K * (z + t)) % 1200 != 0 && tries < 100
            let J = clean((K * (z + t)) / 100)
            let M = clean(J / 12)
            let head = "Darlehen: \(eur(K)), Zinssatz \(pc(z)), anfängliche Tilgung \(pc(t))."
            if lv == 1 {
                return Raw(q: "Wie hoch ist die Jahresrate?", story: head, a: J, unit: "€",
                           steps: ["\(pc(z)) + \(pc(t)) = \(pc(z + t))"] + pctSteps(z + t, K, "€"), wrong: [clean((K * z) / 100), clean((K * t) / 100), clean(J * 2)])
            }
            if lv == 2 {
                return Raw(q: "Wie hoch ist die Monatsrate?", story: head, a: M, unit: "€",
                           steps: ["\(pc(z)) + \(pc(t)) = \(pc(z + t))", "\(pc(z + t)) von \(eur(K)) = \(eur(J)) pro Jahr", "\(eur(J)) : 12 = \(eur(M)) pro Monat"],
                           wrong: [J, clean((K * z) / 1200), clean(M * 2)])
            }
            let Zm = clean((K * z) / 1200)
            let Tm = clean(M - Zm)
            if chance(0.5) {
                return Raw(q: "Wie hoch ist der Zinsanteil der ersten Monatsrate?", story: "\(head) Monatsrate: \(eur(M)).", a: Zm, unit: "€",
                           steps: ["Jahreszinsen anfangs: \(pc(z)) von \(eur(K)) = \(eur((K * z) / 100))", "\(eur((K * z) / 100)) : 12 = \(eur(Zm))"], wrong: [Tm, clean((K * z) / 100), M])
            }
            return Raw(q: "Wie hoch ist der Tilgungsanteil der ersten Monatsrate?", story: "\(head) Monatsrate: \(eur(M)).", a: Tm, unit: "€",
                       steps: ["Jahreszinsen anfangs: \(pc(z)) von \(eur(K)) = \(eur((K * z) / 100))", "Zinsanteil: \(eur((K * z) / 100)) : 12 = \(eur(Zm))", "Tilgung: \(eur(M)) − \(eur(Zm)) = \(eur(Tm))"], wrong: [Zm, clean((K * t) / 100), M])
        }
    )

    static let bel = Skill(
        id: "bel", title: "Beleihung & Eigenkapital", sym: "60%", desc: "Rechnen wie in der Baufinanzierung",
        card: [
            .p("Bei Baufinanzierungen ermittelt die Bank den **Beleihungswert** – einen vorsichtig angesetzten, dauerhaft erzielbaren Wert der Immobilie. Bis zur **Beleihungsgrenze** (oft 60 % des Beleihungswerts) gilt ein Kredit als erstrangig gesichert."),
            .f("Max. erstrangiger Kredit = Beleihungswert · Beleihungsgrenze"),
            .f("Beleihungsauslauf = Darlehen : Beleihungswert · 100"),
            .f("Darlehensbedarf = Kaufpreis + Nebenkosten − Eigenkapital"),
            .tip("Kaufnebenkosten (Grunderwerbsteuer, Notar, Grundbuch, ggf. Makler) liegen je nach Bundesland und Makler bei rund 5–12 % des Kaufpreises. In den Aufgaben rechnen wir mit runden Werten."),
        ],
        gen: { lv in
            let k = lv == 1 ? pick(["ek", "nk"]) : lv == 2 ? pick(["grenze", "bedarf", "ek"]) : pick(["auslauf", "combo"])
            if k == "ek" {
                let P = 10000 * ri(15, 60)
                let q = pick(lv == 1 ? [10.0, 20, 25, 30] : [15.0, 35, 40])
                let E = clean((P * q) / 100)
                return Raw(q: "Wie viel Eigenkapital ist nötig?", story: "Kaufpreis einer Wohnung: \(eur(P)). Die Bank erwartet \(pc(q)) Eigenkapital.", a: E, unit: "€",
                           steps: pctSteps(q, P, "€"), wrong: [clean(P - E), clean(E * 10), clean(E / 2)])
            }
            if k == "nk" {
                let P = 10000 * ri(15, 60)
                let q = pick([10.0, 8, 12])
                let N = clean((P * q) / 100)
                return Raw(q: "Wie hoch sind die Gesamtkosten?", story: "Kaufpreis: \(eur(P)). Für Nebenkosten werden \(pc(q)) des Kaufpreises angesetzt.", a: clean(P + N), unit: "€",
                           steps: pctSteps(q, P, "€") + ["\(eur(P)) + \(eur(N)) = \(eur(P + N))"], wrong: [N, clean(P - N), clean(P + N * 10)])
            }
            if k == "grenze" {
                let W = 10000 * ri(15, 60)
                let g = pick([60.0, 60, 80, 70])
                let r = clean((W * g) / 100)
                return Raw(q: "Bis zu welchem Betrag ist ein Kredit erstrangig gesichert?", story: "Der Beleihungswert eines Hauses beträgt \(eur(W)), die Beleihungsgrenze \(pc(g)).", a: r, unit: "€",
                           steps: pctSteps(g, W, "€"), wrong: [clean(W - r), W, clean(r + W / 10)])
            }
            if k == "bedarf" {
                let P = 10000 * ri(20, 50)
                let E = 5000 * ri(6, 30)
                return Raw(q: "Wie hoch ist der Darlehensbedarf?", story: "Gesamtkosten (Kaufpreis und Nebenkosten): \(eur(P)). Der Kunde bringt \(eur(E)) Eigenkapital mit.", a: P - E, unit: "€",
                           steps: ["\(eur(P)) − \(eur(E)) = \(eur(P - E))"], wrong: [P + E, P - E - 10000, P - E + 5000])
            }
            if k == "auslauf" {
                let x = pick([[240000.0, 300000], [150000, 200000], [180000, 300000], [210000, 300000], [160000, 200000], [270000, 300000], [200000, 250000], [300000, 400000], [120000, 200000], [225000, 300000], [260000, 400000], [275000, 500000], [350000, 500000], [170000, 200000], [320000, 400000], [425000, 500000]])
                let (D, W) = (x[0], x[1])
                let r = clean((D / W) * 100)
                let (a, b) = reduceFrac(D, W)
                return Raw(q: "Wie hoch ist der Beleihungsauslauf?", story: "Ein Darlehen über \(eur(D)) ist durch eine Immobilie mit \(eur(W)) Beleihungswert gesichert.", a: r, unit: "%",
                           steps: ["\(eur(D)) von \(eur(W)) = \(js(a))/\(js(b))", "\(js(a))/\(js(b)) = \(js(r))/100 = \(pc(r))"], wrong: [clean(100 - r), clean(r + 10), clean(r - 5)])
            }
            let P = 50000 * ri(5, 9)
            let N = clean(P * 0.1)
            let E = 5000 * ri(10, 20)
            let D = P + N - E
            return Raw(q: "Wie hoch ist der Darlehensbedarf?", story: "Kaufpreis \(eur(P)), Nebenkosten 10 %, Eigenkapital \(eur(E)).", a: D, unit: "€",
                       steps: ["Nebenkosten: 10 % von \(eur(P)) = \(eur(N))", "Gesamtkosten: \(eur(P + N))", "\(eur(P + N)) − \(eur(E)) = \(eur(D))"], wrong: [P - E, D + N, P + N])
        }
    )

    static let unit = LearnUnit(id: "u11", title: "Kredite", desc: "Raten, Annuitäten und Beleihung – rechnen wie im Kreditgespräch.", color: "#9f1239", skills: [rate, ann, bel])
}
