import Foundation

// Einheit 1: Grundlagen (Port von u01-grundlagen.js)

enum U01 {
    static let add = Skill(
        id: "add", title: "Addieren", sym: "+", desc: "Zehner und Einer zerlegen",
        card: [
            .p("Im Kopf rechnest du am schnellsten, wenn du Zahlen **zerlegst**: erst die Zehner dazu, dann die Einer."),
            .ex("47 + 38", ["47 + 30 = 77", "77 + 8 = 85"]),
            .tip("Liegt eine Zahl knapp unter einem Zehner, runde auf und gleiche aus: 47 + 38 = 47 + 40 − 2 = 85."),
            .p("Im Bankalltag brauchst du das ständig: beim Zusammenzählen von Buchungen, Einzahlungen oder Gebühren."),
        ],
        gen: { lv in
            var a = 0.0, b = 0.0
            if lv == 1 {
                repeat {
                    a = ri(12, 78)
                    b = ri(11, 69)
                } while (a % 10) + (b % 10) >= 10 || a + b >= 100 || a % 10 == 0 || b % 10 == 0
            } else if lv == 2 {
                repeat {
                    a = ri(15, 89)
                    b = ri(15, 89)
                } while (a % 10) + (b % 10) < 10
            } else {
                repeat {
                    a = ri(125, 789)
                    b = ri(36, 489)
                } while (a % 10) + (b % 10) < 10 && (floor(a / 10) % 10) + (floor(b / 10) % 10) < 10
            }
            let s = a + b
            return Raw(q: "\(fmt(a)) + \(fmt(b))", a: s, expr: true, steps: addSteps(a, b), wrong: [s + 10, s - 10, s + 1, s - 1])
        }
    )

    static let sub = Skill(
        id: "sub", title: "Subtrahieren", sym: "−", desc: "Abziehen und Ergänzen",
        card: [
            .p("Abziehen funktioniert wie Addieren: erst die Zehner weg, dann die Einer."),
            .ex("72 − 38", ["72 − 30 = 42", "42 − 8 = 34"]),
            .tip("**Ergänzen** statt abziehen: Bei 100 − 37 zählst du hoch: 37 → 40 (+3) → 100 (+60). Ergebnis: 63. So zählen Kassierer das Wechselgeld."),
            .p("Liegt die abzuziehende Zahl knapp unter einem Zehner, runde: 72 − 38 = 72 − 40 + 2 = 34."),
        ],
        gen: { lv in
            var a = 0.0, b = 0.0
            if lv == 1 {
                repeat {
                    a = ri(35, 99)
                    b = ri(11, a - 10)
                } while a % 10 < b % 10 || b % 10 == 0
            } else if lv == 2 {
                repeat {
                    a = ri(41, 99)
                    b = ri(12, a - 6)
                } while a % 10 >= b % 10
            } else {
                let kind = pick(["h", "t", "x"])
                if kind == "h" {
                    b = ri(11, 89)
                    if b % 10 == 0 { b += 3 }
                    return Raw(q: "100 − \(js(b))", a: 100 - b, expr: true, steps: ergSteps(b, 100), wrong: [110 - b, 90 - b, 101 - b])
                }
                if kind == "t" {
                    b = ri(101, 899)
                    if b % 10 == 0 { b += 7 }
                    return Raw(q: "\(fmt(1000)) − \(fmt(b))", a: 1000 - b, expr: true, steps: ergSteps(b, 1000), wrong: [1100 - b, 990 - b, 1010 - b])
                }
                repeat {
                    a = ri(210, 980)
                    b = ri(45, a - 60)
                } while a % 10 >= b % 10 || b % 10 == 0
            }
            let d = a - b
            return Raw(q: "\(fmt(a)) − \(fmt(b))", a: d, expr: true, steps: subSteps(a, b), wrong: [d + 10, d > 10 ? d - 10 : d + 20, d + 2, d - 2])
        }
    )

    static let mul = Skill(
        id: "mul", title: "Multiplizieren", sym: "×", desc: "Einmaleins, Nullen, Zerlegen",
        card: [
            .p("Das kleine Einmaleins ist dein Werkzeugkasten – je sicherer es sitzt, desto schneller rechnest du alles andere."),
            .p("Eine ganze Zahl mit 10, 100 oder 1.000 malnehmen heißt: **Nullen anhängen**."),
            .ex("6 · 300", ["6 · 3 = 18", "Zwei Nullen anhängen: 1.800"]),
            .ex("7 · 34", ["7 · 30 = 210", "7 · 4 = 28", "210 + 28 = 238"]),
            .tip("Bei Zahlen mit 9 rechnest du einfacher mit 10: 9 · 7 = 70 − 7 = 63."),
        ],
        gen: { lv in
            if lv == 1 {
                let a = ri(3, 9)
                let b = ri(2, 9)
                let r = a * b
                let steps: [String]
                if a == 9 || b == 9 {
                    let o = a == 9 ? b : a
                    steps = ["\(js(o)) · 10 = \(js(o * 10))", "\(js(o * 10)) − \(js(o)) = \(js(r))"]
                } else if a == 5 || b == 5 {
                    let o = a == 5 ? b : a
                    steps = ["\(js(o)) · 10 = \(js(o * 10))", "\(js(o * 10)) : 2 = \(js(r))"]
                } else {
                    steps = ["\(js(a)) · \(js(b)) = \(js(r))", "Kleines Einmaleins – am besten auswendig lernen."]
                }
                return Raw(q: "\(js(a)) · \(js(b))", a: r, expr: true, steps: steps, wrong: [r + a, r - a, r + b, r + 1])
            }
            if lv == 2 {
                if chance(0.6) {
                    let a = ri(2, 9)
                    let b = ri(2, 9)
                    let z = pick([1.0, 1, 2])
                    let bb = b * pow(10, z)
                    let r = a * bb
                    return Raw(q: "\(js(a)) · \(fmt(bb))", a: r, expr: true,
                               steps: ["\(js(a)) · \(js(b)) = \(js(a * b))", "\(z == 1 ? "Eine Null" : "Zwei Nullen") anhängen: \(fmt(r))"],
                               wrong: [r * 10, r / 10, r + bb])
                }
                let n = ri(12, 99)
                let m = pick([10.0, 100, 1000])
                let z = jsRound(log10(m))
                let r = n * m
                return Raw(q: "\(js(n)) · \(fmt(m))", a: r, expr: true,
                           steps: ["· \(fmt(m)) → \(z == 1 ? "eine Null" : z == 2 ? "zwei Nullen" : "drei Nullen") anhängen", "\(js(n)) · \(fmt(m)) = \(fmt(r))"],
                           wrong: [r * 10, r / 10, n * m * 100])
            }
            let a = ri(3, 9)
            var b = ri(12, 98)
            if b % 10 == 0 { b += 3 }
            let t = b - (b % 10)
            let u = b % 10
            let r = a * b
            return Raw(q: "\(js(a)) · \(js(b))", a: r, expr: true,
                       steps: ["\(js(a)) · \(js(t)) = \(js(a * t))", "\(js(a)) · \(js(u)) = \(js(a * u))", "\(js(a * t)) + \(js(a * u)) = \(js(r))"],
                       wrong: [r + 10, r - 10, a * t + u, r + a])
        }
    )

    static let div = Skill(
        id: "div", title: "Dividieren", sym: "÷", desc: "Teilen und Zerlegen",
        card: [
            .p("Teilen ist Malnehmen rückwärts: 56 : 7 = 8, weil 7 · 8 = 56."),
            .ex("84 : 6", ["84 = 60 + 24", "60 : 6 = 10", "24 : 6 = 4", "10 + 4 = 14"]),
            .p("Durch 10, 100 oder 1.000 teilen heißt: **Nullen streichen**. 4.500 : 100 = 45."),
            .tip("Durch 5 teilen = verdoppeln und durch 10 teilen: 340 : 5 = 680 : 10 = 68."),
            .tip("Durch 4 teilen = zweimal halbieren: 96 : 4 → 48 → 24."),
        ],
        gen: { lv in
            if lv == 1 {
                let a = ri(2, 9)
                let b = ri(2, 9)
                let c = a * b
                return Raw(q: "\(js(c)) : \(js(a))", a: b, expr: true, steps: ["\(js(a)) · \(js(b)) = \(js(c))", "also \(js(c)) : \(js(a)) = \(js(b))"], wrong: [b + 1, b - 1, a == b ? b + 2 : a])
            }
            if lv == 2 {
                if chance(0.7) {
                    let d = ri(3, 8)
                    let q = ri(11, floor(99 / d))
                    let c = d * q
                    return Raw(q: "\(js(c)) : \(js(d))", a: q, expr: true, steps: divSteps(c, d), wrong: [q + 1, q - 1, q + 10])
                }
                let r = ri(12, 95)
                let m = pick([10.0, 100])
                let c = r * m
                return Raw(q: "\(fmt(c)) : \(js(m))", a: r, expr: true, steps: divSteps(c, m), wrong: [r * 10, r / 10, c / 1000])
            }
            let kind = pick(["x", "x", "5", "25"])
            if kind == "5" {
                let q = ri(21, 99)
                let c = q * 5
                return Raw(q: "\(fmt(c)) : 5", a: q, expr: true, steps: divSteps(c, 5), wrong: [q * 2, q + 10, q - 1])
            }
            if kind == "25" {
                let q = ri(5, 39)
                let c = q * 25
                return Raw(q: "\(fmt(c)) : 25", a: q, expr: true, steps: divSteps(c, 25), wrong: [q * 2, q + 4, q - 1])
            }
            var d = 0.0, q = 0.0, c = 0.0
            repeat {
                d = ri(3, 9)
                q = ri(21, 99)
                c = d * q
            } while c < 120 || c > 999
            return Raw(q: "\(fmt(c)) : \(js(d))", a: q, expr: true, steps: divSteps(c, d), wrong: [q + 1, q - 1, q + 10])
        }
    )

    static let unit = LearnUnit(id: "u1", title: "Grundlagen", desc: "Plus, minus, mal, geteilt – das Fundament für alles Weitere.", color: "#1240e0", skills: [add, sub, mul, div])
}
