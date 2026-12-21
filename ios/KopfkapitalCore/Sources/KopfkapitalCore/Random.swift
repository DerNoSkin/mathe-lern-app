import Foundation

// Zufall wie in der Web-Version (util.js): ohne Seed systemweiter Zufall,
// mit Seed der Generator „mulberry32“ – Bit für Bit gleich, damit Tests beide Versionen vergleichen können.

public enum Rand {
    static var seeded = false
    static var s0: UInt32 = 1

    /// Seed setzen (nil = echter Zufall).
    public static func setSeed(_ n: Int?) {
        guard let n else {
            seeded = false
            return
        }
        seeded = true
        let v = UInt32(truncatingIfNeeded: n)
        s0 = v == 0 ? 1 : v
    }

    /// Zahl in [0, 1).
    public static func next() -> Double {
        guard seeded else { return Double.random(in: 0 ..< 1) }
        s0 = s0 &+ 0x6D2B_79F5
        var t = s0
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296.0
    }
}

public func rnd() -> Double { Rand.next() }

/// Ganzzahl zwischen a und b (inklusive).
public func ri(_ a: Double, _ b: Double) -> Double { a + floor(rnd() * (b - a + 1)) }

public func pick<T>(_ arr: [T]) -> T { arr[Int(floor(rnd() * Double(arr.count)))] }

public func chance(_ p: Double) -> Bool { rnd() < p }

public func shuffle<T>(_ arr: [T]) -> [T] {
    var a = arr
    var i = a.count - 1
    while i > 0 {
        let j = Int(floor(rnd() * Double(i + 1)))
        a.swapAt(i, j)
        i -= 1
    }
    return a
}

/// Gewichtete Auswahl: [(Wert, Gewicht)].
public func weighted<T>(_ items: [(T, Double)]) -> T {
    let total = items.reduce(0) { $0 + $1.1 }
    var r = rnd() * total
    for (v, w) in items {
        r -= w
        if r <= 0 { return v }
    }
    return items[items.count - 1].0
}
