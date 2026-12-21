import Foundation

// Lösungswege, die mehrere Einheiten gemeinsam nutzen (Port von helpers.js).

func F(_ x: Double, _ u: String = "") -> String { withUnit(x, u) }

/// Zerlegt eine ganze Zahl in Stellenwerte: 345 → [300, 40, 5]
func places(_ n: Double) -> [Double] {
    var out: [Double] = []
    var m = 1.0
    while m * 10 <= n { m *= 10 }
    while m >= 1 {
        let d = floor(n / m) % 10
        if d != 0 { out.append(d * m) }
        m /= 10
    }
    return out
}

func addSteps(_ a: Double, _ b: Double) -> [String] {
    let b0 = b % 10
    if b < 100, b0 >= 7 {
        let k = 10 - b0
        let up = b + k
        return ["\(fmt(b)) = \(fmt(up)) − \(js(k))", "\(fmt(a)) + \(fmt(up)) = \(fmt(a + up))", "\(fmt(a + up)) − \(js(k)) = \(fmt(a + b))"]
    }
    var S: [String] = []
    var acc = a
    for p in places(b) {
        S.append("\(fmt(acc)) + \(fmt(p)) = \(fmt(acc + p))")
        acc += p
    }
    return S
}

func subSteps(_ a: Double, _ b: Double) -> [String] {
    let b0 = b % 10
    if b < 100, b0 >= 7 {
        let k = 10 - b0
        let up = b + k
        return ["\(fmt(b)) = \(fmt(up)) − \(js(k))", "\(fmt(a)) − \(fmt(up)) = \(fmt(a - up))", "\(fmt(a - up)) + \(js(k)) = \(fmt(a - b))"]
    }
    var S: [String] = []
    var acc = a
    for p in places(b) {
        S.append("\(fmt(acc)) − \(fmt(p)) = \(fmt(acc - p))")
        acc -= p
    }
    return S
}

/// Ergänzen von x bis target (ganze Zahlen).
func ergSteps(_ x: Double, _ target: Double) -> [String] {
    var S: [String] = []
    var adds: [Double] = []
    var cur = x
    if cur % 10 != 0 {
        let k = 10 - (cur % 10)
        S.append("\(fmt(cur)) + \(js(k)) = \(fmt(cur + k))")
        adds.append(k)
        cur += k
    }
    if cur % 100 != 0, cur < target {
        let k = min(100 - (cur % 100), target - cur)
        S.append("\(fmt(cur)) + \(fmt(k)) = \(fmt(cur + k))")
        adds.append(k)
        cur += k
    }
    if cur < target {
        let k = target - cur
        S.append("\(fmt(cur)) + \(fmt(k)) = \(fmt(target))")
        adds.append(k)
    }
    if adds.count > 1 { S.append("Ergänzt: \(adds.map { fmt($0) }.joined(separator: " + ")) = \(fmt(target - x))") }
    return S
}

/// Wechselgeld durch Ergänzen (Beträge in Euro).
func changeSteps(_ price: Double, _ paid: Double) -> [String] {
    var S: [String] = []
    var adds: [Double] = []
    var cur = jsRound(price * 100)
    let target = jsRound(paid * 100)
    func step(_ to: Double) {
        let k = to - cur
        if k <= 0 { return }
        S.append("\(F(cur / 100, "€")) + \(F(k / 100, "€")) = \(F(to / 100, "€"))")
        adds.append(k)
        cur = to
    }
    if cur % 100 != 0 { step(min(ceil(cur / 100) * 100, target)) }
    if cur % 1000 != 0, cur < target { step(min(ceil(cur / 1000) * 1000, target)) }
    if cur % 10000 != 0, cur < target { step(min(ceil(cur / 10000) * 10000, target)) }
    if cur < target { step(target) }
    if adds.count > 1 {
        S.append("Rückgeld: \(adds.map { F($0 / 100, "€") }.joined(separator: " + ")) = \(F((target - jsRound(price * 100)) / 100, "€"))")
    } else if adds.count == 1 {
        S.append("Rückgeld: \(F((target - jsRound(price * 100)) / 100, "€"))")
    }
    return S
}

func halfSteps(_ x: Double, _ u: String = "") -> [String] {
    let r = clean(x / 2)
    if isInt(x), x % 2 == 0, x <= 100 { return ["Hälfte von \(F(x, u)) = \(F(r, u))"] }
    let a: Double
    if !isInt(x) { a = floor(x) }
    else if x < 100 { a = x - (x % 10) }
    else if x < 1000 { a = x - (x % 100) }
    else { a = x - (x % 1000) }
    let b = clean(x - a)
    if b == 0 || a == 0 { return ["Hälfte von \(F(x, u)) = \(F(r, u))"] }
    return ["Hälfte von \(F(a, u)) = \(F(a / 2, u))", "Hälfte von \(F(b, u)) = \(F(b / 2, u))", "\(F(a / 2, u)) + \(F(b / 2, u)) = \(F(r, u))"]
}

func dblSteps(_ x: Double, _ u: String = "") -> [String] {
    let r = clean(x * 2)
    let a: Double
    if !isInt(x) { a = floor(x) }
    else if x < 100 { a = x - (x % 10) }
    else { a = x - (x % 100) }
    let b = clean(x - a)
    if b == 0 || a == 0 { return ["\(F(x, u)) · 2 = \(F(r, u))"] }
    return ["\(F(a, u)) · 2 = \(F(a * 2, u))", "\(F(b, u)) · 2 = \(F(b * 2, u))", "\(F(a * 2, u)) + \(F(b * 2, u)) = \(F(r, u))"]
}

/// Lösungsweg für x : d.
func divSteps(_ x: Double, _ d: Double, _ u: String = "") -> [String] {
    let r = clean(x / d)
    if d > 10, d % 10 == 0, isInt(x), x % 10 == 0, d != 100, d != 1000 {
        var xx = x
        var dd = d
        while dd % 10 == 0, xx % 10 == 0 {
            dd /= 10
            xx /= 10
        }
        let rest = dd == 1 ? [] : divSteps(xx, dd, u)
        return ["Nullen kürzen: \(F(x, u)) : \(fmt(d)) = \(F(xx, u)) : \(fmt(dd))"] + (rest.isEmpty ? ["= \(F(r, u))"] : rest)
    }
    if d == 10 || d == 100 || d == 1000 {
        let n = jsRound(log10(d))
        return [": \(fmt(d)) → Komma \(js(n)) Stelle\(n > 1 ? "n" : "") nach links", "\(F(x, u)) : \(fmt(d)) = \(F(r, u))"]
    }
    if d == 2 { return halfSteps(x, u) }
    if d == 4 { return ["Durch 4 = zweimal halbieren", "\(F(x, u)) : 2 = \(F(x / 2, u))", "\(F(x / 2, u)) : 2 = \(F(r, u))"] }
    if d == 8 {
        return ["Durch 8 = dreimal halbieren", "\(F(x, u)) : 2 = \(F(x / 2, u))", "\(F(x / 2, u)) : 2 = \(F(x / 4, u))", "\(F(x / 4, u)) : 2 = \(F(r, u))"]
    }
    if d == 5 { return ["Durch 5 = verdoppeln und durch 10", "\(F(x, u)) · 2 = \(F(2 * x, u))", "\(F(2 * x, u)) : 10 = \(F(r, u))"] }
    if d == 25 { return ["Durch 25 = mal 4 und durch 100", "\(F(x, u)) · 4 = \(F(4 * x, u))", "\(F(4 * x, u)) : 100 = \(F(r, u))"] }
    for m in [1000.0, 100, 10, 1, 0.1, 0.01] {
        let k = floor(clean(x / (d * m)))
        if k >= 1 {
            let a = clean(k * d * m)
            let b = clean(x - a)
            if b == 0 {
                if m >= 10, isInt(x) { return ["\(fmt(x / m)) : \(fmt(d)) = \(fmt(k))", "also \(F(x, u)) : \(fmt(d)) = \(F(r, u))"] }
                return ["\(F(x, u)) : \(fmt(d)) = \(F(r, u))", "Probe: \(fmt(d)) · \(F(r, u)) = \(F(x, u))"]
            }
            return [
                "\(F(x, u)) = \(F(a, u)) + \(F(b, u))",
                "\(F(a, u)) : \(fmt(d)) = \(F(a / d, u))",
                "\(F(b, u)) : \(fmt(d)) = \(F(b / d, u))",
                "\(F(a / d, u)) + \(F(b / d, u)) = \(F(r, u))",
            ]
        }
    }
    return ["\(F(x, u)) : \(fmt(d)) = \(F(r, u))"]
}

/// Teilen durch einen Kurs mit Nachkommastellen: Komma verschieben, Probe.
func divRateSteps(_ amount: Double, _ rate: Double, _ uIn: String, _ uOut: String) -> [String] {
    let r = clean(amount / rate)
    var S: [String] = []
    var k = 1.0
    while !isInt(clean(rate * k)), k < 10000 { k *= 10 }
    if k > 1 { S.append("Komma verschieben: \(fmt(amount)) : \(fmt(rate)) = \(fmt(amount * k)) : \(fmt(rate * k))") }
    S.append("\(fmt(amount * k)) : \(fmt(rate * k)) = \(fmt(r))")
    S.append("Probe: \(fmt(r)) · \(fmt(rate)) = \(fmt(amount))\(uIn.isEmpty ? "" : " " + uIn) ✓")
    S.append("Ergebnis: \(F(r, uOut))")
    return S
}

let NAMED: [Double: String] = [0.5: "die Hälfte", 0.25: "ein Viertel", 0.75: "drei Viertel", 0.2: "ein Fünftel", 0.1: "ein Zehntel"]

/// Lösungsweg für f · n (f Dezimalfaktor).
func mulSteps(_ f: Double, _ n: Double, _ u: String = "") -> [String] {
    let R = clean(f * n)
    let ip = floor(f)
    let fp = clean(f - ip)
    if fp == 0 {
        if ip >= 10, ip % 10 == 0 { return ["\(F(n, u)) · \(fmt(ip / 10)) = \(F(n * ip / 10, u))", "· 10 = \(F(R, u))"] }
        return ["\(fmt(f)) · \(F(n, u)) = \(F(R, u))"]
    }
    if ip == 0 {
        if let name = NAMED[fp] { return ["\(fmt(f)) · \(F(n, u)) = \(name) von \(F(n, u))", "= \(F(R, u))"] }
        return ["\(fmt(f)) = \(fmt(fp * 100)) %"] + pctSteps(clean(fp * 100), n, u)
    }
    let a = clean(ip * n)
    let b = clean(fp * n)
    let second = NAMED[fp].map { "\(fmt(fp)) · \(F(n, u)) = \($0) = \(F(b, u))" } ?? "\(fmt(fp)) · \(F(n, u)) = \(F(b, u))"
    return ["\(fmt(ip)) · \(F(n, u)) = \(F(a, u))", second, "\(F(a, u)) + \(F(b, u)) = \(F(R, u))"]
}

/// Baukasten-Methode: p % von G.
func pctSteps(_ p: Double, _ G: Double, _ u: String = "") -> [String] {
    let W = clean((G * p) / 100)
    let t10 = clean(G / 10)
    let t1 = clean(G / 100)
    let f = { (x: Double) in F(x, u) }
    var S: [String] = []
    let intP = isInt(p)
    if p == 100 { S.append("100 % = das Ganze = \(f(G))") }
    else if p == 50 { S.append("50 % = die Hälfte: \(f(G)) : 2 = \(f(W))") }
    else if p == 25 { S.append("25 % = ein Viertel: \(f(G)) : 4 = \(f(W))") }
    else if p == 75 { S += ["25 % = \(f(G)) : 4 = \(f(G / 4))", "75 % = 3 · \(f(G / 4)) = \(f(W))"] }
    else if p == 20 { S += ["10 % = \(f(t10))", "20 % = 2 · \(f(t10)) = \(f(W))"] }
    else if p == 12.5 { S.append("12,5 % = ein Achtel: \(f(G)) : 8 = \(f(W))") }
    else if p == 10 { S.append("10 % → Komma eine Stelle nach links: \(f(W))") }
    else if p == 1 { S.append("1 % → Komma zwei Stellen nach links: \(f(W))") }
    else if intP, p % 10 == 0 { S += ["10 % = \(f(t10))", "\(js(p)) % = \(js(p / 10)) · \(f(t10)) = \(f(W))"] }
    else if p == 5 { S += ["10 % = \(f(t10))", "5 % = die Hälfte davon = \(f(W))"] }
    else if p == 15 { S += ["10 % = \(f(t10))", "5 % = \(f(t10 / 2))", "15 % = \(f(t10)) + \(f(t10 / 2)) = \(f(W))"] }
    else if intP, p % 10 == 5, p < 100 {
        let a = p - 5
        let wa = clean(t10 * (a / 10))
        S += ["10 % = \(f(t10))", "\(js(a)) % = \(f(wa))", "5 % = \(f(t10 / 2))", "\(js(p)) % = \(f(wa)) + \(f(t10 / 2)) = \(f(W))"]
    }
    else if p == 2.5 { S += ["10 % = \(f(t10))", "2,5 % = ein Viertel davon: \(f(t10)) : 4 = \(f(W))"] }
    else if p == 0.5 { S += ["1 % = \(f(t1))", "0,5 % = die Hälfte davon = \(f(W))"] }
    else if p == 19 { S += ["20 % = \(f(t10 * 2))", "1 % = \(f(t1))", "19 % = \(f(t10 * 2)) − \(f(t1)) = \(f(W))"] }
    else if p == 9 { S += ["10 % = \(f(t10))", "1 % = \(f(t1))", "9 % = \(f(t10)) − \(f(t1)) = \(f(W))"] }
    else if p == 18 { S += ["20 % = \(f(t10 * 2))", "2 % = \(f(t1 * 2))", "18 % = \(f(t10 * 2)) − \(f(t1 * 2)) = \(f(W))"] }
    else if p == 8 { S += ["10 % = \(f(t10))", "2 % = \(f(t1 * 2))", "8 % = \(f(t10)) − \(f(t1 * 2)) = \(f(W))"] }
    else if intP, p > 10, p < 15 {
        let k = p - 10
        S += ["10 % = \(f(t10))", "\(js(k)) % = \(f(t1 * k))", "\(js(p)) % = \(f(t10)) + \(f(t1 * k)) = \(f(W))"]
    }
    else if intP, p > 15, p < 18 {
        let k = p - 15
        let w15 = clean(t10 * 1.5)
        S += ["15 % = \(f(w15))", "\(js(k)) % = \(f(t1 * k))", "\(js(p)) % = \(f(w15)) + \(f(t1 * k)) = \(f(W))"]
    }
    else if p == 7 { S += ["5 % = \(f(t10 / 2))", "2 % = \(f(t1 * 2))", "7 % = \(f(t10 / 2)) + \(f(t1 * 2)) = \(f(W))"] }
    else if intP, p < 10 { S += ["1 % = \(f(t1))", "\(js(p)) % = \(js(p)) · \(f(t1)) = \(f(W))"] }
    else if intP, p > 90, p < 100 {
        let k = 100 - p
        S += ["\(js(k)) % = \(f(t1 * k))", "\(js(p)) % = \(f(G)) − \(f(t1 * k)) = \(f(W))"]
    }
    else if intP, p > 20, p < 100 {
        let tens = p - (p % 10)
        let units = p % 10
        let wt = clean(t10 * (tens / 10))
        let wu = clean(t1 * units)
        S += ["10 % = \(f(t10))", "\(js(tens)) % = \(f(wt))", "\(js(units)) % = \(f(wu))", "\(js(p)) % = \(f(wt)) + \(f(wu)) = \(f(W))"]
    }
    else if !intP, p < 10 {
        let ip = floor(p)
        let fp = clean(p - ip)
        let wi = clean(t1 * ip)
        let wf = clean(t1 * fp)
        if ip == 0 { S += ["1 % = \(f(t1))", "\(fmt(p)) % = \(fmt(p)) · \(f(t1)) = \(f(W))"] }
        else if ip == 1 { S += ["1 % = \(f(t1))", "\(fmt(fp)) % = \(f(wf))", "\(fmt(p)) % = \(f(wi)) + \(f(wf)) = \(f(W))"] }
        else { S += ["1 % = \(f(t1))", "\(js(ip)) % = \(f(wi))", "\(fmt(fp)) % = \(f(wf))", "\(fmt(p)) % = \(f(wi)) + \(f(wf)) = \(f(W))"] }
    }
    else { S += ["1 % = \(f(t1))", "\(fmt(p)) % = \(fmt(p)) · \(f(t1)) = \(f(W))"] }

    if intP, p < 10, G < 100, 100 % G == 0 || G == 75 {
        S.append("Tauschtrick: \(fmt(p)) % von \(fmt(G)) = \(fmt(G)) % von \(fmt(p)) = \(fmt(W))")
    }
    return S
}

/// Bruch als Text, z. B. "3/8".
func fr(_ a: Double, _ b: Double) -> String { "\(js(a))/\(js(b))" }

/// Anteil eines Jahres als gekürzter Bruch (Zähler, Nenner) für t von T.
func yearPart(_ t: Double, _ T: Double) -> (Double, Double) { reduceFrac(t, T) }

/// "a : b · c" Rechnung für Anteil am Jahr, nur wenn Zwischenschritte glatt sind.
func partSteps(_ Zj: Double, _ a: Double, _ b: Double, _ u: String = "€") -> [String] {
    let Z = clean((Zj * a) / b)
    if a == 1 { return ["\(F(Zj, u)) : \(js(b)) = \(F(Z, u))"] }
    let step = clean(Zj / b)
    if hasMaxDec(step, 2) { return ["\(F(Zj, u)) : \(js(b)) = \(F(step, u))", "\(F(step, u)) · \(js(a)) = \(F(Z, u))"] }
    return ["\(F(Zj, u)) · \(js(a)) : \(js(b)) = \(F(Z, u))"]
}

/// Hängt eine Einheit an den letzten Schritt an.
func tagLast(_ steps: [String], _ u: String) -> [String] {
    steps.enumerated().map { i, x in i == steps.count - 1 && !u.isEmpty ? "\(x) \(u)" : x }
}

func dateStr(_ d: Double, _ m: Double) -> String {
    func pad(_ x: Double) -> String {
        let s = js(x)
        return s.count < 2 ? String(repeating: "0", count: 2 - s.count) + s : s
    }
    return "\(pad(d)).\(pad(m))."
}
