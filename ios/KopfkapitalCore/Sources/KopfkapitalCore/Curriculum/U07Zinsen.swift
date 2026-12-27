import Foundation

// Einheit 7: Zinsrechnung (Port von u07-zinsen.js)

func pa(_ p: Double) -> String { "\(pc(p)) p.\u{00A0}a." }

enum U07 {
    static let zj = Skill(
        id: "zj", title: "Jahreszinsen", sym: "p.a.", desc: "Zinsen für ein Jahr",
        card: [
            .f("Jahreszinsen = Kapital · Zinssatz : 100"),
            .p("K = Kapital, p = Zinssatz pro Jahr („p. a.“ = per annum). Zinsen sind Prozentrechnung mit Zeit: Für ein Jahr sind sie einfach p % vom Kapital."),
            .ex("5.000 € zu 3 % für ein Jahr", ["1 % von 5.000 € = 50 €", "3 % = 3 · 50 € = 150 €"]),
            .tip("Ohne Zinseszins sind die Zinsen für mehrere Jahre einfach ein Vielfaches: Zinsen für 3 Jahre = 3 · Jahreszinsen."),
        ],
        gen: { lv in
            var K = 0.0, p = 0.0, n = 1.0
            var t = 0
            repeat {
                if lv == 1 { (K, p) = (pick([1000.0, 2000, 3000, 5000, 10000, 500, 800, 1500, 4000]), pick([1.0, 2, 3, 4, 5])) }
                else if lv == 2 {
                    (K, p) = (pick([2500.0, 4000, 6000, 12000, 7500, 1200, 25000, 8000]), pick([1.5, 2.5, 3.5, 0.5, 2, 3, 4]))
                    if chance(0.35) { n = pick([2.0, 3, 4, 5]) }
                } else { (K, p) = (pick([7200.0, 15000, 24000, 3600, 8400, 640, 12500, 4800, 16000]), pick([0.75, 1.25, 2.25, 3.75, 4.5, 1.8, 2.4])) }
                t += 1
            } while !isInt(clean((K * p * n) / 100)) && t < 400
            let Zj = clean((K * p) / 100)
            let Z = clean(Zj * n)
            let total = lv == 3 && chance(0.35)
            var list = ["Festgeld: \(eur(K)) zu \(pa(p))", "Ein Kunde hat \(eur(K)) auf dem Tagesgeldkonto zu \(pa(p))."]
            if p >= 3 { list.append("Ein Kredit über \(eur(K)) kostet \(pa(p)).") }
            let ctx = pick(list)
            var steps = pctSteps(p, K, "€")
            if n > 1 { steps.append("\(js(n)) Jahre: \(js(n)) · \(eur(Zj)) = \(eur(Z))") }
            if total {
                steps.append("Guthaben: \(eur(K)) + \(eur(Zj)) = \(eur(K + Zj))")
                return Raw(q: "Wie hoch ist das Guthaben nach einem Jahr?", story: "\(eur(K)) werden ein Jahr zu \(pa(p)) angelegt.", a: clean(K + Zj), unit: "€",
                           steps: steps, wrong: [Zj, clean(K + Zj * 10), clean(K + Zj / 10)])
            }
            return Raw(q: n > 1 ? "Wie hoch sind die Zinsen für \(js(n)) Jahre insgesamt (ohne Zinseszins)?" : "Wie hoch sind die Zinsen für ein Jahr?", story: ctx, a: Z, unit: "€",
                       steps: steps, wrong: [clean(Z * 10), clean(Z / 10), clean(Zj * (n + 1)), clean(K * (p + 1) / 100)])
        }
    )

    static let zm = Skill(
        id: "zm", title: "Monatszinsen", sym: "/12", desc: "Zinsen für einige Monate",
        card: [
            .f("Monatszinsen = K · p · Monate : (100 · 12)"),
            .ex("6.000 € zu 4 % für 3 Monate", ["Jahreszinsen: 4 % von 6.000 € = 240 €", "3 Monate = 1/4 Jahr", "240 € : 4 = 60 €"]),
            .table([["1 Monat", "1/12 Jahr"], ["2 Monate", "1/6 Jahr"], ["3 Monate", "1/4 Jahr"], ["4 Monate", "1/3 Jahr"], ["6 Monate", "1/2 Jahr"], ["8 Monate", "2/3 Jahr"], ["9 Monate", "3/4 Jahr"]]),
            .tip("Erst die Jahreszinsen, dann der passende Bruchteil des Jahres. Abkürzung: 12 % p. a. sind 1 % im Monat, 6 % p. a. sind 0,5 % im Monat."),
        ],
        gen: { lv in
            let Ms: [Double] = lv == 1 ? [6, 3, 12] : lv == 2 ? [1, 2, 4, 9, 8] : [5, 7, 10, 11]
            let Ps: [Double] = lv == 1 ? [1, 2, 3, 4, 5, 6] : lv == 2 ? [2, 3, 4, 6, 9, 10, 12] : [1.5, 2.5, 3, 4, 4.5, 6, 12]
            let Ks: [Double] = lv == 1 ? [1000, 2000, 4000, 5000, 6000, 8000, 10000, 12000, 1200, 2400, 3600, 4800] : [1200, 1800, 2400, 3000, 3600, 4800, 6000, 7200, 9600, 12000, 2000, 4000]
            var K = 0.0, p = 0.0, m = 0.0, Zj = 0.0, Z = 0.0
            var t = 0
            repeat {
                (K, p, m) = (pick(Ks), pick(Ps), pick(Ms))
                Zj = clean((K * p) / 100)
                Z = clean((Zj * m) / 12)
                t += 1
            } while (!isInt(Zj) || !(lv == 3 ? hasMaxDec(Z, 1) : isInt(Z)) || Z <= 0) && t < 600
            let (a, b) = reduceFrac(m, 12)
            let dispo = p >= 9
            let mon = m == 1 ? "Monat" : "Monate"
            var list: [String] = []
            if p <= 4.5 { list.append("Ein Kunde legt \(eur(K)) für \(js(m)) \(mon) zu \(pa(p)) an.") }
            if p >= 3 { list.append("Kredit: \(eur(K)) zu \(pa(p)), Laufzeit \(js(m)) \(mon).") }
            let story = dispo
                ? "Ein Kunde nutzt \(js(m)) \(mon) lang \(eur(K)) Dispokredit zu \(pa(p))."
                : pick(list)
            var steps = ["Jahreszinsen: \(pc(p)) von \(eur(K)) = \(eur(Zj))", "\(js(m)) \(mon) = \(a == b ? "1 Jahr" : "\(js(a))/\(js(b)) Jahr")"]
            if a != b { steps += partSteps(Zj, a, b) }
            return Raw(q: dispo ? "Wie viel Zinsen zahlt er?" : "Wie hoch sind die Zinsen?", story: story, a: Z, unit: "€",
                       steps: steps, wrong: [Zj, clean(Zj / m), clean(Z * 2), clean(Z + Zj / 12)])
        }
    )

    static let zt = Skill(
        id: "zt", title: "Zinstage zählen", sym: "30", desc: "Deutsche Zinsmethode 30/360",
        card: [
            .p("Banken rechnen bei vielen Geschäften mit der **deutschen (kaufmännischen) Zinsmethode 30/360**: Jeder Monat hat 30 Tage, das Jahr 360 Tage."),
            .f("Zinstage = (Monat₂ − Monat₁) · 30 + (Tag₂ − Tag₁)"),
            .ex("Vom 15.03. bis 10.07.", ["(7 − 3) · 30 = 120 Tage", "10 − 15 = −5 Tage", "120 − 5 = 115 Tage"]),
            .p("Der erste Tag zählt nicht mit, der letzte schon. Ein **31.** zählt wie der 30.: Vom 31.03. bis 15.05. sind es (5 − 3) · 30 + (15 − 30) = 45 Tage."),
            .p("Auch der **Februar** hat 30 Tage. Nur wenn der Zeitraum am 28. oder 29. Februar endet, zählst du genau bis zu diesem Tag."),
            .tip("Geht der Zeitraum über den Jahreswechsel, zählst du die Monate nach Dezember weiter (Januar = 13, Februar = 14 …)."),
        ],
        gen: { lv in
            // Tage nur bis 27: Beginn oder Ende am 28. Februar wird nicht überall gleich gezählt
            var d1 = 0.0, m1 = 0.0, d2 = 0.0, m2 = 0.0, cross = false
            if lv == 1 {
                if chance(0.5) {
                    m1 = ri(1, 12); m2 = m1
                    d1 = ri(1, 18)
                    d2 = ri(d1 + 3, 27)
                } else {
                    d1 = ri(1, 27); d2 = d1
                    m1 = ri(1, 9)
                    m2 = ri(m1 + 1, min(12, m1 + 6))
                }
            } else if lv == 2 {
                m1 = ri(1, 10)
                m2 = ri(m1 + 1, min(12, m1 + 5))
                d1 = ri(1, 25)
                d2 = ri(d1 + 1, 27)
            } else {
                let k = pick(["minus", "cross", "start31", "end31"])
                if k == "minus" {
                    m1 = ri(1, 9)
                    m2 = ri(m1 + 2, 12)
                    d2 = ri(1, 24)
                    d1 = ri(d2 + 2, 27)
                } else if k == "cross" {
                    cross = true
                    m1 = ri(9, 12)
                    m2 = ri(1, 4)
                    d1 = ri(1, 27)
                    d2 = ri(1, 27)
                } else if k == "start31" {
                    m1 = pick([1.0, 3, 5, 7, 8, 10])
                    m2 = ri(m1 + 1, min(12, m1 + 5))
                    d1 = 31
                    d2 = ri(1, 27)
                } else {
                    m2 = pick([3.0, 5, 7, 8, 10, 12])
                    m1 = ri(max(1, m2 - 5), m2 - 1)
                    d1 = ri(1, 27)
                    d2 = 31
                }
            }
            let q = "\(dateStr(d1, m1)) bis \(dateStr(d2, m2))\(cross ? " (Folgejahr)" : "")"
            var steps: [String] = []
            if d1 == 31 || d2 == 31 { steps.append("Der 31. zählt wie der 30.") }
            d1 = min(d1, 30)
            d2 = min(d2, 30)
            let mm = cross ? 12 - m1 + m2 : m2 - m1
            let days = mm * 30 + (d2 - d1)
            if cross { steps += ["Folgejahr: Monat \(js(m2)) + 12 = \(js(m2 + 12))", "Monate: (\(js(m2 + 12)) − \(js(m1))) · 30 = \(js(mm * 30)) Tage"] }
            else if mm != 0 { steps.append("Monate: (\(js(m2)) − \(js(m1))) · 30 = \(js(mm * 30)) Tage") }
            if d2 != d1 || mm == 0 { steps.append("Tage: \(js(d2)) − \(js(d1)) = \(fmt(d2 - d1))") }
            if mm != 0 && d2 != d1 { steps.append("\(js(mm * 30)) \(d2 - d1 >= 0 ? "+" : "−") \(js(abs(d2 - d1))) = \(js(days)) Tage") }
            else { steps.append("Zusammen: \(js(days)) Tage") }
            let w3 = abs(days - 30)
            return Raw(q: q, label: "Zinstage nach der deutschen Methode (30/360)",
                       a: days, unit: "Tage", steps: steps,
                       wrong: [days + 1, days - 1 > 0 ? days - 1 : days + 2, days + 30, w3 != 0 ? w3 : days + 60])
        }
    )

    static let ztz = Skill(
        id: "ztz", title: "Tageszinsen", sym: "360", desc: "Zinsen für einige Tage",
        card: [
            .f("Tageszinsen = K · p · Tage : (100 · 360)"),
            .ex("3.600 € zu 5 % für 40 Tage", ["Jahreszinsen: 5 % von 3.600 € = 180 €", "40 Tage = 1/9 Jahr", "180 € : 9 = 20 €"]),
            .tip("**Merksatz:** 6 % für 60 Tage = 1 % des Kapitals. Genauso: 4 % für 90 Tage, 3 % für 120 Tage, 12 % für 30 Tage."),
        ],
        gen: { lv in
            let Ts: [Double]? = lv == 1 ? [30, 60, 90, 180, 360] : lv == 2 ? [20, 40, 45, 72, 120, 240, 36, 15] : nil
            let Ps: [Double] = lv == 1 ? [1, 2, 3, 4, 5, 6, 12] : lv == 2 ? [2, 3, 4, 5, 6, 8, 9, 10, 12] : [2, 2.5, 3, 4, 4.5, 5, 6, 8, 9, 10, 12, 1.5]
            var K = 0.0, p = 0.0, d = 0.0, Z = 0.0
            var tries = 0
            let maxK: Double = lv == 3 ? 24000 : 12000
            repeat {
                p = pick(Ps)
                d = Ts != nil ? pick(Ts!) : pick([10.0, 12, 18, 24, 25, 27, 32, 48, 50, 54, 63, 75, 80, 84, 96, 100, 105, 108, 135, 144, 150, 160, 200, 210, 225, 270, 300])
                var cands: [Double] = []
                var k = 500.0
                while k <= maxK {
                    if jsRound(k * p * 100 * d) % 3_600_000 == 0 { cands.append(k) }
                    k += 100
                }
                K = cands.isEmpty ? 0 : pick(cands)
                Z = clean((K * p * d) / 36000)
                tries += 1
            } while (K == 0 || Z < 1 || Z > 2000 || !isInt(clean((K * p) / 100))) && tries < 200
            let Zj = clean((K * p) / 100)
            let (a, b) = reduceFrac(d, 360)
            let dispo = p >= 8
            var list: [String] = []
            if p <= 5 { list.append("Festgeld: \(eur(K)) für \(js(d)) Tage zu \(pa(p)).") }
            if p >= 3 { list.append("Ein Kredit über \(eur(K)) läuft \(js(d)) Tage zu \(pa(p)).") }
            let story = dispo
                ? "Ein Kunde überzieht sein Konto \(js(d)) Tage lang um \(eur(K)). Dispozins: \(pa(p))."
                : pick(list)
            var steps = ["Jahreszinsen: \(pc(p)) von \(eur(K)) = \(eur(Zj))", "\(js(d)) Tage = \(a == b ? "1 Jahr" : "\(js(a))/\(js(b)) Jahr")"]
            if a != b { steps += partSteps(Zj, a, b) }
            if abs(p * d - 360) < 1e-9 { steps.append("Merksatz: \(pc(p)) für \(js(d)) Tage = 1 % des Kapitals") }
            let z365 = (K * p * d) / 36500
            let w0 = clean(z365) != 0 && hasMaxDec(z365, 2) ? clean(z365) : clean(jsRound((Z + Zj / 12) * 100) / 100)
            return Raw(q: "Wie hoch sind die Zinsen? (30/360)", story: story, a: Z, unit: "€", steps: steps,
                       wrong: [w0, clean(Z * 2), Zj, clean(Z / 2)])
        }
    )

    static let unit = LearnUnit(id: "u7", title: "Zinsrechnung", desc: "Jahres-, Monats- und Tageszinsen nach der deutschen Zinsmethode.", color: "#b45309", skills: [zj, zm, zt, ztz])
}
