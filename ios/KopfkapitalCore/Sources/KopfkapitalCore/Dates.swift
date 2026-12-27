import Foundation

// Datum immer als lokaler Kalendertag "JJJJ-MM-TT" (nie UTC), wie in der Web-Version.

public enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }

    /// Heute (bzw. Tag von `date`) als "JJJJ-MM-TT".
    public static func str(_ date: Date = Date()) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    /// "JJJJ-MM-TT" → Datum (12 Uhr mittags, damit Zeitumstellungen nichts verschieben).
    public static func parse(_ s: String) -> Date {
        let p = s.split(separator: "-").map { Int($0) ?? 1 }
        var dc = DateComponents()
        dc.year = p.count > 0 ? p[0] : 2000
        dc.month = p.count > 1 ? p[1] : 1
        dc.day = p.count > 2 ? p[2] : 1
        dc.hour = 12
        return calendar.date(from: dc) ?? Date()
    }

    /// Fortlaufende Nummer eines Kalendertags (0 = 1. Januar 1970); nil, wenn `s` kein gültiges "JJJJ-MM-TT" ist.
    /// Reine Rechnung ohne Kalender und Zeitzone, daher viel schneller: Serie und Statistik gehen Tag für Tag durch.
    public static func number(_ s: String) -> Int? {
        let u = Array(s.utf8)
        guard u.count == 10, u[4] == 45, u[7] == 45 else { return nil }
        func int(_ r: Range<Int>) -> Int? {
            var v = 0
            for i in r {
                guard u[i] >= 48, u[i] <= 57 else { return nil }
                v = v * 10 + Int(u[i] - 48)
            }
            return v
        }
        guard let y = int(0 ..< 4), let m = int(5 ..< 7), let d = int(8 ..< 10),
              y >= 1, m >= 1, m <= 12, d >= 1, d <= length(ofMonth: m, year: y) else { return nil }
        // Rechenjahr beginnt im März, dann liegt der Schalttag am Ende
        let a = m <= 2 ? y - 1 : y
        let era = a / 400
        let yoe = a - era * 400
        let doy = (153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    /// Umkehrung von `number`: 0 → "1970-01-01"
    public static func string(_ number: Int) -> String {
        let z = number + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        let y = max(0, yoe + era * 400 + (m <= 2 ? 1 : 0))
        func two(_ v: Int) -> String { v < 10 ? "0\(v)" : "\(v)" }
        let ys = "\(y)"
        return String(repeating: "0", count: max(0, 4 - ys.count)) + ys + "-" + two(m) + "-" + two(d)
    }

    private static func length(ofMonth m: Int, year y: Int) -> Int {
        switch m {
        case 2: return (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    public static func add(_ s: String, _ n: Int) -> String {
        if let k = number(s) { return string(k + n) }
        let d = calendar.date(byAdding: .day, value: n, to: parse(s)) ?? parse(s)
        return str(d)
    }

    /// Wochentag 0 = Sonntag … 6 = Samstag.
    public static func weekday(_ s: String) -> Int {
        // Der 1. Januar 1970 war ein Donnerstag
        if let k = number(s) { return ((k + 4) % 7 + 7) % 7 }
        return calendar.component(.weekday, from: parse(s)) - 1
    }

    static let months = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]

    /// Anzahl Kalendertage von `from` bis `to` (beide mitgezählt); 0, wenn `to` vor `from` liegt.
    public static func count(from: String, to: String) -> Int {
        if let a = number(from), let b = number(to) { return max(0, b - a + 1) }
        let d = Int((parse(to).timeIntervalSince(parse(from)) / 86400).rounded())
        return max(0, d + 1)
    }

    /// Montag der Woche, in der `s` liegt
    public static func monday(_ s: String) -> String { add(s, -((weekday(s) + 6) % 7)) }

    private static func parts(_ s: String) -> (d: Int, m: Int, y: Int)? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, p[1] >= 1, p[1] <= 12 else { return nil }
        return (p[2], p[1], p[0])
    }

    /// "2026-12-21" → "21.12." (in der gewählten Sprache, ebenso die folgenden)
    public static func short(_ s: String) -> String { parts(s).map { I18n.rules.dayMonth($0.d, $0.m) } ?? s }

    /// "2026-12-21" → "21.12.2026"
    public static func shortYear(_ s: String) -> String { parts(s).map { I18n.rules.dayYear($0.d, $0.m, $0.y) } ?? s }

    static let monthsShort = ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"]

    /// "2026-12-21" → "Dezember 2026"
    public static func month(_ s: String) -> String { parts(s).map { "\(I18n.rules.months[$0.m - 1]) \($0.y)" } ?? s }

    /// "2026-12-21" → "21. Dezember 2026"
    public static func long(_ s: String) -> String { parts(s).map { I18n.rules.long($0.d, $0.m, $0.y) } ?? s }
}

/// Millisekunden → "m:ss"
public func mmss(_ ms: Double) -> String {
    let s = max(0, Int(jsRound(ms / 1000)))
    return "\(s / 60):" + String(format: "%02d", s % 60)
}
