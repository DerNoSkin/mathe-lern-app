import Foundation

// Einheit 8: Zinsprofi (Port von u08-zinsprofi.js)

enum U08 {
    static let zzz = Skill(
        id: "zzz", title: "Zinszahl & Zinsteiler", sym: "#", desc: "Summarische Zinsrechnung",
        card: [
            .p("Bei der Abrechnung von Girokonten (Kontokorrent) rechnen Banken klassisch mit der **summarischen Zinsrechnung**: Für jeden Kontostand wird eine Zinszahl gebildet, alle Zinszahlen werden addiert und nur einmal durch den Zinsteiler geteilt."),
            .f("Zinszahl (#) = Kapital · Tage : 100"),
            .f("Zinsteiler = 360 : Zinssatz"),
            .f("Zinsen = Zinszahl : Zinsteiler"),
            .ex("4.500 € für 60 Tage zu 4 %", ["Zinszahl: 4.500 · 60 : 100 = 2.700", "Zinsteiler: 360 : 4 = 90", "Zinsen: 2.700 : 90 = 30 €"]),
            .table([["6 %", "Zinsteiler 60"], ["4 %", "90"], ["3 %", "120"], ["5 %", "72"], ["4,5 %", "80"], ["2 %", "180"]]),
        ],
        gen: { lv in
            if lv == 1 || (lv == 2 && chance(0.35)) {
                let p = lv == 1 ? pick([1.0, 2, 3, 4, 5, 6, 8, 9, 10, 12, 1.5, 4.5, 7.2]) : pick([1.5, 2.5, 4.5, 7.5, 0.5])
                let zt = clean(360 / p)
                let w3 = clean(365 / p) != 0 && hasMaxDec(365 / p, 2) ? clean(365 / p) : zt + 10
                return Raw(q: "Zinssatz \(pc(p))", label: "Wie groß ist der Zinsteiler?", a: zt,
                           steps: ["Zinsteiler = 360 : \(fmt(p)) = \(fmt(zt))"], wrong: [clean(100 / p), clean(zt * 2), clean(zt / 2), w3])
            }
            if lv == 2 {
                let k = ri(5, 120)
                let K = k * 100
                let d = pick([10.0, 20, 30, 40, 45, 50, 60, 90, 12, 15, 25])
                let zz = k * d
                return Raw(q: "\(eur(K)) für \(js(d)) Tage", label: "Berechne die Zinszahl", a: zz,
                           steps: ["Zinszahl = \(fmt(K)) · \(js(d)) : 100", "= \(js(k)) · \(js(d)) = \(fmt(zz))"], wrong: [zz * 10, clean(zz / 10), K * d])
            }
            // Stufe 3: Zinsen über Zinszahl
            var p = 0.0, zt = 0.0, Z = 0.0, d = 0.0, K = 0.0, zz = 0.0
            var t = 0
            repeat {
                p = pick([2.0, 3, 4, 5, 6, 8, 9, 12])
                zt = 360 / p
                Z = ri(5, 120)
                zz = Z * zt
                d = pick([10.0, 15, 20, 30, 36, 40, 45, 60, 72, 90, 120])
                K = (zz * 100) / d
                t += 1
            } while (!isInt(K / 100) || K < 500 || K > 50000) && t < 400
            if t >= 400 { (p, zt, Z, d, K, zz) = (4, 90, 30, 60, 4500, 2700) }
            if chance(0.4) {
                return Raw(q: "Zinszahl \(fmt(zz)) bei \(pc(p))", label: "Zinsen aus Zinszahl und Zinssatz", a: Z, unit: "€",
                           steps: ["Zinsteiler: 360 : \(js(p)) = \(js(zt))", "Zinsen: \(fmt(zz)) : \(js(zt)) = \(eur(Z))"], wrong: [clean((zz * p) / 100), Z * 2, Z + 10])
            }
            return Raw(q: "Wie hoch sind die Zinsen?", story: "Berechne die Zinsen mit der Zinszahl: \(eur(K)) für \(js(d)) Tage zu \(pa(p)).", a: Z, unit: "€",
                       steps: ["Zinszahl: \(fmt(K)) · \(js(d)) : 100 = \(fmt(zz))", "Zinsteiler: 360 : \(js(p)) = \(js(zt))", "Zinsen: \(fmt(zz)) : \(js(zt)) = \(eur(Z))"],
                       wrong: [Z * 2, Z + 10, clean(Z / 2)])
        }
    )

    struct KPT {
        let K: Double, p: Double, Zj: Double, Z: Double
        let unit: String
        let n: Double
    }

    /// Kapital, Zinssatz und Zeit so wählen, dass alle Werte glatt sind (lv 4: schwierigere Tage).
    static func pickKPT(_ lv: Int, _ mode: String) -> KPT {
        for _ in 0 ..< 600 {
            let K = pick([1000.0, 1200, 1500, 2000, 2400, 2500, 3000, 3600, 4000, 4800, 5000, 6000, 7200, 8000, 9000, 10000, 12000, 15000, 18000, 20000, 24000])
            let p = pick(mode == "p" && lv == 1 ? [1.0, 1.5, 2, 2.5, 3, 4, 5, 6] : mode == "k" ? [1.0, 1.5, 2, 2.5, 3, 4, 4.5, 5] : [1.0, 1.5, 2, 2.5, 3, 4, 4.5, 5, 6])
            let Zj = clean((K * p) / 100)
            if !isInt(Zj) { continue }
            let unit: String, n: Double, part: Double
            if lv == 1 { (unit, n) = ("y", 1) }
            else if lv == 2 { (unit, n) = ("m", pick([3.0, 6, 4, 9, 2, 8])) }
            else if lv == 3 { (unit, n) = ("d", pick([30.0, 45, 60, 72, 90, 120, 180, 50, 80, 20, 40, 240])) }
            else { (unit, n) = ("d", pick([20.0, 50, 72, 80, 100, 150, 200, 240])) }
            if unit == "y" { part = 1 }
            else if unit == "m" { part = n / 12 }
            else { part = n / 360 }
            let Z = clean(Zj * part)
            if !isInt(Z) || Z < 1 { continue }
            return KPT(K: K, p: p, Zj: Zj, Z: Z, unit: unit, n: n)
        }
        return KPT(K: 6000, p: 3, Zj: 180, Z: 90, unit: "m", n: 6)
    }

    static func timeTxt(_ unit: String, _ n: Double) -> String { unit == "y" ? "im Jahr" : unit == "m" ? "in \(js(n)) Monaten" : "in \(js(n)) Tagen" }

    static func upSteps(_ Z: Double, _ unit: String, _ n: Double, _ Zj: Double) -> [String] {
        if unit == "y" { return [] }
        let (a, b) = reduceFrac(n, unit == "m" ? 12 : 360)
        var S = ["\(js(n)) \(unit == "m" ? "Monate" : "Tage") = \(js(a))/\(js(b)) Jahr"]
        if a > 1 { S.append("1/\(js(b)) Jahr: \(eur(Z)) : \(js(a)) = \(eur(Z / a))") }
        S.append("Auf ein Jahr: \(eur(Z / a)) · \(js(b)) = \(eur(Zj))")
        return S
    }

    static let zp = Skill(
        id: "zp", title: "Zinssatz gesucht", sym: "p?", desc: "Welcher Zinssatz steckt dahinter?",
        card: [
            .f("Zinssatz = Jahreszinsen · 100 : Kapital"),
            .p("Bei kürzeren Laufzeiten rechnest du die Zinsen zuerst auf ein Jahr hoch. Dann schaust du, wie oft 1 % des Kapitals hineinpasst."),
            .ex("6.000 € bringen in 6 Monaten 90 € Zinsen", ["Auf ein Jahr: 90 € · 2 = 180 €", "1 % von 6.000 € = 60 €", "180 € : 60 € = 3 → 3 %"]),
        ],
        gen: { lv in
            let x = pickKPT(lv, "p")
            let (K, p, Zj, Z, unit, n) = (x.K, x.p, x.Zj, x.Z, x.unit, x.n)
            let steps = upSteps(Z, unit, n, Zj) + ["1 % von \(eur(K)) = \(eur(K / 100))", "\(eur(Zj)) : \(eur(K / 100)) = \(fmt(p)) → \(pc(p))"]
            let w = clean((Z * 100) / K)
            return Raw(q: "Wie hoch ist der Zinssatz pro Jahr?", story: "\(eur(K)) bringen \(timeTxt(unit, n)) \(eur(Z)) Zinsen.", a: p, unit: "%", steps: steps,
                       wrong: [w != p && hasMaxDec((Z * 100) / K, 2) ? w : p + 1, clean(p * 2), clean(p + 0.5)])
        }
    )

    static let zk = Skill(
        id: "zk", title: "Kapital gesucht", sym: "K?", desc: "Wie viel muss angelegt werden?",
        card: [
            .f("Kapital = Jahreszinsen · 100 : Zinssatz"),
            .ex("Bei 3 % gibt es 600 € Zinsen im Jahr", ["3 % = 600 €", "1 % = 200 €", "100 % = 20.000 €"]),
            .tip("Typische Kundenfrage: „Wie viel muss ich anlegen, damit ich 100 € Zinsen im Monat bekomme?“ – Erst auf ein Jahr hochrechnen (1.200 €), dann über 1 % zum Kapital."),
        ],
        gen: { lv in
            let x = pickKPT(lv, "k")
            let (K, p, Zj, Z, unit, n) = (x.K, x.p, x.Zj, x.Z, x.unit, x.n)
            var steps = upSteps(Z, unit, n, Zj) + ["\(pc(p)) = \(eur(Zj))"]
            // Halbe Prozente zuerst verdoppeln: 2,5 % = 225 € → 5 % = 450 €
            let f: Double = isInt(p) ? 1 : 2
            if f == 2 { steps.append("Verdoppeln: \(pc(2 * p)) = \(eur(2 * Zj))") }
            if p != 1 { steps.append("1 % = \(eur(f * Zj)) : \(fmt(f * p)) = \(eur(Zj / p))") }
            steps.append("100 % = 100 · \(eur(K / 100)) = \(eur(K))")
            // Typische Fehler: nicht hochgerechnet, nicht durch den Zinssatz geteilt
            let wrong = [unit == "y" ? clean(K / 10) : clean(jsRound((Z * 10000) / p) / 100), clean(Zj * 100), clean(K * 2)]
            let story = unit == "y"
                ? pick(["Ein Sparer erhält bei \(pa(p)) \(eur(Z)) Zinsen im Jahr.", "Ein Kunde möchte bei \(pa(p)) jedes Jahr \(eur(Z)) Zinsen bekommen."])
                : "Ein Festgeld zu \(pa(p)) bringt \(timeTxt(unit, n)) genau \(eur(Z)) Zinsen."
            return Raw(q: unit == "y" && story.contains("möchte") ? "Wie viel muss er anlegen?" : "Wie hoch ist das Kapital?", story: story, a: K, unit: "€", steps: steps, wrong: wrong)
        }
    )

    static let zd = Skill(
        id: "zd", title: "Laufzeit gesucht", sym: "t?", desc: "Wie lange muss es liegen?",
        card: [
            .f("Tage = Zinsen · 100 · 360 : (Kapital · Zinssatz)"),
            .p("Einfacher im Kopf: Berechne zuerst die Jahreszinsen. Welcher Bruchteil davon wird gesucht?"),
            .ex("6.000 € zu 4 % bringen 60 € Zinsen", ["Jahreszinsen: 240 €", "60 € von 240 € = 1/4 Jahr", "1/4 Jahr = 3 Monate = 90 Tage"]),
        ],
        gen: { lv in
            if lv == 3 && chance(0.4) {
                let K = pick([2000.0, 4000, 5000, 8000, 10000, 2500])
                let p = pick([2.0, 2.5, 3, 4, 5])
                let Zj = clean((K * p) / 100)
                let n = ri(2, 8)
                return Raw(q: "Wie viele Jahre dauert das?", story: "\(eur(K)) sollen auf \(eur(K + Zj * n)) wachsen (\(pa(p)), ohne Zinseszins).",
                           a: n, unit: "Jahre", steps: ["Zinsen: \(eur(K + Zj * n)) − \(eur(K)) = \(eur(Zj * n))", "Jahreszinsen: \(pc(p)) von \(eur(K)) = \(eur(Zj))", "\(eur(Zj * n)) : \(eur(Zj)) = \(js(n)) Jahre"],
                           wrong: [n + 1, n * 2, max(1, n - 1)])
            }
            let x = pickKPT(lv + 1, "d")
            let (K, p, Zj, Z, unit, n) = (x.K, x.p, x.Zj, x.Z, x.unit, x.n)
            let (a, b) = reduceFrac(Z, Zj)
            let asMonths = unit == "m"
            let res = n
            // Bruchteil des Jahres in Monate oder Tage umrechnen: 2/9 Jahr → 360 : 9 = 40, 2 · 40 = 80 Tage
            let T: Double = asMonths ? 12 : 360
            let word = asMonths ? "Monate" : "Tage"
            var steps = ["Jahreszinsen: \(pc(p)) von \(eur(K)) = \(eur(Zj))", "\(eur(Z)) von \(eur(Zj)) = \(js(a))/\(js(b)) Jahr"]
            if a == 1 { steps.append("\(js(T)) : \(js(b)) = \(js(res)) \(word)") }
            else { steps += ["1/\(js(b)) Jahr: \(js(T)) : \(js(b)) = \(js(T / b))", "\(js(a))/\(js(b)) Jahr: \(js(a)) · \(js(T / b)) = \(js(res)) \(word)"] }
            let w1 = abs(res - 30)
            let r365 = jsRound((res * 365) / 360)
            return Raw(q: asMonths ? "Wie viele Monate liegt das Geld?" : "Wie viele Tage liegt das Geld? (30/360)", story: "\(eur(K)) zu \(pa(p)) bringen \(eur(Z)) Zinsen.",
                       a: res, unit: asMonths ? "Monate" : "Tage",
                       steps: steps,
                       wrong: asMonths ? [res + 1, max(1, res - 1), res * 2] : [res + 30, w1 != 0 ? w1 : res + 60, r365 != res ? r365 : res + 5])
        }
    )

    static let unit = LearnUnit(id: "u8", title: "Zinsprofi", desc: "Zinszahl, Zinsteiler und die umgestellte Zinsformel.", color: "#4338ca", skills: [zzz, zp, zk, zd])
}
