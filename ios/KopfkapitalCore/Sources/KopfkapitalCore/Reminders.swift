import Foundation

// Tägliche Erinnerung und Laufzeit der Installation. Hier wird nur geplant (und getestet);
// die App trägt das Ergebnis beim System ein.

/// Welche Erinnerung kommt an welchem Tag? Geplant werden die nächsten 7 Tage – bei jedem Öffnen und Speichern neu.
/// Heute nur, solange das Tagesziel offen ist; wer heute schon geübt hat, bekommt den Rest bis zum Ziel genannt
/// statt einer Serien-Warnung. Läuft die Installation ab (kostenlose Apple-ID: 7 Tage), steht das in der Erinnerung.
public enum ReminderPlan {
    public struct Entry: Equatable {
        /// 0 = heute, 1 = morgen …
        public let offset: Int
        public let when: Date
        public let title: String
        public let body: String
    }

    public static let days = 7

    static let titles = ["Zeit fürs Kopfrechnen", "Kurze Runde?", "Kopfkapital"]
    static let texts = [
        "Fünf Minuten Kopfrechnen – dein Kopfkapital wartet.",
        "Prozente, Zinsen, Devisen: Eine kurze Lektion hält dich fit.",
        "Taler freut sich auf eine Runde mit dir!",
        "Ein paar Aufgaben am Tag machen den Unterschied.",
        "Dreisatz oder Zinsrechnung? Heute ist ein guter Tag zum Üben.",
        "Bleib im Kopf beweglich – eine Lektion dauert nur ein paar Minuten.",
        "Kleine Übung, große Wirkung: Rechne heute eine Lektion.",
        "Dein Tagesziel wartet. Los geht’s!",
    ]

    /// `expires`: Zeitpunkt, ab dem die App ohne erneutes Aufspielen nicht mehr startet (nil: unbegrenzt)
    public static func entries(_ s: AppState, now: Date = Date(), expires: Date? = nil) -> [Entry] {
        guard s.settings.reminder else { return [] }
        let cal = Day.calendar
        let today = Day.str(now)
        let xp = s.todayXP(today)
        let goal = max(1, s.settings.goal)
        let streak = s.streak(today)
        var out: [Entry] = []
        for k in 0 ..< days {
            guard let day = cal.date(byAdding: .day, value: k, to: now) else { continue }
            var dc = cal.dateComponents([.year, .month, .day], from: day)
            dc.hour = min(23, max(0, s.settings.reminderHour))
            dc.minute = min(59, max(0, s.settings.reminderMinute))
            guard let when = cal.date(from: dc), when > now else { continue }
            func add(_ title: String, _ body: String) { out.append(Entry(offset: k, when: when, title: title, body: body)) }

            if let e = expires {
                if when >= e {
                    // Ab hier startet die App nicht mehr: einmal Bescheid geben, danach Ruhe
                    add("Kopfkapital braucht deinen Mac",
                        "Die Installation ist abgelaufen. Spiel die App am Mac neu auf – dein Fortschritt bleibt erhalten.")
                    return out
                }
                let left = Day.count(from: Day.str(when), to: Day.str(e)) - 1
                if left <= 1 {
                    // Wichtiger als alles andere, auch wenn das Tagesziel heute schon erreicht ist
                    add(left <= 0 ? "Kopfkapital läuft heute ab" : "Kopfkapital läuft morgen ab",
                        "Schließ dein iPhone an den Mac an und spiel die App neu auf – dein Fortschritt bleibt erhalten.")
                    continue
                }
            }
            if k == 0 && xp >= goal { continue } // Tagesziel schon erreicht: heute nicht mehr stören
            if k == 0 && xp > 0 {
                add("Fast geschafft!", "Noch \(goal - xp) XP bis zu deinem Tagesziel – eine kurze Lektion genügt.")
            } else if k == 0 && streak > 0 {
                add(streak == 1 ? "Bleib dran!" : "\(streak) Tage in Folge",
                    streak == 1 ? "Gestern ging’s los – lerne heute weiter, damit deine Serie wächst."
                        : "Halte deine Serie! Ein paar Minuten Kopfrechnen genügen.")
            } else if k == 1 && xp > 0 {
                add("Deine Serie: \(streak) \(streak == 1 ? "Tag" : "Tage")", "Mach heute weiter, damit sie wächst!")
            } else if k == days - 1 {
                // Kommt nur an, wenn die App fast eine Woche nicht geöffnet wurde
                add("Lange nicht gesehen", "Taler vermisst dich! Eine kurze Lektion bringt dich wieder in Schwung.")
            } else {
                // Text hängt vom Kalendertag ab: wechselt täglich durch alle Texte und bleibt beim Neuplanen gleich
                let n = Day.number(Day.str(when)) ?? k
                add(titles[n % titles.count], texts[n % texts.count])
            }
        }
        return out
    }
}

/// Laufzeit einer Installation. Mit der kostenlosen Apple-ID gilt sie 7 Tage, dann muss die App neu aufgespielt werden.
public enum InstallationTerm {
    /// Ablaufdatum aus dem Signierprofil der App („embedded.mobileprovision“). Die Datei ist signiert und binär,
    /// enthält die Angaben aber als lesbare Eigenschaftsliste. nil: kein Profil oder nicht lesbar.
    public static func expiration(inProfile data: Data) -> Date? {
        guard let start = data.range(of: Data("<plist".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound ..< data.endIndex),
              let list = try? PropertyListSerialization.propertyList(from: Data(data[start.lowerBound ..< end.upperBound]), format: nil),
              let dict = list as? [String: Any]
        else { return nil }
        return dict["ExpirationDate"] as? Date
    }

    /// Hinweis im Profil: „Läuft in 6 Tagen ab“ – oder „heute um 14:05 Uhr“
    public struct Info: Equatable {
        /// Kalendertage bis zum Ablauf (0 = heute)
        public let days: Int
        public let title: String
        /// Datum und Uhrzeit: „28. Dezember 2026, 14:05 Uhr“
        public let until: String
        /// Bald neu aufspielen (heute oder morgen)
        public var urgent: Bool { days <= 1 }
    }

    /// Nur für kurze Laufzeiten (höchstens 14 Tage) – ein Jahresprofil braucht keinen Hinweis.
    public static func info(expires: Date?, now: Date = Date()) -> Info? {
        guard let e = expires else { return nil }
        let days = e <= now ? 0 : max(0, Day.count(from: Day.str(now), to: Day.str(e)) - 1)
        guard days <= 14 else { return nil }
        let c = Day.calendar.dateComponents([.hour, .minute], from: e)
        let time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) + " Uhr"
        let title: String
        if e <= now { title = "Installation abgelaufen" }
        else if days == 0 { title = "Läuft heute um \(time) ab" }
        else if days == 1 { title = "Läuft morgen um \(time) ab" }
        else { title = "Läuft in \(days) Tagen ab" }
        return Info(days: days, title: title, until: "\(Day.long(Day.str(e))), \(time)")
    }
}
