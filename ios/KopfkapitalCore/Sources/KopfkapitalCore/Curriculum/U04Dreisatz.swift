import Foundation

// Einheit 4: Dreisatz & Verteilung (Port von u04-dreisatz.js)

enum U04 {
    struct PropCtx {
        let one: String
        let u: String
        let vals: [[Double]]
        let text: (Double, Double, Double) -> (String, String)
    }

    // Proportionale Kontexte: Einheitswerte passend zum Thema
    static let PROP: [PropCtx] = [
        PropCtx(one: "Monat", u: "€", vals: [[50, 100, 200], [25, 75, 125, 150, 250], [35, 45, 60, 85, 120, 175]],
                text: { a, X, b in ("In einen Sparplan fließen in \(js(a)) Monaten \(eur(X)).", "Wie viel sind es in \(js(b)) Monaten?") }),
        PropCtx(one: "Rolle", u: "€", vals: [[25, 50, 20], [25, 50, 20, 8, 4], [2.5, 8, 4, 20, 50]],
                text: { a, X, b in ("\(js(a)) gleiche Münzrollen enthalten \(eur(X)).", "Wie viel enthalten \(js(b)) solcher Rollen?") }),
        PropCtx(one: "Tag", u: "€", vals: [[2, 3, 4, 5], [1.5, 2.5, 0.5, 1.2], [0.75, 1.25, 1.8, 2.4]],
                text: { a, X, b in ("Für \(js(a)) Tage fallen auf einem überzogenen Konto \(eur(X)) Zinsen an.", "Wie viel sind es für \(js(b)) Tage bei gleichem Kontostand?") }),
        PropCtx(one: "Minute", u: "Scheine", vals: [[200, 300, 500], [600, 800, 1000, 1200], [450, 750, 900, 1250]],
                text: { a, X, b in ("Eine Zählmaschine zählt in \(js(a)) Minuten \(fmt(X)) Scheine.", "Wie viele Scheine zählt sie in \(js(b)) Minuten?") }),
        PropCtx(one: "Stunde", u: "€", vals: [[20, 30, 40, 50], [35, 45, 55, 65], [42.5, 37.5, 47.5, 52.5]],
                text: { a, X, b in ("\(js(a)) Beratungsstunden kosten \(eur(X)).", "Wie viel kosten \(js(b)) Stunden?") }),
    ]

    static let prop = Skill(
        id: "prop", title: "Dreisatz", sym: "↑↑", desc: "Je mehr, desto mehr",
        card: [
            .p("Beim **Dreisatz** schließt du in drei Schritten von einer bekannten auf eine gesuchte Größe. **Proportional** heißt: je mehr, desto mehr."),
            .ex("3 Stück kosten 12 €. Was kosten 5 Stück?", ["Bekannt: 3 Stück → 12 €", "Auf 1 schließen: 12 € : 3 = 4 €", "Auf 5 schließen: 5 · 4 € = 20 €"]),
            .tip("Manchmal geht es direkt: Von 3 auf 6 Stück ist es das Doppelte – also auch der doppelte Preis."),
        ],
        gen: { lv in
            if lv == 3 && chance(0.3) {
                // Devisen als Dreisatz
                let per100 = pick([92.0, 88, 95, 85, 90])
                let b = pick([150.0, 250, 300, 400, 50, 350])
                let X = per100
                let k = clean(b / 100)
                let r = clean(k * X)
                return Raw(q: "Wie viel kosten \(js(b)) US-Dollar?", story: "100 US-Dollar kosten heute \(eur(X)).", a: r, unit: "€",
                           steps: b == 50 ? ["50 US-Dollar sind die Hälfte von 100 US-Dollar", "\(eur(X)) : 2 = \(eur(r))"] : ["\(js(b)) US-Dollar sind \(fmt(k)) · 100 US-Dollar"] + mulSteps(k, X, "€"),
                           wrong: [clean(r * 10), clean(r + X), clean(jsRound((b * 10000) / X) / 100)])
            }
            let c = pick(PROP)
            let u = pick(c.vals[lv - 1])
            var a: Double, b: Double
            if lv == 1 {
                a = ri(2, 5)
                repeat { b = ri(2, 10) } while b == a
            } else if lv == 2 {
                a = ri(3, 8)
                repeat { b = ri(2, 12) } while b == a
            } else {
                a = ri(6, 12)
                repeat { b = ri(5, 15) } while b == a
            }
            let X = clean(a * u)
            let r = clean(b * u)
            let (s1, s2) = c.text(a, X, b)
            let f = { (x: Double) in F(x, c.u) }
            let plural = c.one == "Monat" ? "Monate" : c.one == "Tag" ? "Tage" : c.one == "Rolle" ? "Rollen" : c.one == "Minute" ? "Minuten" : "Stunden"
            return Raw(q: s2, story: s1, a: r, unit: c.u,
                       steps: ["1 \(c.one): \(f(X)) : \(js(a)) = \(f(u))", "\(js(b)) \(plural): \(js(b)) · \(f(u)) = \(f(r))"],
                       wrong: [clean(r + u), clean(r - u), clean((X * a) / b), clean(X + b)])
        }
    )

    struct AntiCtx {
        let kind: String
        let text: (Double, Double, Double) -> (String, String)
        let u: String
        let steps: (Double, Double, Double, Double, Double) -> [String]
    }

    static let ANTI: [AntiCtx] = [
        AntiCtx(kind: "work",
                text: { a, X, b in ("\(js(a)) Mitarbeiter bearbeiten einen Stapel Kreditanträge in \(js(X)) Stunden.", "Wie viele Stunden brauchen \(js(b)) Mitarbeiter?") },
                u: "Std.",
                steps: { a, X, b, T, r in ["1 Mitarbeiter bräuchte \(js(a)) · \(js(X)) = \(js(T)) Stunden", "\(js(b)) Mitarbeiter: \(js(T)) : \(js(b)) = \(js(r)) Stunden"] }),
        AntiCtx(kind: "machine",
                text: { a, X, b in ("\(js(a)) Zählmaschinen brauchen für den Tagesumsatz \(js(X)) Minuten.", "Wie viele Minuten brauchen \(js(b)) Maschinen?") },
                u: "Min.",
                steps: { a, X, b, T, r in ["1 Maschine bräuchte \(js(a)) · \(js(X)) = \(js(T)) Minuten", "\(js(b)) Maschinen: \(js(T)) : \(js(b)) = \(js(r)) Minuten"] }),
    ]

    static let anti = Skill(
        id: "anti", title: "Umgekehrter Dreisatz", sym: "↑↓", desc: "Je mehr, desto weniger",
        card: [
            .p("**Umgekehrt proportional** heißt: je mehr, desto weniger. Mehr Mitarbeiter → weniger Zeit. Höhere Sparrate → weniger Monate."),
            .ex("4 Mitarbeiter brauchen 6 Stunden. Wie lange brauchen 3?", ["1 Mitarbeiter bräuchte 4 · 6 = 24 Stunden", "3 Mitarbeiter: 24 : 3 = 8 Stunden"]),
            .tip("Erkennungsmerkmal: Das Produkt bleibt gleich (4 · 6 = 3 · 8 = 24). Erst malnehmen, dann teilen."),
        ],
        gen: { lv in
            let k = lv == 1 ? pick(["ctx", "ctx", "save"]) : pick(["ctx", "save", "loan"])
            if k == "save" || k == "loan" {
                let goals: [Double] = lv == 1 ? [1200, 1800, 2400, 3600] : lv == 2 ? [2400, 3000, 3600, 4800, 6000] : [4500, 5400, 7200, 9000, 10800, 12000]
                var T = 0.0, a = 0.0, b = 0.0
                var tries = 0
                let rates: [Double] = lv == 1 ? [50, 100, 150, 200, 300, 400, 600] : [50, 75, 100, 120, 150, 180, 200, 225, 250, 300, 360, 400, 450, 500, 600, 750, 900]
                repeat {
                    T = pick(goals)
                    a = pick(rates)
                    b = pick(rates)
                    tries += 1
                } while (a == b || T % a != 0 || T % b != 0 || T / a > 60 || T / b > 60 || T / a < 2 || T / b < 2) && tries < 500
                if tries >= 500 { (T, a, b) = (3600, 150, 200) }
                let X = T / a
                let r = T / b
                let rw = jsRound((X * b) / a)
                let wrong = [r + 1, max(1, r - 1), rw != 0 ? rw : X + 2]
                if k == "save" {
                    return Raw(q: "Wie viele Monate sind es bei \(eur(b)) im Monat?", story: "Bei einer Sparrate von \(eur(a)) im Monat dauert es \(js(X)) Monate bis zum Sparziel.",
                               a: r, unit: "Monate", steps: ["Sparziel: \(js(X)) · \(eur(a)) = \(eur(T))"] + divTo(T, b, "Monate"), wrong: wrong)
                }
                return Raw(q: "Wie viele Raten wären es bei \(eur(b)) pro Rate?", story: "Ein Kredit wird in \(js(X)) gleichen Raten zu je \(eur(a)) getilgt (ohne Zinsen).",
                           a: r, unit: "Raten", steps: ["Kreditbetrag: \(js(X)) · \(eur(a)) = \(eur(T))"] + divTo(T, b, "Raten"), wrong: wrong)
            }
            let c = pick(ANTI)
            var a: Double, b: Double, m: Double
            if lv == 1 { a = ri(2, 6); b = ri(2, 6); m = ri(1, 4) }
            else if lv == 2 { a = ri(3, 8); b = ri(2, 9); m = ri(2, 6) }
            else { a = ri(4, 12); b = ri(3, 10); m = ri(2, 8) }
            if a == b { b = a + 1 }
            let T = a * b * m
            let X = T / a
            let r = T / b
            let (s1, s2) = c.text(a, X, b)
            let w0 = clean((X * b) / a)
            return Raw(q: s2, story: s1, a: r, unit: c.u, steps: c.steps(a, X, b, T, r), wrong: [w0 != 0 ? w0 : r + 2, r + 1, max(1, r - 1), X])
        }
    )

    static func avgGen(_ lv: Int) -> Raw {
        if lv == 3 {
            let d1 = pick([5.0, 6, 10, 12, 15, 18, 20, 24])
            let d2 = 30 - d1
            var b1 = 0.0, b2 = 0.0, sum = 0.0
            var t = 0
            repeat {
                b1 = 100 * ri(2, 30)
                b2 = 100 * ri(2, 30)
                sum = d1 * b1 + d2 * b2
                t += 1
            } while (b1 == b2 || sum % 30 != 0 || (sum / 30) % 10 != 0) && t < 400
            if t >= 400 { (b1, b2, sum) = (1200, 600, d1 * 1200 + d2 * 600) }
            let r = sum / 30
            // Tage kürzen: 18 : 12 = 3 : 2
            let g = gcd(d1, d2)
            let (k1, k2) = (d1 / g, d2 / g)
            var steps = ["Tage kürzen: \(js(d1)) : \(js(d2)) = \(js(k1)) : \(js(k2))"]
            if k1 > 1 { steps.append("\(js(k1)) · \(eur(b1)) = \(eur(k1 * b1))") }
            if k2 > 1 { steps.append("\(js(k2)) · \(eur(b2)) = \(eur(k2 * b2))") }
            steps += ["\(eur(k1 * b1)) + \(eur(k2 * b2)) = \(eur(sum / g))", "\(eur(sum / g)) : \(js(k1 + k2)) = \(eur(r))"]
            let w2 = abs(r - 100)
            return Raw(q: "Wie hoch war das durchschnittliche Guthaben in diesen 30 Tagen?",
                       story: "Ein Konto hatte \(js(d1)) Tage lang \(eur(b1)) Guthaben und \(js(d2)) Tage lang \(eur(b2)).",
                       a: r, unit: "€",
                       steps: steps,
                       wrong: [clean((b1 + b2) / 2), r + 100, w2 != 0 ? w2 : r + 200])
        }
        let n: Double = lv == 1 ? 2 : pick([3.0, 4])
        let m = lv == 1 ? 10 * ri(10, 90) : 10 * ri(20, 90)
        var devs: [Double] = []
        var sumDev = 0.0
        for _ in 0 ..< Int(n) - 1 {
            let d = 10 * ri(-15, 15)
            devs.append(d)
            sumDev += d
        }
        devs.append(-sumDev)
        let vals = devs.map { m + $0 }
        // Ausreißer wie „380, 420 und 10 Besucher“ wirken erfunden
        if vals.contains(where: { $0 < m / 3 }) || Set(vals).count < 2 { return avgGen(lv) }
        let sum = vals.reduce(0, +)
        let ctx = pick([("Kontostände", "€"), ("Tagesumsätze am Schalter", "€"), ("Besucherzahlen der Filiale", "")])
        let fv = vals.map { F($0, ctx.1) }
        let list = fv.dropLast().joined(separator: ", ") + " und " + fv[fv.count - 1] + "."
        return Raw(q: "Wie hoch ist der Durchschnitt?", story: "\(ctx.0): \(list)", a: m, unit: ctx.1,
                   steps: ["Summe: \(vals.map { fmt($0) }.joined(separator: " + ")) = \(fmt(sum))", "\(fmt(sum)) : \(js(n)) = \(F(m, ctx.1))"],
                   wrong: [m + 10, m - 10, clean(sum / (n + 1)), clean(sum / (n - 1))])
    }

    static let avg = Skill(
        id: "avg", title: "Durchschnitt", sym: "Ø", desc: "Mittelwert und gewogener Durchschnitt",
        card: [
            .f("Durchschnitt = Summe aller Werte : Anzahl der Werte"),
            .ex("Kontostände: 300 €, 500 €, 400 €", ["Summe: 300 + 500 + 400 = 1.200", "1.200 : 3 = 400 €"]),
            .tip("**Gewogener Durchschnitt:** Jeder Wert zählt so oft, wie er gilt – z. B. Kontostände nach Tagen. 10 Tage 1.200 € und 20 Tage 600 € ergeben (12.000 + 12.000) : 30 = 800 €. Kürzer: 10 und 20 Tage sind 1 : 2, also (1.200 + 2 · 600) : 3 = 800 €."),
        ],
        gen: avgGen
    )

    static let split = Skill(
        id: "split", title: "Verteilungsrechnung", sym: "2:3", desc: "Aufteilen nach Anteilen",
        card: [
            .p("Bei der **Verteilungsrechnung** wird ein Betrag nach einem Schlüssel aufgeteilt – z. B. nach Kapitalanteilen oder einem Verhältnis."),
            .ex("1.000 € im Verhältnis 2 : 3", ["2 + 3 = 5 Teile", "1 Teil = 1.000 € : 5 = 200 €", "2 Teile = 400 €, 3 Teile = 600 €"]),
            .tip("Probe: Alle Anteile zusammen ergeben wieder den Gesamtbetrag."),
        ],
        gen: { lv in
            if lv == 3 {
                let caps = pick([[20000.0, 30000], [10000, 40000], [15000, 25000], [30000, 50000], [12000, 18000], [40000, 60000], [25000, 75000]])
                let g = gcd(caps[0], caps[1])
                let ra = caps[0] / g
                let rb = caps[1] / g
                let parts = ra + rb
                let unitPart = pick([100.0, 200, 250, 500, 1000, 1500])
                let X = parts * unitPart
                let who = chance(0.5) ? 0 : 1
                let k = who == 0 ? ra : rb
                let r = k * unitPart
                return Raw(q: "Wie viel erhält \(who == 0 ? "A" : "B")?",
                           story: "A ist mit \(eur(caps[0])), B mit \(eur(caps[1])) an einem Unternehmen beteiligt. Der Gewinn von \(eur(X)) wird nach Kapitalanteilen verteilt.",
                           a: r, unit: "€",
                           steps: ["Verhältnis \(fmt(caps[0])) : \(fmt(caps[1])) = \(js(ra)) : \(js(rb))", "\(js(ra)) + \(js(rb)) = \(js(parts)) Teile", "1 Teil: \(eur(X)) : \(js(parts)) = \(eur(unitPart))", k == 1 ? "Anteil: 1 Teil = \(eur(r))" : "\(js(k)) Teile: \(js(k)) · \(eur(unitPart)) = \(eur(r))"],
                           wrong: [X / 2, (who == 0 ? rb : ra) * unitPart, r + unitPart])
            }
            let ratio: [Double]
            if lv == 1 { ratio = pick([[1.0, 2], [1, 3], [2, 3], [3, 2], [1, 4], [3, 1]]) }
            else { ratio = pick([[1.0, 2, 3], [2, 3, 5], [1, 1, 2], [3, 4, 5], [2, 2, 1], [1, 2, 2]]) }
            let parts = ratio.reduce(0, +)
            let unitPart = pick(lv == 1 ? [50.0, 100, 200, 250, 500] : [100.0, 150, 200, 250, 400, 500])
            let X = parts * unitPart
            let idx = Int(ri(0, Double(ratio.count - 1)))
            let r = ratio[idx] * unitPart
            let names = ["der erste", "der zweite", "der dritte"]
            let ratioStr = ratio.map { js($0) }.joined(separator: " : ")
            let ctx = pick([
                ("Ein Gewinn von \(eur(X)) wird im Verhältnis \(ratioStr) verteilt.", "Beteiligte"),
                ("\(ratio.count == 2 ? "Zwei" : "Drei") Erben teilen \(eur(X)) im Verhältnis \(ratioStr).", "Erbe"),
            ])
            let w2 = abs(r - unitPart)
            return Raw(q: "Wie viel erhält \(names[idx]) \(ctx.1)?", story: ctx.0, a: r, unit: "€",
                       steps: ["Teile: \(ratio.map { js($0) }.joined(separator: " + ")) = \(js(parts))", "1 Teil: \(eur(X)) : \(js(parts)) = \(eur(unitPart))",
                               ratio[idx] == 1 ? "Anteil: 1 Teil = \(eur(r))" : "\(js(ratio[idx])) Teile: \(js(ratio[idx])) · \(eur(unitPart)) = \(eur(r))"],
                       wrong: [clean(X / Double(ratio.count)), r + unitPart, w2 != 0 ? w2 : r * 2])
        }
    )

    static let unit = LearnUnit(id: "u4", title: "Dreisatz & Verteilung", desc: "Der Klassiker im kaufmännischen Rechnen – plus Durchschnitt und Verteilung.", color: "#6d28d9", skills: [prop, anti, avg, split])
}
