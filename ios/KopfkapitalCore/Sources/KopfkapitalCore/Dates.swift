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
