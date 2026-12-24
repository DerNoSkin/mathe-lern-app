import Foundation

// Einheit 2: Rechentricks (Port von u02-tricks.js)

enum U02 {
    static let dbl = Skill(
        id: "dbl", title: "Verdoppeln & Halbieren", sym: "½", desc: "Die Basis vieler Tricks",
        card: [
            .p("Verdoppeln und Halbieren sind die Grundlage für viele Abkürzungen: mal 5, mal 25, Prozente …"),
            .ex("Hälfte von 75", ["Hälfte von 70 = 35", "Hälfte von 5 = 2,5", "35 + 2,5 = 37,5"]),
            .tip("**Halbieren & Verdoppeln:** Halbiere den einen Faktor und verdopple den anderen – das Ergebnis bleibt gleich. 16 · 35 = 8 · 70 = 560."),
        ],
        gen: { lv in
            if lv == 1 {
                if chance(0.5) {
                    var n = ri(13, 49)
                    if n % 10 == 0 { n += 4 }
                    return Raw(q: "Das Doppelte von \(js(n))", a: 2 * n, steps: dblSteps(n), wrong: [2 * n + 10, 2 * n - 10, n + 2])
                }
                var n = 2 * ri(12, 49)
                if n % 10 == 0 { n += 2 }
                return Raw(q: "Die Hälfte von \(js(n))", a: n / 2, steps: halfSteps(n), wrong: [n / 2 + 5, n / 2 - 5, n / 2 + 10])
            }
            if lv == 2 {
                let k = pick(["odd", "even3", "dbl3", "eur"])
                if k == "odd" {
                    let n = 2 * ri(10, 49) + 1
                    return Raw(q: "Die Hälfte von \(js(n))", a: n / 2, steps: halfSteps(n), wrong: [clean(n / 2 + 5), clean(n / 2 - 0.5), clean(n / 2 + 0.5)])
                }
                if k == "even3" {
                    let n = 2 * ri(61, 499)
                    return Raw(q: "Die Hälfte von \(fmt(n))", a: n / 2, steps: halfSteps(n), wrong: [n / 2 + 50, n / 2 - 50, n / 2 + 100])
                }
                if k == "dbl3" {
                    let n = ri(115, 495)
                    return Raw(q: "Das Doppelte von \(js(n))", a: 2 * n, steps: dblSteps(n), wrong: [2 * n + 100, 2 * n - 100, 2 * n + 10])
                }
                let n = ri(2, 49) + pick([0.25, 0.5, 0.75])
                let half = chance(0.5)
                if half {
                    let m = clean(n * 2)
                    return Raw(q: "Die Hälfte von \(eur(m))", a: n, unit: "€", steps: halfSteps(m, "€"), wrong: [clean(n + 0.5), clean(n + 5), clean(n - 0.25)])
                }
                return Raw(q: "Das Doppelte von \(eur(n))", a: clean(n * 2), unit: "€", steps: dblSteps(n, "€"), wrong: [clean(n * 2 + 1), clean(n * 2 - 0.5), clean(n * 2 + 10)])
            }
            let a = pick([12.0, 14, 16, 18, 22, 24, 26, 28, 32, 34, 36, 38, 42, 44, 46, 48])
            let b = pick([15.0, 25, 35, 45])
            let r = a * b
            var steps = ["\(js(a)) : 2 = \(js(a / 2))   und   \(js(b)) · 2 = \(js(2 * b))", "\(js(a)) · \(js(b)) = \(js(a / 2)) · \(js(2 * b))"]
            if (2 * b) % 50 == 0, (a / 2) % 2 == 0 { steps.append("= \(js(a / 4)) · \(js(4 * b)) = \(fmt(r))") }
            else { steps.append("\(js(a / 2)) · \(js(2 * b)) = \(fmt(r))") }
            return Raw(q: "\(js(a)) · \(js(b))", label: "Halbieren & Verdoppeln", a: r, expr: true, steps: steps, wrong: [r + 10 * (a / 2), r - b, r + 100])
        }
    )

    static let m5 = Skill(
        id: "m5", title: "Mal 5, 25 und 50", sym: "×5", desc: "Rechnen über 10 und 100",
        card: [
            .f("· 5 = · 10 : 2"),
            .f("· 50 = · 100 : 2"),
            .f("· 25 = · 100 : 4"),
            .f("· 125 = · 1.000 : 8"),
            .ex("14 · 25", ["14 · 100 = 1.400", "1.400 : 2 = 700", "700 : 2 = 350"]),
            .tip("Lässt sich die Zahl glatt teilen, teile zuerst: 36 · 25 → 36 : 4 = 9 → 900. Und 48 · 125 → 48 : 8 = 6 → 6.000."),
        ],
        gen: { lv in
            func by(_ n: Double, _ m: Double) -> Raw {
                let r = n * m
                let steps: [String]
                if m == 5 { steps = ["\(fmt(n)) · 10 = \(fmt(n * 10))", "\(fmt(n * 10)) : 2 = \(fmt(r))"] }
                else if m == 50 { steps = ["\(fmt(n)) · 100 = \(fmt(n * 100))", "\(fmt(n * 100)) : 2 = \(fmt(r))"] }
                else if m == 25, n % 4 == 0 { steps = ["\(fmt(n)) : 4 = \(fmt(n / 4))", "\(fmt(n / 4)) · 100 = \(fmt(r))"] }
                else if m == 125, n % 8 == 0 { steps = ["\(fmt(n)) : 8 = \(fmt(n / 8))", "\(fmt(n / 8)) · 1.000 = \(fmt(r))"] }
                else if m == 25 { steps = ["\(fmt(n)) · 100 = \(fmt(n * 100))", "\(fmt(n * 100)) : 2 = \(fmt(n * 50))", "\(fmt(n * 50)) : 2 = \(fmt(r))"] }
                else { steps = ["\(fmt(n)) · 1.000 = \(fmt(n * 1000))", ": 8 = dreimal halbieren", "\(fmt(n * 1000)) → \(fmt(n * 500)) → \(fmt(n * 250)) → \(fmt(r))"] }
                return Raw(q: "\(fmt(n)) · \(js(m))", a: r, expr: true, steps: steps, wrong: [r * 2, r % 2 != 0 ? r - n : r / 2, r + n, r * 10])
            }
            if lv == 1 {
                if chance(0.65) { return by(2 * ri(6, 49), 5) }
                return by(2 * ri(6, 24), 50)
            }
            if lv == 2 {
                let k = pick(["5", "25", "50"])
                if k == "5" { return by(2 * ri(6, 49) + 1, 5) }
                if k == "25" { return by(4 * ri(3, 24), 25) }
                return by(ri(13, 99), 50)
            }
            let k = pick(["25", "125", "5"])
            if k == "25" {
                var n = 2 * ri(7, 49)
                if n % 4 == 0 { n += 2 }
                return by(n, 25)
            }
            if k == "125" { return by(8 * ri(2, 12), 125) }
            return by(ri(102, 498), 5)
        }
    )

    static let m9 = Skill(
        id: "m9", title: "Mal 9, 11 und 99", sym: "×9", desc: "Über die runde Zahl rechnen",
        card: [
            .f("· 9 = · 10 − einmal die Zahl"),
            .f("· 11 = · 10 + einmal die Zahl"),
            .f("· 99 = · 100 − einmal die Zahl"),
            .ex("34 · 9", ["34 · 10 = 340", "340 − 34 = 306"]),
            .tip("Genauso bei 19, 21, 49, 51, 98 und 101: mit der runden Zahl rechnen, dann ausgleichen. 34 · 19 = 680 − 34 = 646. Und 34 · 98 = 3.400 − 2 · 34 = 3.332."),
            .tip("Zweistellig mal 11: Ziffern auseinanderziehen, die Summe in die Mitte. 43 · 11 → 4 | 7 | 3 = 473. Ist die Summe zweistellig, wandert die 1 nach links: 78 · 11 → 8 | 5 | 8 = 858."),
        ],
        gen: { lv in
            func mk(_ n: Double, _ m: Double) -> Raw {
                let r = n * m
                var steps: [String]
                if m == 9 { steps = ["\(js(n)) · 10 = \(fmt(n * 10))", "\(fmt(n * 10)) − \(js(n)) = \(fmt(r))"] }
                else if m == 11 {
                    let d1 = floor(n / 10)
                    let d2 = n % 10
                    let s = d1 + d2
                    steps = ["\(js(n)) · 10 = \(fmt(n * 10))", "\(fmt(n * 10)) + \(js(n)) = \(fmt(r))"]
                    steps.append(s < 10
                        ? "Trick: \(js(d1)) | \(js(d1)) + \(js(d2)) = \(js(s)) | \(js(d2)) → \(fmt(r))"
                        : "Trick: \(js(d1)) | \(js(d1)) + \(js(d2)) = \(js(s)) | \(js(d2)) → die 1 wandert nach links → \(fmt(r))")
                } else if m == 19 || m == 21 {
                    steps = ["\(js(n)) · 20 = \(fmt(n * 20))", "\(fmt(n * 20)) \(m == 19 ? "−" : "+") \(js(n)) = \(fmt(r))"]
                } else if m == 99 || m == 101 {
                    steps = ["\(js(n)) · 100 = \(fmt(n * 100))", "\(fmt(n * 100)) \(m == 99 ? "−" : "+") \(js(n)) = \(fmt(r))"]
                } else if m == 98 {
                    steps = ["\(js(n)) · 100 = \(fmt(n * 100))", "\(js(n)) · 2 = \(js(n * 2))", "\(fmt(n * 100)) − \(js(n * 2)) = \(fmt(r))"]
                } else {
                    steps = ["\(js(n)) · 50 = \(fmt(n * 50)) (· 100 : 2)", "\(fmt(n * 50)) \(m == 49 ? "−" : "+") \(js(n)) = \(fmt(r))"]
                }
                return Raw(q: "\(js(n)) · \(js(m))", a: r, expr: true, steps: steps, wrong: [r + n, r - n, r + 10, r - 100].filter { $0 > 0 })
            }
            if lv == 1 {
                if chance(0.5) { return mk(ri(12, 59), 9) }
                var n = 0.0
                repeat { n = ri(12, 81) } while floor(n / 10) + (n % 10) >= 10 || n % 10 == 0
                return mk(n, 11)
            }
            if lv == 2 {
                if chance(0.5) {
                    var n = 0.0
                    repeat { n = ri(29, 99) } while floor(n / 10) + (n % 10) < 10
                    return mk(n, 11)
                }
                return mk(ri(12, 45), pick([19.0, 21]))
            }
            let m = pick([99.0, 101, 98, 49, 51])
            if m == 49 || m == 51 { return mk(2 * ri(6, 24), m) }
            return mk(ri(12, 89), m)
        }
    )

    // Überschlagen: immer Auswahl oder Plausibilitätscheck
    static let est = Skill(
        id: "est", title: "Überschlagen", sym: "≈", desc: "Runden und Plausibilität prüfen",
        card: [
            .p("Vor dem Rechnen – und danach – lohnt sich ein **Überschlag**: Runde die Zahlen so, dass du leicht rechnen kannst. So erkennst du Kommafehler sofort."),
            .ex("49 · 21 ≈ ?", ["49 ≈ 50 und 21 ≈ 20", "50 · 20 = 1.000", "Genau: 1.029 – der Überschlag passt."]),
            .tip("Im Bankalltag ist der Überschlag deine Plausibilitätsprüfung: Soll die Überweisung wirklich 10.290 € statt 1.029 € betragen?"),
        ],
        gen: { lv in
            var expr = "", exact = 0.0, R = 0.0, u = "", steps: [String] = []
            if lv == 1 {
                let h1 = ri(2, 8)
                let h2 = ri(1, 7)
                let d1 = pick([-4.0, -3, -2, -1, 1, 2, 3, 4])
                let d2 = pick([-4.0, -3, -2, -1, 1, 2, 3, 4])
                let a = h1 * 100 + d1
                let b = h2 * 100 + d2
                if chance(0.5) || h1 <= h2 {
                    exact = a + b
                    R = (h1 + h2) * 100
                    expr = "\(fmt(a)) + \(fmt(b))"
                    steps = ["\(fmt(a)) ≈ \(fmt(h1 * 100)) und \(fmt(b)) ≈ \(fmt(h2 * 100))", "\(fmt(h1 * 100)) + \(fmt(h2 * 100)) = \(fmt(R))", "Genau: \(fmt(exact))"]
                } else {
                    exact = a - b
                    R = (h1 - h2) * 100
                    expr = "\(fmt(a)) − \(fmt(b))"
                    steps = ["\(fmt(a)) ≈ \(fmt(h1 * 100)) und \(fmt(b)) ≈ \(fmt(h2 * 100))", "\(fmt(h1 * 100)) − \(fmt(h2 * 100)) = \(fmt(R))", "Genau: \(fmt(exact))"]
                }
            } else if lv == 2 {
                let A = pick([(49.0, 50.0), (51, 50), (48, 50), (98, 100), (102, 100), (19.9, 20), (29.95, 30), (4.95, 5), (199, 200), (301, 300), (9.8, 10), (39.9, 40), (79, 80), (21, 20)])
                let B = pick([(21.0, 20.0), (19, 20), (31, 30), (29, 30), (52, 50), (48, 50), (11, 10), (9, 10), (101, 100), (99, 100), (61, 60)])
                u = isInt(A.0) ? "" : "€"
                exact = clean(A.0 * B.0)
                R = A.1 * B.1
                expr = "\(F(A.0, u)) · \(fmt(B.0))"
                steps = ["\(F(A.0, u)) ≈ \(F(A.1, u)) und \(fmt(B.0)) ≈ \(fmt(B.1))", "\(F(A.1, u)) · \(fmt(B.1)) = \(F(R, u))", "Genau: \(F(exact, u))"]
            } else {
                let k = pick(["p", "z", "fx"])
                u = "€"
                if k == "p" {
                    let P = pick([(19.0, 20.0), (21, 20), (9, 10), (11, 10), (4.9, 5), (5.1, 5), (24, 25), (26, 25), (49, 50), (51, 50)])
                    let G = pick([(2980.0, 3000.0), (3020, 3000), (1990, 2000), (4010, 4000), (5990, 6000), (7950, 8000), (9980, 10000), (798, 800), (1205, 1200)])
                    exact = clean((P.0 * G.0) / 100)
                    R = (P.1 * G.1) / 100
                    expr = "\(fmt(P.0)) % von \(eur(G.0))"
                    steps = ["\(fmt(P.0)) % ≈ \(js(P.1)) % und \(eur(G.0)) ≈ \(eur(G.1))", "\(js(P.1)) % von \(eur(G.1)) = \(eur(R))", "Genau: \(eur(exact))"]
                } else if k == "z" {
                    let P = pick([(4.1, 4.0), (2.9, 3), (3.1, 3), (1.9, 2), (5.2, 5)])
                    let K = pick([(9950.0, 10000.0), (20100, 20000), (4980, 5000), (30200, 30000), (7990, 8000)])
                    exact = clean((P.0 * K.0) / 100)
                    R = (P.1 * K.1) / 100
                    expr = "Jahreszinsen: \(eur(K.0)) zu \(fmt(P.0)) %"
                    steps = ["\(eur(K.0)) ≈ \(eur(K.1)) und \(fmt(P.0)) % ≈ \(js(P.1)) %", "\(js(P.1)) % von \(eur(K.1)) = \(eur(R))", "Genau: \(eur(exact))"]
                } else {
                    let rate = pick([(1.09, 1.1, "USD", "US-Dollar"), (1.11, 1.1, "USD", "US-Dollar"), (1.19, 1.2, "USD", "US-Dollar"), (0.89, 0.9, "CHF", "Franken"), (0.91, 0.9, "CHF", "Franken"), (0.79, 0.8, "GBP", "Pfund"), (0.81, 0.8, "GBP", "Pfund")])
                    let A = pick([(2010.0, 2000.0), (1990, 2000), (3020, 3000), (4980, 5000), (995, 1000)])
                    exact = clean(A.0 * rate.0)
                    R = clean(A.1 * rate.1)
                    u = rate.2
                    expr = "\(eur(A.0)) in \(rate.3) (Kurs \(fmt(rate.0, 2)))"
                    steps = ["\(eur(A.0)) ≈ \(eur(A.1)) und \(fmt(rate.0, 2)) ≈ \(fmt(rate.1, 1))", "\(fmt(A.1)) · \(fmt(rate.1, 1)) = \(F(R, u))", "Genau: \(F(exact, u))"]
                }
            }
            // Plausibilitätscheck (Stimmt das?)
            if chance(0.3) {
                let ok = chance(0.5)
                let shown = ok ? exact : pick(lv == 1 ? (exact > 150 ? [exact + 100, exact - 100, exact * 10] : [exact + 100, exact * 10]) : [exact * 10, clean(exact / 10)])
                return Raw(q: "\(expr) = \(F(shown, u))", label: "Plausibilitätscheck: Kann das stimmen?", a: exact, unit: u,
                           steps: ok ? steps + ["Das Ergebnis ist plausibel."] : steps + ["\(F(shown, u)) kann nicht stimmen."], tf: ok)
            }
            let wrongs = lv == 1 ? [R + 100, R > 100 ? R - 100 : R + 200, R * 10] : [R * 10, clean(R / 10), pick([R * 2, clean(R / 2)])]
            let opts = shuffle([R] + wrongs)
            return Raw(q: "\(expr) ≈ ?", label: "Überschlage: Welcher Wert passt am besten?", a: R, unit: u, steps: steps,
                       options: opts.map { F($0, u) }, correct: opts.firstIndex(of: R))
        }
    )

    static let unit = LearnUnit(id: "u2", title: "Rechentricks", desc: "Profi-Abkürzungen, mit denen du schneller rechnest als der Taschenrechner.", color: "#0b7a75", skills: [dbl, m5, m9, est])
}
