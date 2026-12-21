import Foundation

// Einheit 9: Sparen & Anlegen (Port von u09-anlegen.js)

enum U09 {
    static let zz = Skill(
        id: "zz", title: "Zinseszins", sym: "q²", desc: "Zinsen auf Zinsen",
        card: [
            .p("Beim **Zinseszins** werden die Zinsen am Jahresende dem Kapital zugeschlagen und im nächsten Jahr mitverzinst."),
            .f("Endkapital = Kapital · qⁿ   mit q = 1 + p/100"),
            .ex("1.000 € zu 10 % für 2 Jahre", ["Jahr 1: 1.000 € + 100 € = 1.100 €", "Jahr 2: 1.100 € + 110 € = 1.210 €"]),
            .tip("Im Kopf rechnest du am besten Jahr für Jahr: Kapital plus p %."),
        ],
        gen: { lv in
            var K: Double, p: Double, n: Double
            var ask = "end"
            if lv == 1 {
                let x = pick([[1000.0, 10], [2000, 10], [5000, 10], [10000, 10], [1000, 5], [2000, 5], [4000, 5], [10000, 5], [20000, 10]])
                (K, p) = (x[0], x[1])
                n = 2
            } else if lv == 2 {
                let x = pick([[10000.0, 2], [10000, 3], [10000, 4], [5000, 4], [20000, 3], [50000, 2], [5000, 2], [10000, 1]])
                (K, p) = (x[0], x[1])
                n = 2
                if chance(0.35) { ask = "z2" }
            } else {
                let x = pick([[1000.0, 10, 3], [2000, 10, 3], [10000, 10, 3], [8000, 5, 3], [4000, 5, 3], [20000, 5, 3], [10000, 5, 3]])
                (K, p, n) = (x[0], x[1], x[2])
                if chance(0.3) { ask = "sum" }
            }
            var steps: [String] = []
            var k = K
            var yearZ: [Double] = []
            for i in 1 ... Int(n) {
                let z = clean((k * p) / 100)
                yearZ.append(z)
                steps.append("Jahr \(i): \(eur(k)) + \(eur(z)) = \(eur(k + z))")
                k = clean(k + z)
            }
            if ask == "z2" {
                return Raw(q: "Wie viel Zinsen gibt es im 2. Jahr?", story: "\(eur(K)) werden mit Zinseszins zu \(pa(p)) angelegt.", a: yearZ[1], unit: "€",
                           steps: [steps[0], "Zinsen im 2. Jahr: \(pc(p)) von \(eur(K + yearZ[0])) = \(eur(yearZ[1]))"],
                           wrong: [yearZ[0], clean(yearZ[0] * 2), clean(yearZ[1] + yearZ[0])])
            }
            if ask == "sum" {
                let total = clean(k - K)
                return Raw(q: "Wie viel Zinsen sind es insgesamt?", story: "\(eur(K)) liegen \(js(n)) Jahre mit Zinseszins zu \(pa(p)).", a: total, unit: "€",
                           steps: steps + ["Zinsen insgesamt: \(eur(k)) − \(eur(K)) = \(eur(total))"],
                           wrong: [clean(yearZ[0] * n), k, clean(total + yearZ[0])])
            }
            return Raw(q: "Wie hoch ist das Endkapital?", story: "\(eur(K)) werden \(js(n)) Jahre zu \(pa(p)) mit Zinseszins angelegt.", a: k, unit: "€",
                       steps: steps, wrong: [clean(K + yearZ[0] * n), clean(k + yearZ[0]), clean(k - yearZ[0] / 10)])
        }
    )

    static let r72 = Skill(
        id: "r72", title: "72er-Regel & Realzins", sym: "72", desc: "Faustregeln für Anleger",
        card: [
            .p("Die **72er-Regel** ist eine Faustformel: Teile 72 durch den Zinssatz – das Ergebnis ist ungefähr die Zahl der Jahre, bis sich ein Kapital mit Zinseszins verdoppelt."),
            .f("Verdopplungszeit ≈ 72 : Zinssatz"),
            .p("Der **Realzins** zeigt, was nach Abzug der Inflation übrig bleibt."),
            .f("Realzins ≈ Nominalzins − Inflationsrate"),
            .tip("Die 72er-Regel funktioniert auch rückwärts – und für die Inflation: Bei 2 % Inflation halbiert sich die Kaufkraft in etwa 36 Jahren."),
        ],
        gen: { lv in
            let k = lv == 1 ? "dbl" : lv == 2 ? pick(["dbl", "inv", "inv"]) : pick(["real", "real", "half", "inv"])
            if k == "dbl" {
                let p = lv == 1 ? pick([6.0, 8, 9, 12]) : pick([2.0, 3, 4, 6, 8])
                return Raw(q: "Nach wie vielen Jahren hat es sich ungefähr verdoppelt? (72er-Regel)", story: "Ein Kapital wird zu \(pa(p)) mit Zinseszins angelegt.",
                           a: 72 / p, unit: "Jahre", steps: ["72 : \(js(p)) = \(js(72 / p)) Jahre"],
                           wrong: [100 / p == jsRound(100 / p) ? 100 / p : 72 / p + 2, 72 / p + 6, (72 / p) * 2])
            }
            if k == "inv" {
                let y = pick([6.0, 8, 9, 12, 18, 24])
                return Raw(q: "Welcher Zinssatz ist dafür ungefähr nötig? (72er-Regel)", story: "Ein Kunde möchte, dass sich sein Geld in \(js(y)) Jahren verdoppelt.",
                           a: 72 / y, unit: "%", steps: ["72 : \(js(y)) = \(pc(72 / y))"],
                           wrong: [clean(100 / y) != 0 && hasMaxDec(100 / y, 1) ? clean(100 / y) : 72 / y + 1, 72 / y + 2, (72 / y) * 2])
            }
            if k == "half" {
                let i = pick([2.0, 3, 4, 6])
                return Raw(q: "Nach wie vielen Jahren hat sich die Kaufkraft ungefähr halbiert?", story: "Die Inflationsrate liegt dauerhaft bei \(pc(i)).",
                           a: 72 / i, unit: "Jahre", steps: ["72er-Regel: 72 : \(js(i)) = \(js(72 / i)) Jahre"],
                           wrong: [72 / i + 6, (72 / i) * 2, 50 / i == jsRound(50 / i) ? 50 / i : 72 / i - 2])
            }
            let nom = pick([1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5])
            let inf = pick([1.0, 1.5, 2, 2.5, 3])
            let real = clean(nom - inf)
            let story = "Ein Sparbrief bringt \(pc(nom)) Zinsen, die Inflation liegt bei \(pc(inf))."
            let steps = ["\(pc(nom)) − \(pc(inf)) = \(real < 0 ? "−" : "")\(pc(abs(real)))"]
            if real < 0 {
                let opts = shuffle([real, -real, clean(nom + inf), clean(real - 1)])
                return Raw(q: "Wie hoch ist der Realzins ungefähr?", story: story, a: real, steps: steps + ["Negativ: Das Geld verliert real an Kaufkraft."],
                           options: opts.map { ($0 < 0 ? "−" : $0 > 0 ? "+" : "±") + pc(abs($0)) }, correct: opts.firstIndex(of: real))
            }
            let w2 = clean(nom / inf) != 0 && hasMaxDec(nom / inf, 2) ? clean(nom / inf) : clean(real + 0.5)
            return Raw(q: "Wie hoch ist der Realzins ungefähr?", story: story, a: real, unit: "%", steps: steps, wrong: [clean(nom + inf), clean(real + 1), w2])
        }
    )

    static func aktGen(_ lv: Int) -> Raw {
        let k = lv == 1 ? pick(["kw", "div"]) : lv == 2 ? pick(["rend", "gain", "kwd"]) : pick(["fee", "inv", "gain", "rend"])
        if k == "kw" || k == "kwd" {
            let n = pick(k == "kw" ? [10.0, 20, 25, 40, 50, 100, 200] : [10.0, 20, 40, 50, 100, 150, 200])
            let price = k == "kw" ? ri(5, 120) : clean(ri(5, 80) + pick([0.5, 0.25, 0.4, 0.2, 0.75]))
            let r = clean(n * price)
            if !hasMaxDec(r, 2) { return aktGen(lv) }
            return Raw(q: "Wie hoch ist der Kurswert?", story: "Ein Kunde kauft \(js(n)) Aktien zum Kurs von \(eur(price)).", a: r, unit: "€",
                       steps: ["\(js(n)) · \(eur(price)) = \(eur(r))"], wrong: [clean(r * 10), clean(r / 10), clean(r + price)])
        }
        if k == "div" {
            let n = pick([100.0, 200, 50, 300, 500, 40])
            let d = pick([0.5, 1, 1.5, 2, 2.5, 3, 1.2, 0.8])
            let r = clean(n * d)
            return Raw(q: "Wie viel Dividende erhält er insgesamt (vor Steuern)?", story: "Ein Anleger hat \(js(n)) Aktien. Die Dividende beträgt \(eur(d)) je Aktie.", a: r, unit: "€",
                       steps: ["\(js(n)) · \(eur(d)) = \(eur(r))"], wrong: [clean(r * 10), clean(r / 10), clean(r + n)])
        }
        if k == "rend" || k == "inv" {
            var d = 0.0, rd = 0.0, price = 0.0
            var t = 0
            repeat {
                d = pick([1, 1.2, 1.5, 2, 2.4, 3, 4, 0.8, 0.6])
                rd = pick([2, 2.5, 3, 4, 5, 6, 8])
                price = clean((d * 100) / rd)
                t += 1
            } while (!hasMaxDec(price, 2) || price < 8) && t < 200
            if k == "rend" {
                let w2 = clean(price / d) != 0 && hasMaxDec(price / d, 1) ? clean(price / d) : rd + 1
                return Raw(q: "Wie hoch ist die Dividendenrendite?", story: "Eine Aktie notiert bei \(eur(price)) und zahlt \(eur(d)) Dividende.", a: rd, unit: "%",
                           steps: ["\(eur(d)) von \(eur(price)) = \(fmt(d / price))", "= \(pc(rd))"], wrong: [clean(rd * 2), clean(rd / 2), w2])
            }
            // Abweichung von der Web-Version (dort auf Cent gerundet: „3 € : 8 = 0,38 €“, dann „100 % = 37,50 €“)
            let onePct = hasMaxDec(d / rd, 2) ? eur(d / rd) : fmt(d / rd) + NB + "€"
            return Raw(q: "Wie hoch ist der Aktienkurs?", story: "Eine Aktie zahlt \(eur(d)) Dividende. Das entspricht einer Dividendenrendite von \(pc(rd)).", a: price, unit: "€",
                       steps: ["\(pc(rd)) = \(eur(d))", "1 % = \(eur(d)) : \(fmt(rd)) = \(onePct)", "100 % = \(eur(price))"],
                       wrong: [clean(price * 2), clean(price / 2), clean(d * rd)])
        }
        if k == "gain" {
            let n = pick([20.0, 50, 100, 200, 25, 40])
            let buy = ri(10, 90)
            let up = chance(0.7)
            let diff = pick([2.0, 3, 4, 5, 6, 8, 10, 1.5, 2.5])
            let sell = clean(up ? buy + diff : buy - diff)
            let r = clean(n * diff)
            return Raw(q: "Wie hoch ist der \(up ? "Gewinn" : "Verlust") (ohne Gebühren)?", story: "\(js(n)) Aktien wurden zu \(eur(buy)) gekauft und zu \(eur(sell)) verkauft.", a: r, unit: "€",
                       steps: ["Differenz je Aktie: \(eur(abs(sell - buy)))", "\(js(n)) · \(eur(diff)) = \(eur(r))"], wrong: [clean(n * sell), clean(r * 10), clean(diff)])
        }
        let kw = pick([1000.0, 2000, 2400, 3000, 4000, 5000, 6000, 8000, 10000])
        let prov = pick([1, 0.5, 0.25])
        let fee = clean((kw * prov) / 100)
        return Raw(q: "Wie viel kostet der Kauf insgesamt?", story: "Kurswert einer Aktienorder: \(eur(kw)). Die Bank berechnet \(pc(prov)) Provision.", a: clean(kw + fee), unit: "€",
                   steps: pctSteps(prov, kw, "€") + ["\(eur(kw)) + \(eur(fee)) = \(eur(kw + fee))"], wrong: [fee, clean(kw - fee), clean(kw + fee * 10)])
    }

    static let akt = Skill(
        id: "akt", title: "Aktien", icon: "chart", desc: "Kurswert, Dividende, Rendite",
        card: [
            .f("Kurswert = Stückzahl · Kurs"),
            .f("Dividendenrendite = Dividende : Kurs · 100"),
            .ex("Dividende 2 €, Kurs 50 €", ["2 € von 50 € = 4/100", "Dividendenrendite: 4 %"]),
            .tip("Die Dividendenrendite ist nichts anderes als ein Prozentsatz – das kennst du schon aus der Prozentrechnung."),
            .p("Gewinn oder Verlust = Stückzahl · (Verkaufskurs − Kaufkurs). Gebühren kommen in der Praxis noch dazu."),
        ],
        gen: aktGen
    )

    static func anlGen(_ lv: Int) -> Raw {
        let k = lv == 1 ? pick(["kw", "kup"]) : lv == 2 ? pick(["kwh", "kupd", "kw2"]) : pick(["lv", "lv", "gain"])
        if k == "kw" || k == "kwh" || k == "kw2" {
            let N = k == "kw2" ? pick([2500.0, 1500, 7500, 2000, 4000]) : pick([1000.0, 5000, 10000, 2000, 20000])
            let kurs = k == "kw" ? pick([95.0, 96, 97, 98, 99, 101, 102, 103, 104, 105]) : pick([99.5, 100.5, 97.5, 101.5, 98.5, 102, 96, 103])
            let r = clean((N * kurs) / 100)
            let diff = clean(abs(kurs - 100))
            return Raw(q: "Wie hoch ist der Kurswert?", story: "Eine Anleihe mit \(eur(N)) Nennwert notiert bei \(pc(kurs)).", a: r, unit: "€",
                       steps: ["\(pc(kurs)) von \(eur(N))", "\(pc(diff)) von \(eur(N)) = \(eur((N * diff) / 100))", "\(eur(N)) \(kurs < 100 ? "−" : "+") \(eur((N * diff) / 100)) = \(eur(r))"],
                       wrong: [clean(N - (N * diff) / 100 == r ? N + (N * diff) / 100 : N - (N * diff) / 100), clean(N * kurs), N])
        }
        if k == "kup" || k == "kupd" {
            let N = pick([1000.0, 5000, 10000, 2000, 20000, 6000, 4000])
            let c = k == "kup" ? pick([1.0, 2, 3, 4, 5]) : pick([2.5, 1.5, 3.5, 4.5, 0.5, 1.25])
            let r = clean((N * c) / 100)
            if !hasMaxDec(r, 2) { return anlGen(lv) }
            return Raw(q: "Wie viel Zinsen zahlt sie pro Jahr?", story: "Eine Anleihe über \(eur(N)) Nennwert hat einen Kupon von \(pc(c)).", a: r, unit: "€",
                       steps: pctSteps(c, N, "€"), wrong: [clean(r * 10), clean(r / 10), clean(r * 2)])
        }
        if k == "lv" {
            let x = pick([[3.0, 75], [4, 80], [2, 80], [5, 125], [6, 120], [4.5, 90], [3, 120], [2.4, 80], [3, 60], [4, 50], [2, 50], [1.5, 75]])
            let (c, kurs) = (x[0], x[1])
            let r = clean((c / kurs) * 100)
            return Raw(q: "Wie hoch ist die laufende Verzinsung?", story: "Eine Anleihe mit \(pc(c)) Kupon notiert bei \(pc(kurs)).", a: r, unit: "%",
                       steps: ["\(fmt(c)) : \(fmt(kurs)) · 100", "= \(fmt(c)) von \(fmt(kurs)) = \(pc(r))"], wrong: [c, clean((c * kurs) / 100), clean(r + 1)])
        }
        let N = pick([5000.0, 10000, 2000, 4000])
        let buy = pick([95.0, 96, 97, 98, 99, 94])
        let r = clean((N * (100 - buy)) / 100)
        return Raw(q: "Wie hoch ist der Kursgewinn?",
                   story: "Ein Kunde kauft eine Anleihe mit \(eur(N)) Nennwert zum Kurs von \(pc(buy)) und hält sie bis zur Fälligkeit (Rückzahlung zu 100 %).", a: r, unit: "€",
                   steps: ["Rückzahlung: \(eur(N))", "Kaufpreis: \(pc(buy)) von \(eur(N)) = \(eur((N * buy) / 100))", "Kursgewinn: \(eur(r))"],
                   wrong: [clean(r * 10), clean((N * buy) / 100), clean(r * 2)])
    }

    static let anl = Skill(
        id: "anl", title: "Anleihen", icon: "doc", desc: "Kurswert, Kupon, laufende Verzinsung",
        card: [
            .p("Anleihekurse werden in **Prozent vom Nennwert** angegeben. Der **Kupon** ist der feste Zinssatz – immer bezogen auf den Nennwert, nicht auf den Kurs."),
            .f("Kurswert = Nennwert · Kurs : 100"),
            .f("Laufende Verzinsung = Kupon : Kurs · 100"),
            .ex("Nennwert 5.000 €, Kurs 98 %", ["98 % von 5.000 €", "= 5.000 € − 2 % (100 €) = 4.900 €"]),
            .tip("Notiert eine Anleihe unter 100 %, ist ihre laufende Verzinsung höher als der Kupon – und umgekehrt."),
        ],
        gen: anlGen
    )

    static let unit = LearnUnit(id: "u9", title: "Sparen & Anlegen", desc: "Zinseszins, Faustregeln, Aktien und Anleihen.", color: "#047857", skills: [zz, r72, akt, anl])
}
