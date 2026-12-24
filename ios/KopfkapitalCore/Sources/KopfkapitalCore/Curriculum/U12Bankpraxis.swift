import Foundation

// Einheit 12: Bankpraxis (Port von u12-bankpraxis.js)

enum U12 {
    /// Wie viel Prozent sind W von G? Als bekannter Bruch, sonst über 10 %, 5 % oder 1 %.
    static func share(_ W: Double, _ G: Double) -> [String] {
        let (a, b) = reduceFrac(W, G)
        let p = clean((W / G) * 100)
        if b == 2 { return ["\(eur(W)) sind die Hälfte von \(eur(G)), also \(pc(p))"] }
        if b <= 8 { return ["\(eur(W)) von \(eur(G)) = \(js(a))/\(js(b))", "\(js(a))/\(js(b)) = \(pc(p))"] }
        if p == 5 { return ["10 % von \(eur(G)) = \(eur(G / 10))", "\(eur(W)) sind die Hälfte davon, also \(pc(p))"] }
        let t: Double = p % 10 == 0 ? 10 : p % 5 == 0 ? 5 : 1
        let part = clean((G * t) / 100)
        if p == t { return ["\(pc(t)) von \(eur(G)) = \(eur(part))"] }
        if t == 1 { return ["1 % von \(eur(G)) = \(eur(part))", "\(eur(W)) : \(eur(part)) = \(js(p)), also \(pc(p))"] }
        return ["\(pc(t)) von \(eur(G)) = \(eur(part))", "\(eur(W)) : \(eur(part)) = \(js(p / t))", "\(js(p / t)) · \(pc(t)) = \(pc(p))"]
    }

    // MARK: Investmentfonds

    /// Wie viele Anteile? Über 10 oder 100 Anteile statt schriftlich zu teilen (n: 10, 20, 25, 30, 50, 100 oder 200).
    static func unitSteps(_ B: Double, _ A: Double, _ n: Double) -> [String] {
        let m: Double = n % 10 != 0 || n == 50 || n >= 100 ? 100 : 10
        if n == m { return ["Anteile: \(eur(B)) : \(eur(A)) = \(js(n)) Anteile"] }
        let names: [Double: String] = [0.25: "ein Viertel davon", 0.5: "die Hälfte davon", 2: "das Doppelte", 3: "das Dreifache"]
        return ["\(js(m)) Anteile kosten \(eur(m * A))", "\(eur(B)) sind \(names[n / m]!), also \(js(n)) Anteile"]
    }

    /// Rücknahmepreis aus dem Ausgabepreis A mit p % Aufschlag: 105 % = 21 · 5 %, bei 3 % über 1 %.
    static func backSteps(_ A: Double, _ p: Double, _ R: Double) -> [String] {
        let k = (100 + p) / p
        let head = "Ausgabepreis = \(pc(100 + p)) des Rücknahmepreises"
        if !isInt(k) { return [head, "1 % = \(eur(A)) : \(js(100 + p)) = \(eur(R / 100))", "100 % = 100 · \(eur(R / 100)) = \(eur(R))"] }
        return [head, "\(pc(p)) = \(eur(A)) : \(js(k)) = \(eur(A / k))", "\(eur(A)) − \(eur(A / k)) = \(eur(R))"]
    }

    static let fon = Skill(
        id: "fon", title: "Investmentfonds", icon: "pie", desc: "Ausgabeaufschlag, Anteile, Ertrag",
        card: [
            .p("Ein **Investmentfonds** legt das Geld vieler Anleger gemeinsam an. Kunden kaufen Anteile zum **Ausgabepreis** und geben sie zum niedrigeren **Rücknahmepreis** zurück. Der Unterschied ist der **Ausgabeaufschlag**, gerechnet in Prozent vom Rücknahmepreis."),
            .f("Ausgabepreis = Rücknahmepreis + Ausgabeaufschlag"),
            .f("Anteile = Anlagebetrag : Ausgabepreis"),
            .f("Ertrag je Anteil = Rücknahmepreis + Ausschüttungen − bezahlter Ausgabepreis"),
            .ex("Rücknahmepreis 80 €, Ausgabeaufschlag 5 %, Anlage 4.200 €", ["Aufschlag: 5 % von 80 € = 4 €", "Ausgabepreis: 80 € + 4 € = 84 €", "100 Anteile kosten 8.400 €", "4.200 € sind die Hälfte davon, also 50 Anteile"]),
            .tip("Rückwärts rechnen: Bei 5 % Aufschlag sind 63 € schon 105 %. 63 € : 21 = 3 € sind 5 %, der Rücknahmepreis ist also 60 €."),
            .tip("Ein **Sparplan** kauft jeden Monat für denselben Betrag. Rechne Monat für Monat, auch mit Bruchteilen: 100 € : 40 € = 2,5 Anteile."),
        ],
        gen: fonGen
    )

    private static func fonGen(_ lv: Int) -> Raw {
        let k = lv == 1 ? pick(["price", "count"]) : lv == 2 ? pick(["both", "plan"]) : pick(["gain", "back", "pct"])
        if k == "price" {
            let R = pick([40.0, 60, 70, 80, 90, 110, 120, 140, 150, 160, 180, 200, 220, 240])
            let p = pick([2.0, 3, 4, 5])
            let up = clean((R * p) / 100)
            return Raw(q: "Wie hoch ist der Ausgabepreis?", story: "Der Rücknahmepreis eines Fondsanteils beträgt \(eur(R)), der Ausgabeaufschlag \(pc(p)).", a: clean(R + up), unit: "€",
                       steps: pctSteps(p, R, "€") + ["\(eur(R)) + \(eur(up)) = \(eur(R + up))"],
                       // Nur der Aufschlag, abgezogen statt aufgeschlagen, Kommafehler, Euro statt Prozent
                       wrong: [up, clean(R - up), clean(R + 10 * up), R + p])
        }
        if k == "count" {
            let A = pick([20.0, 25, 30, 40, 50, 60, 80, 120, 150])
            let n = pick([20.0, 30, 40, 50, 60, 80, 100])
            return Raw(q: "Wie viele Anteile bekommt sie?", story: "Eine Kundin legt \(eur(A * n)) in einem Fonds an. Ein Anteil kostet \(eur(A)) (Ausgabepreis).", a: n, unit: "Anteile",
                       steps: divTo(A * n, A, "Anteile"), wrong: [n * 10, n / 10, n + 10, n * 2])
        }
        if k == "both" {
            let v = pick([[20.0, 5], [40, 5], [60, 5], [80, 5], [100, 5], [120, 5], [200, 5], [50, 4], [75, 4], [100, 4], [150, 4], [100, 3], [200, 3], [50, 2], [150, 2]])
            let (R, p) = (v[0], v[1])
            let n = pick([10.0, 20, 25, 30, 50, 100, 200])
            let up = (R * p) / 100
            let A = R + up
            return Raw(q: "Wie viele Anteile bekommt er?", story: "Rücknahmepreis eines Fondsanteils: \(eur(R)), Ausgabeaufschlag: \(pc(p)). Ein Kunde legt \(eur(A * n)) an.", a: n, unit: "Anteile",
                       steps: ["Aufschlag: \(pc(p)) von \(eur(R)) = \(eur(up))", "Ausgabepreis: \(eur(R)) + \(eur(up)) = \(eur(A))"] + unitSteps(A * n, A, n),
                       // Aufschlag vergessen oder vom Anlagebetrag abgezogen
                       wrong: [clean((A * n) / R), clean(n - (n * p) / 100), n * 2, n * 10])
        }
        if k == "plan" {
            let v = pick([[100.0, 20, 25], [100, 25, 40], [100, 40, 50], [100, 20, 50], [200, 40, 50], [200, 50, 80], [200, 25, 40], [200, 80, 100], [150, 30, 50], [150, 50, 60], [150, 25, 30], [300, 50, 60], [300, 60, 75], [300, 40, 50], [300, 100, 120]])
            let S = v[0]
            let (a, b) = chance(0.5) ? (v[2], v[1]) : (v[1], v[2])
            let x = S / a
            let y = S / b
            return Raw(q: "Wie viele Anteile sind das zusammen?",
                       story: "Ein Sparplan kauft jeden Monat für \(eur(S)) Fondsanteile. Der Ausgabepreis liegt im 1.\u{A0}Monat bei \(eur(a)), im 2.\u{A0}Monat bei \(eur(b)).",
                       a: clean(x + y), unit: "Anteile",
                       steps: ["1.\u{A0}Monat: \(eur(S)) : \(eur(a)) = \(fmt(x)) Anteile", "2.\u{A0}Monat: \(eur(S)) : \(eur(b)) = \(fmt(y)) Anteile", "\(fmt(x)) + \(fmt(y)) = \(fmt(x + y)) Anteile"],
                       // Mit dem Durchschnittspreis gerechnet, nur ein Monat, um einen Anteil verrechnet
                       wrong: [clean(jsRound((400 * S) / (a + b)) / 100), y, clean(x + y + 1), clean(2 * x)])
        }
        if k == "gain" {
            let n = pick([20.0, 25, 40, 50, 100, 200])
            let A = ri(40, 120)
            let d = pick([2.0, 3, 4, 5, 6, 8, 10])
            let x = pick([1.5, 2, 2.5, 3, 4])
            let g = clean(d + x)
            return Raw(q: "Wie hoch ist ihr Ertrag (vor Steuern)?",
                       story: "Eine Kundin hat \(js(n)) Fondsanteile zum Ausgabepreis von \(eur(A)) gekauft. Heute beträgt der Rücknahmepreis \(eur(A + d)). Dazu kamen \(eur(x)) Ausschüttung je Anteil.",
                       a: clean(n * g), unit: "€",
                       steps: ["Kursgewinn je Anteil: \(eur(A + d)) − \(eur(A)) = \(eur(d))", "Mit Ausschüttung: \(eur(d)) + \(eur(x)) = \(eur(g))"] + U09.countSteps(n, g),
                       // Ausschüttung vergessen, nur die Ausschüttung, Kommafehler
                       wrong: [n * d, clean(n * x), clean(n * g * 10), clean(n * (g + 1))])
        }
        if k == "back" {
            let p = pick([5.0, 5, 4, 3, 2, 2.5])
            let prices: [Double: [Double]] = [5: [20, 30, 40, 60, 80, 100, 120, 140, 160, 180, 200], 4: [25, 50, 75, 100, 150, 200], 3: [50, 100, 200, 300], 2: [50, 100, 150, 200], 2.5: [40, 80, 120, 160, 200]]
            let R = pick(prices[p]!)
            let A = clean(R + (R * p) / 100)
            return Raw(q: "Wie hoch ist der Rücknahmepreis?", story: "Ein Fondsanteil kostet \(eur(A)). Darin steckt ein Ausgabeaufschlag von \(pc(p)) auf den Rücknahmepreis.", a: R, unit: "€",
                       steps: backSteps(A, p, R),
                       // Prozente vom falschen Wert, aufgeschlagen statt abgezogen, Euro statt Prozent
                       wrong: [clean(A - (A * p) / 100), clean(2 * A - R), clean(A - p), clean(2 * R - A)])
        }
        var A = 0.0, r = 0.0, x = 0.0, g = 0.0
        var t = 0
        repeat {
            A = pick([25.0, 40, 50, 60, 75, 80, 100, 120, 150, 200])
            r = pick([4.0, 5, 6, 8, 10, 12, 15, 20])
            x = pick([2.0, 3, 4])
            g = clean((A * r) / 100)
            t += 1
        } while (!isInt(g) || g <= x) && t < 200
        return Raw(q: "Wie viel Prozent Ertrag sind das auf den Kaufpreis?",
                   story: "Ein Fondsanteil wurde für \(eur(A)) gekauft. Ein Jahr später beträgt der Rücknahmepreis \(eur(A + g - x)), dazu kamen \(eur(x)) Ausschüttung.",
                   a: r, unit: "%",
                   steps: ["Ertrag: \(eur(A + g - x)) + \(eur(x)) − \(eur(A)) = \(eur(g))"] + share(g, A),
                   // Ausschüttung vergessen, doppelt, zwei Prozent daneben
                   wrong: [clean(((g - x) / A) * 100), clean(r + (x / A) * 100), r + 2, r * 2, r + 5])
    }

    // MARK: Abgeltungsteuer

    private static func payer(_ E: Double, _ F: Double) -> String {
        F == 2000
            ? "Ein Ehepaar bekommt \(eur(E)) Zinsen. Der gemeinsame Freistellungsauftrag lautet über \(eur(F))."
            : "Eine Kundin bekommt \(eur(E)) Zinsen. Ihr Freistellungsauftrag lautet über \(eur(F))."
    }

    static let abg = Skill(
        id: "abg", title: "Abgeltungsteuer", sym: "25%", desc: "Pauschbetrag, Steuer, Gutschrift",
        card: [
            .p("Von Zinsen, Dividenden und Kursgewinnen behält die Bank **25 % Abgeltungsteuer** ein und führt sie ans Finanzamt ab. Dazu kommt der **Solidaritätszuschlag (Soli)**: 5,5 % – aber von der Steuer, nicht vom Ertrag."),
            .p("Bis zum **Sparer-Pauschbetrag** sind Kapitalerträge steuerfrei: 1.000 € im Jahr, bei Ehepaaren 2.000 €. Dafür braucht die Bank einen **Freistellungsauftrag**. Er lässt sich auf mehrere Banken aufteilen."),
            .f("Steuerpflichtig = Ertrag − Freistellungsauftrag"),
            .f("Abgeltungsteuer = steuerpflichtiger Ertrag : 4"),
            .ex("1.400 € Zinsen, Freistellungsauftrag über 1.000 €", ["Steuerpflichtig: 1.400 € − 1.000 € = 400 €", "Abgeltungsteuer: 400 € : 4 = 100 €", "Soli: 5,5 % von 100 € = 5,50 €", "Gutschrift: 1.400 € − 105,50 € = 1.294,50 €"]),
            .tip("Soli im Kopf: erst 5 %, dann ein Zehntel davon dazu. Von 200 € sind das 10 € + 1 € = 11 €."),
            .tip("Typische Kundenfrage: „Wie viel kann ich steuerfrei anlegen?“ Bei 2 % Zinsen sind 1.000 € genau 2 %, also 100 % = 50.000 €. Kirchensteuer lassen wir in den Aufgaben weg."),
        ],
        gen: abgGen
    )

    private static func abgGen(_ lv: Int) -> Raw {
        let k = lv == 1 ? pick(["over", "tax", "left"]) : lv == 2 ? pick(["part", "part", "soli"]) : pick(["net", "net", "max", "year"])
        if k == "over" {
            let F = pick([500.0, 600, 800, 1000, 1000, 2000])
            let d = 10 * ri(6, 60)
            return Raw(q: "Wie viel davon ist steuerpflichtig?", story: payer(F + d, F), a: d, unit: "€",
                       steps: ["\(eur(F + d)) − \(eur(F)) = \(eur(d))"], wrong: [F, F + d, d + 100, d / 4])
        }
        if k == "tax" {
            let E = 40 * ri(2, 50)
            return Raw(q: "Wie hoch ist die Abgeltungsteuer (25 %, ohne Soli)?", story: "Ein Anleger bekommt \(eur(E)) Dividende. Sein Freistellungsauftrag ist schon aufgebraucht.", a: E / 4, unit: "€",
                       steps: pctSteps(25, E, "€"),
                       // Rest statt Steuer, 20 % oder 2,5 % gerechnet, nur einmal halbiert
                       wrong: [(E * 3) / 4, E / 5, E / 40, E / 2])
        }
        if k == "left" {
            let F = pick([800.0, 1000, 1000, 2000])
            let u = 10 * ri(12, F / 10 - 8)
            return Raw(q: "Welcher Betrag ist noch frei?", story: "Ein Freistellungsauftrag lautet über \(eur(F)). In diesem Jahr sind davon schon \(eur(u)) verbraucht.", a: F - u, unit: "€",
                       steps: tagLast(ergSteps(u, F), "€"), wrong: [F - u + 100, F - u + 10, u, F - u - 10])
        }
        if k == "part" {
            let F = pick([500.0, 800, 1000, 1000, 2000])
            let d = 40 * ri(2, 40)
            return Raw(q: "Wie viel Abgeltungsteuer behält die Bank ein (ohne Soli)?", story: payer(F + d, F), a: d / 4, unit: "€",
                       steps: ["Steuerpflichtig: \(eur(F + d)) − \(eur(F)) = \(eur(d))"] + pctSteps(25, d, "€"),
                       // Freistellungsauftrag vergessen, Steuer vergessen, Steuer auf den Freibetrag
                       wrong: [(F + d) / 4, d, F / 4, d / 2, d / 5])
        }
        if k == "soli" {
            let T = 20 * ri(1, 40)
            let s = clean((T * 5.5) / 100)
            return Raw(q: "Wie hoch ist der Solidaritätszuschlag (5,5 % der Steuer)?", story: "Die Bank behält \(eur(T)) Abgeltungsteuer ein.", a: s, unit: "€",
                       steps: ["5 % von \(eur(T)) = \(eur(T / 20))", "0,5 % = ein Zehntel davon = \(eur(T / 200))", "\(eur(T / 20)) + \(eur(T / 200)) = \(eur(s))"],
                       wrong: [T / 20, clean(s * 10), clean((T * 6) / 100), T / 10])
        }
        if k == "net" {
            let F = pick([500.0, 800, 1000, 1000, 2000])
            let d = 80 * ri(1, 15)
            let T = d / 4
            let s = clean((T * 5.5) / 100)
            let E = F + d
            return Raw(q: "Wie viel wird gutgeschrieben (nach Abgeltungsteuer und Soli)?", story: payer(E, F), a: clean(E - T - s), unit: "€",
                       steps: ["Steuerpflichtig: \(eur(E)) − \(eur(F)) = \(eur(d))", "Abgeltungsteuer: \(eur(d)) : 4 = \(eur(T))", "Soli: 5,5 % von \(eur(T)) = \(eur(s))",
                               "Abzug: \(eur(T)) + \(eur(s)) = \(eur(T + s))", "Gutschrift: \(eur(E)) − \(eur(T + s)) = \(eur(E - T - s))"],
                       // Soli vergessen, Soli vom Ertrag, nur der Abzug, Freistellungsauftrag vergessen
                       wrong: [E - T, clean(E - T - (d * 5.5) / 100), clean(T + s), clean(E - E / 4)])
        }
        if k == "max" {
            var F = 0.0, p = 0.0
            var t = 0
            repeat {
                F = pick([500.0, 600, 800, 900, 1000, 1200, 1500, 2000])
                p = pick([1.5, 2, 2.5, 3, 4])
                t += 1
            } while !isInt(F / p / 10) && t < 200
            // Halbe Prozente zuerst verdoppeln: 2,5 % = 1.000 €, also 5 % = 2.000 €
            let f: Double = isInt(p) ? 1 : 2
            let one = F / p
            return Raw(q: "Wie viel kann er höchstens für ein Jahr anlegen, damit alle Zinsen steuerfrei bleiben?",
                       story: "Im Freistellungsauftrag eines Kunden sind noch \(eur(F)) frei. Festgeld bringt \(pa(p))", a: clean(one * 100), unit: "€",
                       steps: ["\(pc(p)) = \(eur(F))\(f == 2 ? ", also \(pc(2 * p)) = \(eur(2 * F))" : "")", "1 % = \(eur(f * F)) : \(fmt(f * p)) = \(eur(one))", "100 % = 100 · \(eur(one)) = \(eur(one * 100))"],
                       wrong: [clean(F * p), F * 10, clean(one * 200), clean(one * 10)])
        }
        let v = pick([[50000.0, 3, 1000], [40000, 3, 1000], [60000, 2, 1000], [80000, 2, 1000], [40000, 4, 1000], [100000, 2, 1000], [100000, 3, 2000], [80000, 3, 2000], [120000, 2, 2000], [60000, 4, 2000], [30000, 3, 500], [20000, 4, 500], [50000, 2, 800], [40000, 2.5, 800], [60000, 2.5, 1000]])
        let (K, p, F) = (v[0], v[1], v[2])
        let Z = (K * p) / 100
        return Raw(q: "Wie viel Abgeltungsteuer fällt an (ohne Soli)?", story: "\(eur(K)) Festgeld bringen ein Jahr lang \(pa(p)) Der Freistellungsauftrag lautet über \(eur(F)).", a: (Z - F) / 4, unit: "€",
                   steps: ["Zinsen: \(pc(p)) von \(eur(K)) = \(eur(Z))", "Steuerpflichtig: \(eur(Z)) − \(eur(F)) = \(eur(Z - F))"] + pctSteps(25, Z - F, "€"),
                   wrong: [Z / 4, Z - F, F / 4, (Z - F) / 2, (Z - F) / 5])
    }

    // MARK: Skonto und Lieferantenkredit

    private static func terms(_ s: Double, _ f: Double, _ z: Double) -> String { "Zahlbar in \(js(f)) Tagen mit \(pc(s)) Skonto oder in \(js(z)) Tagen netto." }

    /// Wie oft passt die Kreditdauer ins Jahr? Krumme Teiler erst erweitern oder kürzen.
    private static func perYear(_ t: Double) -> String {
        let how: [Double: String] = [16: "90 : 4 = ", 25: "1.440 : 100 = ", 50: "720 : 100 = ", 80: "36 : 8 = "]
        return "360 : \(js(t)) = \(how[t] ?? "")\(fmt(360 / t))"
    }

    /// Überschlag: Skontosatz mal 360 durch die Kreditdauer
    private static func supplierSteps(_ s: Double, _ f: Double, _ z: Double) -> [String] {
        ["Kreditdauer: \(js(z)) − \(js(f)) = \(js(z - f)) Tage", perYear(z - f), "\(fmt(360 / (z - f))) · \(pc(s)) = \(pc((s * 360) / (z - f))) pro Jahr"]
    }

    static let skt = Skill(
        id: "skt", title: "Skonto & Lieferantenkredit", sym: "−2%", desc: "Was der Verzicht auf Skonto kostet",
        card: [
            .p("Wer eine Rechnung ohne Skonto erst später bezahlt, bekommt vom Verkäufer einen **Lieferantenkredit**. Das entgangene Skonto ist der Preis dafür – aufs Jahr gerechnet meist ein sehr hoher."),
            .f("Kreditdauer = Zahlungsziel − Skontofrist"),
            .f("Zinssatz pro Jahr ≈ Skontosatz · 360 : Kreditdauer"),
            .ex("Zahlbar in 10 Tagen mit 2 % Skonto oder in 30 Tagen netto", ["Kreditdauer: 30 − 10 = 20 Tage", "360 : 20 = 18", "18 · 2 % = 36 % pro Jahr"]),
            .p("Das ist ein **Überschlag**. Genau genommen ist der Kredit der Betrag nach Abzug des Skontos, deshalb liegt der Zinssatz sogar noch etwas höher (hier bei knapp 37 %)."),
            .p("Ist der **Kontokorrentkredit** der Bank billiger, lohnt es sich, damit pünktlich mit Skonto zu zahlen. Ersparnis = Skonto − Kreditzinsen für die Kreditdauer."),
            .tip("Zinsen für die Kreditdauer: 20 Tage sind 1/18 Jahr, aus 9 % pro Jahr werden also 9 % : 18 = 0,5 %."),
            .tip("Krumme Tage zuerst kürzen oder erweitern: 360 : 16 = 90 : 4 = 22,5 und 360 : 50 = 720 : 100 = 7,2."),
        ],
        gen: sktGen
    )

    private static let usualTerms: [[Double]] = [[10, 30], [10, 40], [15, 45], [15, 60], [30, 60], [10, 50], [20, 60], [15, 30], [30, 90], [20, 50], [10, 25]]
    private static let oddTerms: [[Double]] = [[2, 14, 30], [3, 14, 30], [4, 14, 30], [2, 10, 60], [3, 10, 60], [1.5, 10, 60], [4, 10, 60], [2, 5, 30], [3, 5, 30], [1.5, 5, 30], [2, 10, 90], [3, 10, 90], [4, 10, 90], [2, 20, 45], [3, 20, 45], [2.5, 10, 60], [2.5, 5, 30]]

    private static func sktGen(_ lv: Int) -> Raw {
        let k = lv == 1 ? pick(["days", "rate", "rate"]) : lv == 2 ? pick(["terms", "terms", "worth"]) : pick(["odd", "save", "save"])
        if k == "days" {
            let s = pick([2.0, 3])
            let v = pick(usualTerms + [[14, 30], [8, 30], [7, 30], [14, 60]])
            let (f, z) = (v[0], v[1])
            return Raw(q: "Wie viele Tage länger hat man Zeit, wenn man auf das Skonto verzichtet?", story: terms(s, f, z), a: z - f, unit: "Tage",
                       steps: ["Kreditdauer = Zahlungsziel − Skontofrist", "\(js(z)) − \(js(f)) = \(js(z - f)) Tage"], wrong: [z, f, z + f, z - f + 10])
        }
        if k == "rate" {
            let s = pick([1.0, 1.5, 2, 3])
            let t = pick([15.0, 20, 30, 40, 45, 60])
            let r = clean((s * 360) / t)
            return Raw(q: "Welchem Zinssatz pro Jahr entspricht das ungefähr?", story: "Eine Firma verzichtet auf \(pc(s)) Skonto und zahlt dafür \(js(t)) Tage später.", a: r, unit: "%",
                       steps: [perYear(t), "\(fmt(360 / t)) · \(pc(s)) = \(pc(r))"],
                       // Mal 12 Monate, Skontosatz vergessen, falsch gekürzt
                       wrong: [s * 12, 360 / t, clean(r / 2), clean(r * 2), r + 3])
        }
        if k == "terms" || k == "odd" {
            let v: [Double]
            if k == "terms" {
                let s = pick([1.0, 1.5, 2, 2.5, 3])
                v = [s] + pick(usualTerms)
            } else {
                v = pick(oddTerms)
            }
            let (s, f, z) = (v[0], v[1], v[2])
            let r = clean((s * 360) / (z - f))
            return Raw(q: "Wie hoch ist der Zinssatz des Lieferantenkredits pro Jahr ungefähr?", story: terms(s, f, z), a: r, unit: "%", steps: supplierSteps(s, f, z),
                       // Mit dem ganzen Zahlungsziel oder der Skontofrist gerechnet, mal 12 Monate, Skontosatz vergessen, doppelt
                       wrong: [clean((s * 360) / z), clean((s * 360) / f), s * 12, clean(360 / (z - f)), clean(r * 2)])
        }
        if k == "worth" {
            let yes = chance(0.5)
            let v = pick(yes ? [[2.0, 10, 30], [3, 10, 30], [2, 10, 40], [3, 15, 45], [2, 30, 60], [2, 15, 60], [3, 30, 90], [2.5, 10, 50]] : [[1.0, 10, 90], [1, 30, 90], [1, 10, 60], [1.5, 30, 90], [1, 20, 60]])
            let (s, f, z) = (v[0], v[1], v[2])
            let kk = pick(yes ? [8.0, 9, 10, 11, 12] : [10.0, 11, 12])
            return Raw(q: "Es lohnt sich, für das Skonto den Kontokorrentkredit zu nutzen.", story: "\(terms(s, f, z)) Der Kontokorrentkredit kostet \(pa(kk))", label: "Stimmt das?", a: 0,
                       steps: supplierSteps(s, f, z) + [yes ? "Der Kontokorrentkredit ist mit \(pc(kk)) billiger: Das lohnt sich." : "Der Kontokorrentkredit ist mit \(pc(kk)) teurer: Das lohnt sich nicht."], tf: yes)
        }
        // Zinssatz des Kontokorrentkredits so, dass er für die Kreditdauer 0,5 % oder 1 % ergibt
        let v = pick([[9.0, 10, 30], [12, 10, 40], [12, 30, 60], [9, 20, 60], [9, 10, 50], [8, 15, 60], [12, 15, 30], [10, 14, 50]])
        let (kk, f, z) = (v[0], v[1], v[2])
        let s = pick([2.0, 3])
        let G = pick([2000.0, 3000, 4000, 5000, 6000, 8000, 10000, 20000])
        let n = 360 / (z - f)
        let c = kk / n
        let S = (G * s) / 100
        let Z = clean(((G - S) * c) / 100)
        let bill = terms(s, f, z).replacingOccurrences(of: "Z", with: "z")
        return Raw(q: "Wie viel spart sie nach Abzug der Kreditzinsen?",
                   story: "Rechnung über \(eur(G)): \(bill) Eine Firma zahlt am letzten Skontotag und nutzt dafür bis zum Zahlungsziel ihren Kontokorrentkredit zu \(pa(kk))",
                   a: clean(S - Z), unit: "€",
                   steps: ["Skonto: \(pc(s)) von \(eur(G)) = \(eur(S))", "Kreditbetrag: \(eur(G)) − \(eur(S)) = \(eur(G - S))", "Kreditdauer: \(js(z)) − \(js(f)) = \(js(z - f)) Tage, das ist 1/\(js(n)) Jahr",
                           "Zinssatz dafür: \(pc(kk)) : \(js(n)) = \(pc(c))", "Zinsen: \(pc(c)) von \(eur(G - S)) = \(eur(Z))", "Ersparnis: \(eur(S)) − \(eur(Z)) = \(eur(S - Z))"],
                   // Zinsen vergessen, vom vollen Rechnungsbetrag gerechnet, addiert, nur die Zinsen
                   wrong: [S, clean(S - (G * c) / 100), clean(S + Z), Z])
    }

    // MARK: Kennzahlen

    /// Kurs : Gewinn je Aktie; halbe Euro zuerst verdoppeln (60 € : 2,50 € = 120 : 5).
    static func peSteps(_ K: Double, _ e: Double) -> [String] {
        let head = "KGV = \(eur(K)) : \(eur(e))"
        if isInt(e) { return [head] + divTo(K, e, "") }
        return [head, "Beides verdoppeln: \(fmt(K)) : \(fmt(e)) = \(fmt(2 * K)) : \(fmt(2 * e))"] + divTo(2 * K, 2 * e, "")
    }

    static let kez = Skill(
        id: "kez", title: "Bilanz & Kennzahlen", sym: "EK", desc: "Eigenkapitalquote, Rentabilität, KGV",
        card: [
            .p("**Kennzahlen** zeigen, wie solide ein Unternehmen finanziert ist und wie gut es verdient. Meist sind es einfache Prozentsätze. Entscheidend ist: Prozent **wovon?**"),
            .f("Eigenkapitalquote = Eigenkapital : Bilanzsumme · 100"),
            .f("Eigenkapitalrentabilität = Gewinn : Eigenkapital · 100"),
            .f("Umsatzrentabilität = Gewinn : Umsatz · 100"),
            .f("Gesamtkapitalrentabilität = (Gewinn + Fremdkapitalzinsen) : Gesamtkapital · 100"),
            .ex("Eigenkapital 400.000 €, Fremdkapital 600.000 €, Gewinn 48.000 €, Fremdkapitalzinsen 22.000 €", ["Bilanzsumme: 400.000 € + 600.000 € = 1.000.000 €", "Eigenkapitalquote: 400.000 € von 1.000.000 € sind 40 %", "Eigenkapitalrentabilität: 48.000 € von 400.000 € sind 12 %", "Gesamtkapitalrentabilität: 48.000 € + 22.000 € = 70.000 €, das sind 7 %"]),
            .p("Das **Kurs-Gewinn-Verhältnis (KGV)** sagt, wie viele Jahresgewinne man für eine Aktie bezahlt: Kurs 45 €, Gewinn je Aktie 3 € → KGV 15."),
            .f("KGV = Aktienkurs : Gewinn je Aktie"),
            .tip("Rechne über 1 %: 1 % von 400.000 € sind 4.000 €. 48.000 € : 4.000 € = 12, also 12 %. Bilanzsumme und Gesamtkapital sind dasselbe: Eigenkapital + Fremdkapital."),
        ],
        gen: kezGen
    )

    private static func kezGen(_ lv: Int) -> Raw {
        let k = lv == 1 ? pick(["quota", "quota", "pe"]) : lv == 2 ? pick(["sum", "roe", "ros", "pe"]) : pick(["roa", "gap", "eps"])
        if k == "quota" {
            let B = pick([200000.0, 300000, 400000, 500000, 600000, 800000, 1000000, 2000000])
            let p = pick([10.0, 20, 25, 30, 40, 50])
            let E = (B * p) / 100
            return Raw(q: "Wie hoch ist die Eigenkapitalquote?", story: "Die Bilanzsumme eines Betriebs beträgt \(eur(B)). Davon sind \(eur(E)) Eigenkapital.", a: p, unit: "%",
                       steps: share(E, B), wrong: [100 - p, p + 5, p + 10, p / 2])
        }
        if k == "pe" {
            let e = pick(lv == 1 ? [2.0, 3, 4, 5, 6] : [1.5, 2.5, 3.5, 4.5, 7, 8])
            let r = 2 * ri(4, 12)
            let K = e * r
            return Raw(q: "Wie hoch ist das Kurs-Gewinn-Verhältnis (KGV)?", story: "Eine Aktie kostet \(eur(K)). Der Gewinn je Aktie beträgt \(eur(e)).", a: r,
                       steps: peSteps(K, e), wrong: [r + 2, r - 2, K - e, r * 2])
        }
        if k == "sum" {
            let B = pick([200000.0, 400000, 500000, 800000, 1000000, 1200000, 2000000])
            let p = pick([15.0, 20, 25, 30, 35, 40, 45])
            let E = (B * p) / 100
            return Raw(q: "Wie hoch ist die Eigenkapitalquote?", story: "Eine Bilanz zeigt \(eur(E)) Eigenkapital und \(eur(B - E)) Fremdkapital.", a: p, unit: "%",
                       steps: ["Bilanzsumme: \(eur(E)) + \(eur(B - E)) = \(eur(B))"] + share(E, B),
                       // Durchs Fremdkapital geteilt (krumm: gerundet), Fremdkapitalquote
                       wrong: [jsRound((100 * p) / (100 - p)), 100 - p, p + 5, p - 5])
        }
        if k == "roe" || k == "ros" {
            let own = k == "roe"
            let G = pick(own ? [200000.0, 250000, 300000, 400000, 500000, 600000, 800000, 1200000] : [500000.0, 800000, 1000000, 1200000, 2000000, 2500000, 4000000])
            let p = pick(own ? [5.0, 6, 8, 9, 10, 12, 15, 20] : [2.0, 3, 4, 5, 6, 8])
            let W = (G * p) / 100
            return Raw(q: own ? "Wie hoch ist die Eigenkapitalrentabilität?" : "Wie hoch ist die Umsatzrentabilität?",
                       story: own ? "Eine GmbH erzielt mit \(eur(G)) Eigenkapital \(eur(W)) Gewinn." : "Ein Händler erzielt bei \(eur(G)) Umsatz \(eur(W)) Gewinn.", a: p, unit: "%",
                       steps: share(W, G), wrong: [p < 10 ? p * 10 : p - 2, p / 10, p * 2, p + 1])
        }
        if k == "roa" {
            let G = pick([500000.0, 600000, 800000, 1000000, 1200000, 1500000, 2000000, 3000000])
            let p = pick([4.0, 5, 6, 7, 8, 9])
            let W = (G * p) / 100
            let Z = (W * pick([20.0, 25, 30, 40, 50])) / 100
            return Raw(q: "Wie hoch ist die Gesamtkapitalrentabilität?", story: "Gesamtkapital: \(eur(G)). Gewinn: \(eur(W - Z)). Fremdkapitalzinsen: \(eur(Z)).", a: p, unit: "%",
                       steps: ["Gewinn + Zinsen: \(eur(W - Z)) + \(eur(Z)) = \(eur(W))"] + share(W, G),
                       // Zinsen vergessen
                       wrong: [clean(((W - Z) / G) * 100), p + 1, p * 2, clean(p / 2)])
        }
        if k == "gap" {
            let B = pick([400000.0, 500000, 600000, 800000, 1000000, 1200000, 2000000])
            let p = pick([20.0, 25, 30])
            let need = (B * p) / 100
            let gap = (B * pick([2.0, 3, 4, 5, 8])) / 100
            return Raw(q: "Wie viel Eigenkapital fehlt ihr (bei gleicher Bilanzsumme)?", story: "Die Bank erwartet eine Eigenkapitalquote von \(pc(p)). Eine Firma hat bei \(eur(B)) Bilanzsumme \(eur(need - gap)) Eigenkapital.", a: gap, unit: "€",
                       steps: pctSteps(p, B, "€") + ["\(eur(need)) − \(eur(need - gap)) = \(eur(gap))"], wrong: [need, need - gap, gap * 2, gap / 2])
        }
        let e = pick([1.5, 2, 2.5, 3, 4, 5])
        let n = pick([2.0, 4, 5, 6, 8, 10, 12, 20])
        let r = 2 * ri(4, 12)
        let K = e * r
        return Raw(q: "Wie hoch ist das Kurs-Gewinn-Verhältnis (KGV)?", story: "Eine AG mit \(js(n)) Mio. Aktien erzielt \(fmt(e * n)) Mio. € Gewinn. Der Aktienkurs beträgt \(eur(K)).", a: r,
                   steps: ["Gewinn je Aktie: \(fmt(e * n)) Mio. € : \(js(n)) Mio. = \(eur(e))"] + peSteps(K, e), wrong: [r + 2, r - 2, K - e, r * 2])
    }

    static let unit = LearnUnit(id: "u12", title: "Bankpraxis", desc: "Fonds, Abgeltungsteuer, Skonto und Bilanzkennzahlen – für Beratung und Prüfung.", color: "#456f0d", skills: [fon, abg, skt, kez])
}
