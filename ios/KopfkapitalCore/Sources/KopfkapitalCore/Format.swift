import Foundation

// Zahlen wie in JavaScript behandeln (die Lerninhalte rechnen durchgehend mit Double)
// und deutsch formatieren: 1234.5 → „1.234,5“.

/// Geschütztes Leerzeichen zwischen Zahl und Einheit.
public let NB = "\u{00A0}"

/// Rest wie `%` in JavaScript (Vorzeichen des Dividenden).
public func % (a: Double, b: Double) -> Double { a.truncatingRemainder(dividingBy: b) }

/// `Math.round`: bei .5 Richtung +∞.
public func jsRound(_ x: Double) -> Double {
    guard x.isFinite else { return x }
    let f = x.rounded(.down)
    return x - f >= 0.5 ? f + 1 : f
}

/// `Number.isInteger`
public func isInt(_ x: Double) -> Bool { x.isFinite && x == x.rounded(.towardZero) }

/// Zahl so ausgeben, wie JavaScript sie in `${x}` einsetzt (1 → "1", 1.5 → "1.5").
public func js(_ x: Double) -> String {
    if x.isNaN { return "NaN" }
    if x.isInfinite { return x < 0 ? "-Infinity" : "Infinity" }
    if isInt(x), abs(x) < 1e18 { return String(Int64(x)) }
    return "\(x)"
}

/// Entfernt Gleitkomma-Rauschen (0,1 + 0,2 → 0,3).
public func clean(_ x: Double) -> Double { jsRound(x * 1e6) / 1e6 }

public func gcd(_ a0: Double, _ b0: Double) -> Double {
    var a = abs(a0)
    var b = abs(b0)
    while b != 0 { (a, b) = (b, a % b) }
    return a == 0 ? 1 : a
}

/// Kürzt a/b; funktioniert auch für Dezimalzahlen mit bis zu 4 Stellen.
public func reduceFrac(_ a: Double, _ b: Double) -> (Double, Double) {
    let k = 10000.0
    let x = jsRound(a * k)
    let y = jsRound(b * k)
    let g = gcd(x, y)
    return (x / g, y / g)
}

/// Anzahl der Nachkommastellen (max. 6).
public func decimals(_ x: Double) -> Int {
    let s = js(clean(x))
    guard let i = s.firstIndex(of: ".") else { return 0 }
    return s.distance(from: i, to: s.endIndex) - 1
}

/// true, wenn x höchstens d Nachkommastellen hat.
public func hasMaxDec(_ x: Double, _ d: Int = 2) -> Bool {
    let p = pow(10.0, Double(d))
    return abs(x * p - jsRound(x * p)) < 1e-6
}

private let pow10Table: [UInt64] = (0 ... 19).map { n in (0 ..< n).reduce(UInt64(1)) { acc, _ in acc * 10 } }

/// `Number.prototype.toFixed` – exakt wie in JavaScript (rechnet mit dem genauen Binärwert,
/// bei genau halben Werten wird aufgerundet).
public func jsToFixed(_ value: Double, _ f: Int) -> String {
    if value.isNaN { return "NaN" }
    if value.isInfinite { return value < 0 ? "-Infinity" : "Infinity" }
    var x = value
    var neg = false
    if x < 0 {
        neg = true
        x = -x
    }
    let p10 = pow10Table[f]
    var n: UInt64 = 0
    if x == 0 || x.isSubnormal {
        n = 0
    } else if x * Double(p10) >= 9.0e18 {
        return String(format: "%.\(f)f", value)
    } else {
        let m = UInt64(x.significandBitPattern) | (UInt64(1) << 52)
        let shift = Int(x.exponent) - 52
        if shift >= 0 {
            n = (m << UInt64(shift)) * p10
        } else {
            let k = -shift
            let (hi, lo) = m.multipliedFullWidth(by: p10)
            var q: UInt64
            var rHi: UInt64
            var rLo: UInt64
            var halfHi: UInt64 = 0
            var halfLo: UInt64 = 0
            if k >= 128 {
                q = 0
                rHi = hi
                rLo = lo
                halfHi = UInt64.max // größer als jeder Rest
                halfLo = UInt64.max
            } else if k >= 64 {
                let s = k - 64
                q = s == 0 ? hi : hi >> UInt64(s)
                rHi = s == 0 ? 0 : hi & ((UInt64(1) << UInt64(s)) - 1)
                rLo = lo
                if k - 1 >= 64 { halfHi = UInt64(1) << UInt64(k - 1 - 64) } else { halfLo = UInt64(1) << UInt64(k - 1) }
            } else {
                q = (lo >> UInt64(k)) | (hi << UInt64(64 - k))
                rHi = 0
                rLo = lo & ((UInt64(1) << UInt64(k)) - 1)
                halfLo = UInt64(1) << UInt64(k - 1)
            }
            let geHalf = rHi > halfHi || (rHi == halfHi && rLo >= halfLo)
            n = geHalf ? q + 1 : q
        }
    }
    var s = String(n)
    if f > 0 {
        if s.count <= f { s = String(repeating: "0", count: f - s.count + 1) + s }
        s.insert(".", at: s.index(s.endIndex, offsetBy: -f))
    }
    return (neg ? "-" : "") + s
}

/// Tausenderpunkte in eine Ziffernfolge einfügen.
func groupThousands(_ digits: String) -> String {
    let chars = Array(digits)
    var out = ""
    for (i, c) in chars.enumerated() {
        if i > 0, (chars.count - i) % 3 == 0 { out.append(".") }
        out.append(c)
    }
    return out
}

/// Zahl im deutschen Format: 1234.5 → "1.234,5". dec = feste Nachkommastellen.
public func fmt(_ x0: Double, _ dec: Int? = nil) -> String {
    let x = clean(x0)
    var s: String
    if let dec {
        s = jsToFixed(x, dec)
    } else {
        s = jsToFixed(x, 4)
        if s.contains(".") {
            while s.last == "0" { s.removeLast() }
            if s.last == "." { s.removeLast() }
        }
    }
    var neg = false
    if s.hasPrefix("-") {
        neg = true
        s.removeFirst()
    }
    let parts = s.split(separator: ".", omittingEmptySubsequences: false)
    let i = groupThousands(String(parts[0]))
    let f = parts.count > 1 ? String(parts[1]) : ""
    return (neg ? "−" : "") + i + (f.isEmpty ? "" : "," + f)
}

/// Eurobetrag: ganze Beträge ohne Cent, sonst immer zwei Nachkommastellen.
public func eur(_ x0: Double) -> String {
    let x = clean(x0)
    return (isInt(x) ? fmt(x) : fmt(x, 2)) + NB + "€"
}

public func pc(_ x: Double) -> String { fmt(x) + NB + "%" }

/// Zahl mit Einheit formatieren.
public func withUnit(_ x: Double, _ u: String = "") -> String {
    if u == "€" { return eur(x) }
    if u == "%" { return pc(x) }
    return fmt(x) + (u.isEmpty ? "" : NB + u)
}

/// Einzahl nach einer alleinstehenden 1: „1 Monat“ statt „1 Monate“ (ebenso Tag, Jahr, Rate, Teil, Prozentpunkt).
/// „21 Tage“, „0,1 Prozentpunkte“ oder „1 Tagen“ bleiben unverändert.
public func singular(_ s: String) -> String {
    guard s.contains("1") else { return s }
    var out = s
    for (pl, sg) in singularForms {
        out = out.replacingOccurrences(of: "(?<![0-9.,])1([ \\u00A0])" + pl + "(?![A-Za-zÄÖÜäöüß])", with: "1$1" + sg, options: .regularExpression)
    }
    return out
}

private let singularForms: [(String, String)] = [("Monate", "Monat"), ("Tage", "Tag"), ("Jahre", "Jahr"), ("Raten", "Rate"), ("Teile", "Teil"), ("Prozentpunkte", "Prozentpunkt")]

/// Formatiert die Tastatureingabe (Ziffern + Komma) mit Tausenderpunkten.
public func fmtTyping(_ s: String) -> String {
    if s.isEmpty { return "" }
    let parts = s.split(separator: ",", omittingEmptySubsequences: false)
    let ii = groupThousands(String(parts[0]))
    return parts.count > 1 ? ii + "," + parts[1] : ii
}

/// "1250,5" → 1250.5 ; leere oder ungültige Eingabe → NaN
public func parseInput(_ s: String?) -> Double {
    guard let s else { return .nan }
    var t = s.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ".", with: "")
    if let r = t.range(of: ",") { t.replaceSubrange(r, with: ".") }
    if t.isEmpty || t == "." { return .nan }
    var rest = Substring(t)
    if rest.first == "-" { rest = rest.dropFirst() }
    var seenDot = false
    for c in rest {
        if c == "." {
            if seenDot { return .nan }
            seenDot = true
        } else if !("0" ... "9").contains(c) {
            return .nan
        }
    }
    return Double(t) ?? .nan
}

/// Leerer Text zählt wie in JavaScript als „nicht gesetzt“.
func nonEmpty(_ s: String?) -> String? {
    guard let s, !s.isEmpty else { return nil }
    return s
}
