import Foundation

// Einheit 3: Euro & Cent (Port von u03-euro.js)

enum U03 {
    static func cents(_ x: Double) -> Double { jsRound(x * 100) }

    static func eaddSteps(_ list: [Double]) -> [String] {
        let E = list.map { floor($0 + 1e-9) }
        let C = list.map { cents($0) % 100 }
        let se = E.reduce(0, +)
        let sc = C.reduce(0, +)
        let total = clean(list.reduce(0, +))
        var S = ["Euro: \(E.map { fmt($0) }.joined(separator: " + ")) = \(fmt(se)) €"]
        if sc > 0 { S.append("Cent: \(C.map { js($0) }.joined(separator: " + ")) = \(js(sc)) ct\(sc >= 100 ? " = \(eur(sc / 100))" : "")") }
        S.append("Zusammen: \(eur(total))")
        return S
    }

    static let eadd = Skill(
        id: "eadd", title: "Beträge addieren", sym: "€+", desc: "Euro und Cent getrennt",
        card: [
            .p("Bei Geldbeträgen rechnest du **Euro und Cent getrennt** und fasst am Ende zusammen. 100 Cent = 1 Euro."),
            .ex("23,40 € + 18,75 €", ["Euro: 23 + 18 = 41 €", "Cent: 40 + 75 = 115 ct = 1,15 €", "Zusammen: 42,15 €"]),
            .tip("Krumme Beträge runden: 4,95 € + 12,49 € = 5 € + 12,50 € − 0,06 € = 17,44 €."),
        ],
        gen: { lv in
            var list: [Double]
            if lv == 1 {
                repeat { list = [ri(2, 45) + pick([0, 0.5]), ri(2, 45) + pick([0, 0.5])] } while isInt(list[0]) && isInt(list[1])
            } else if lv == 2 {
                list = [clean(ri(10, 79) + ri(1, 19) * 0.05), clean(ri(5, 49) + ri(1, 19) * 0.05)]
            } else if chance(0.5) {
                list = [clean(ri(2, 30) + ri(1, 19) * 0.05), clean(ri(2, 30) + ri(1, 19) * 0.05), clean(ri(2, 30) + ri(0, 19) * 0.05)]
            } else {
                list = [clean(ri(100, 499) + ri(1, 19) * 0.05), clean(ri(50, 399) + ri(1, 19) * 0.05)]
            }
            let total = clean(list.reduce(0, +))
            let expr = list.map { eur($0) }.joined(separator: " + ")
            var base = Raw(q: "", a: total, unit: "€", steps: eaddSteps(list), wrong: [clean(total - 1), clean(total + 1), clean(total + 0.1), clean(total - 0.1)])
            if chance(0.3) {
                base.story = list.count == 3 ? "Auf dem Konto gehen drei Beträge ein: \(list.map { eur($0) }.joined(separator: ", "))." : "Ein Kunde zahlt \(eur(list[0])) und \(eur(list[1])) ein."
                base.q = "Wie viel ist das zusammen?"
                return base
            }
            base.q = expr
            base.expr = true
            return base
        }
    )

    static let chg = Skill(
        id: "chg", title: "Wechselgeld", sym: "€−", desc: "Rückgeld durch Ergänzen",
        card: [
            .p("Wechselgeld berechnest du am sichersten durch **Ergänzen**: Vom Preis aus zählst du hoch – erst bis zum vollen Euro, dann bis zum Zehner, dann bis zum gezahlten Betrag."),
            .ex("50 € − 23,45 €", ["23,45 € + 0,55 € = 24 €", "24 € + 6 € = 30 €", "30 € + 20 € = 50 €", "Rückgeld: 0,55 € + 6 € + 20 € = 26,55 €"]),
            .tip("So machen es Kassierer: Sie legen das Rückgeld Stück für Stück hin und zählen dabei bis zum gezahlten Betrag hoch."),
        ],
        gen: { lv in
            var paid: Double, price: Double
            if lv == 1 {
                paid = pick([10.0, 20, 50])
                repeat { price = ri(1, paid - 1) + pick([0, 0.5]) } while price >= paid
            } else if lv == 2 {
                paid = pick([20.0, 50, 100])
                price = clean(ri(jsRound(paid / 5), paid - 1) + ri(1, 19) * 0.05)
            } else {
                paid = pick([100.0, 200, 500])
                repeat { price = clean(ri(jsRound(paid / 5), paid - 1) + ri(1, 99) / 100) } while cents(price) % 10 == 0
            }
            let r = clean(paid - price)
            var base = Raw(q: "", a: r, unit: "€", steps: changeSteps(price, paid), wrong: [clean(r + 1), clean(r - 1), clean(r + (lv == 1 ? 0.5 : 0.1)), clean(r + 10)].filter { $0 > 0 })
            if chance(0.5) {
                base.q = "\(eur(paid)) − \(eur(price))"
                base.expr = true
                return base
            }
            base.story = pick([
                "Ein Kunde bezahlt \(eur(price)) mit einem \(js(paid))-€-Schein.",
                price <= 30 ? "Am Schalter fallen \(eur(price)) Gebühren an. Die Kundin gibt \(eur(paid))." : "Eine Kundin zahlt am Schalter \(eur(price)) bar und gibt \(eur(paid)).",
                "Eine Rechnung über \(eur(price)) wird mit \(eur(paid)) bar bezahlt.",
            ])
            base.q = "Wie viel Rückgeld gibt es?"
            return base
        }
    )

    /// 0,3 · 80 wie auf der Karte: ohne Komma rechnen, dann das Komma setzen.
    static func commaSteps(_ f: Double, _ n: Double) -> [String] {
        if f == 0.15 { return ["0,1 · \(fmt(n)) = \(fmt(n / 10))", "0,05 · \(fmt(n)) = die Hälfte davon = \(fmt(n / 20))", "\(fmt(n / 10)) + \(fmt(n / 20)) = \(fmt(f * n))"] }
        if ![0.2, 0.3, 0.8, 0.06].contains(f) { return mulSteps(f, n) }
        let m: Double = f == 0.06 ? 100 : 10
        let k = jsRound(f * m)
        return ["\(js(k)) · \(fmt(n)) = \(fmt(k * n))", "\(m == 10 ? "Eine Nachkommastelle" : "Zwei Nachkommastellen") → \(fmt(f * n))"]
    }

    static let dmul = Skill(
        id: "dmul", title: "Kommazahlen malnehmen", sym: "0,5", desc: "Faktoren mit Komma",
        card: [
            .p("Rechne zuerst ohne Komma und setze es danach: Das Ergebnis hat so viele Nachkommastellen wie beide Faktoren zusammen."),
            .ex("0,3 · 40", ["3 · 40 = 120", "Eine Nachkommastelle → 12"]),
            .table([["· 0,5", "halbieren"], ["· 0,25", "vierteln"], ["· 0,1", "durch 10"], ["· 0,2", "mal 2, durch 10"], ["· 1,5", "plus die Hälfte"], ["· 0,75", "drei Viertel"]]),
            .tip("Zerlege Faktoren über 1: 1,2 · 35 = 35 + 0,2 · 35 = 35 + 7 = 42."),
        ],
        gen: { lv in
            var f: Double, n: Double
            if lv == 1 {
                let k = pick(["0.5", "0.1", "0.25", "10"])
                if k == "0.5" { (f, n) = (0.5, ri(12, 98)) }
                else if k == "0.1" { (f, n) = (0.1, ri(5, 99) * 10) }
                else if k == "0.25" { (f, n) = (0.25, 4 * ri(3, 24)) }
                else {
                    let x = clean(ri(1, 9) + ri(1, 99) / 100)
                    let m = pick([10.0, 100])
                    let r = clean(x * m)
                    return Raw(q: "\(fmt(x)) · \(js(m))", a: r, expr: true,
                               steps: ["· \(js(m)) → Komma \(m == 10 ? "eine Stelle" : "zwei Stellen") nach rechts", "\(fmt(x)) · \(js(m)) = \(fmt(r))"],
                               wrong: [clean(r * 10), clean(r / 10), clean(x * (m == 10 ? 100 : 10))])
                }
            } else if lv == 2 {
                (f, n) = pick([
                    { (1.5, 2 * ri(6, 49)) },
                    { (2.5, 2 * ri(2, 24)) },
                    { (0.2, 5 * ri(3, 19)) },
                    { (0.3, 10 * ri(2, 9)) },
                    { (0.75, 4 * ri(3, 24)) },
                ] as [() -> (Double, Double)])()
            } else {
                (f, n) = pick([
                    { (1.2, 5 * ri(3, 19)) },
                    { (0.8, 5 * ri(3, 19)) },
                    { (1.25, 4 * ri(3, 24)) },
                    { (0.15, 20 * ri(2, 20)) },
                    { (2.4, 5 * ri(2, 10)) },
                    { (0.06, 50 * ri(2, 18)) },
                ] as [() -> (Double, Double)])()
            }
            let r = clean(f * n)
            let alt = clean(abs(r - 1))
            return Raw(q: "\(fmt(f)) · \(fmt(n))", a: r, expr: true, steps: commaSteps(f, n),
                       wrong: [clean(r * 10), clean(r / 10), clean(r + n), alt != 0 ? alt : clean(r + 1)])
        }
    )

    static let ddiv = Skill(
        id: "ddiv", title: "Beträge teilen", sym: "€÷", desc: "Raten und Aufteilungen",
        card: [
            .p("Teilen von Beträgen kommt ständig vor: Monatsraten, Aufteilungen, Beträge pro Monat."),
            .ex("4.500 € : 6", ["4.500 € = 4.200 € + 300 €", "4.200 € : 6 = 700 €", "300 € : 6 = 50 €", "700 € + 50 € = 750 €"]),
            .tip("Durch 4 teilen = zweimal halbieren. Durch 5 teilen = verdoppeln und durch 10 teilen."),
        ],
        gen: { lv in
            var d: Double, r: Double
            if lv == 1 {
                d = pick([2.0, 4, 5, 10])
                r = pick([5.0, 10]) * ri(3, 60)
            } else if lv == 2 {
                d = pick([2.0, 4, 3, 5])
                if d == 2 { r = ri(5, 199) + 0.5 }
                else if d == 4 { r = ri(5, 199) + pick([0.25, 0.5, 0.75]) }
                else if d == 3 { r = ri(2, 99) + pick([0.5, 0, 0.25]) }
                else { r = ri(5, 199) + pick([0.2, 0.4, 0.6, 0.8]) }
            } else {
                d = pick([12.0, 6, 8, 9, 24])
                r = pick([25.0, 50, 75, 100, 125, 150, 175, 200, 225, 250, 300, 350, 375, 400, 450, 500, 600, 750])
            }
            r = clean(r)
            let x = clean(r * d)
            var base = Raw(q: "", a: r, unit: "€", steps: divSteps(x, d, "€"), wrong: [clean(r * 2), clean(r + 10), clean(r - 0.5 > 0 ? r - 0.5 : r + 0.5), clean(x / (d + 1))])
            if chance(0.5) {
                base.q = "\(eur(x)) : \(js(d))"
                base.expr = true
                return base
            }
            base.story = d == 12
                ? pick(["Ein Jahresbeitrag von \(eur(x)) wird monatlich gezahlt.", "Ein Kredit über \(eur(x)) wird in 12 gleichen Monatsraten getilgt (ohne Zinsen)."])
                : d == 24
                ? "Ein Kredit über \(eur(x)) wird in 24 gleichen Raten getilgt (ohne Zinsen)."
                : pick(["Eine Rechnung über \(eur(x)) wird auf \(js(d)) Personen aufgeteilt.", "\(eur(x)) werden gleichmäßig auf \(js(d)) Konten verteilt."])
            base.q = d == 12 || d == 24 ? "Wie hoch ist eine Rate?" : "Wie hoch ist ein Anteil?"
            return base
        }
    )

    static let unit = LearnUnit(id: "u3", title: "Euro & Cent", desc: "Geldbeträge sicher addieren, Wechselgeld geben, Raten berechnen.", color: "#c2410c", skills: [eadd, chg, dmul, ddiv])
}
