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

    public static func add(_ s: String, _ n: Int) -> String {
        let d = calendar.date(byAdding: .day, value: n, to: parse(s)) ?? parse(s)
        return str(d)
    }

    /// Wochentag 0 = Sonntag … 6 = Samstag.
    public static func weekday(_ s: String) -> Int { calendar.component(.weekday, from: parse(s)) - 1 }

    public static let weekdays = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    static let months = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]

    /// Anzahl Kalendertage von `from` bis `to` (beide mitgezählt); 0, wenn `to` vor `from` liegt.
    public static func count(from: String, to: String) -> Int {
        let d = Int((parse(to).timeIntervalSince(parse(from)) / 86400).rounded())
        return max(0, d + 1)
    }

    /// Montag der Woche, in der `s` liegt
    public static func monday(_ s: String) -> String { add(s, -((weekday(s) + 6) % 7)) }

    /// "2026-12-21" → "21.12."
    public static func short(_ s: String) -> String {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return s }
        return "\(p[2]).\(p[1])."
    }

    public static let monthsShort = ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"]

    /// "2026-12-21" → "Dezember 2026"
    public static func month(_ s: String) -> String {
        let c = calendar.dateComponents([.year, .month], from: parse(s))
        return "\(months[(c.month ?? 1) - 1]) \(c.year ?? 2000)"
    }

    /// "2026-12-21" → "21. Dezember 2026"
    public static func long(_ s: String) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: parse(s))
        return "\(c.day ?? 1). \(months[(c.month ?? 1) - 1]) \(c.year ?? 2000)"
    }
}

/// Millisekunden → "m:ss"
public func mmss(_ ms: Double) -> String {
    let s = max(0, Int(jsRound(ms / 1000)))
    return "\(s / 60):" + String(format: "%02d", s % 60)
}
