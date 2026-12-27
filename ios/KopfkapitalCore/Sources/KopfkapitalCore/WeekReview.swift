import Foundation

// Wochenrückblick: die vergangene Woche (Montag bis Sonntag) mit der Woche davor verglichen, dazu ein Thema und ein Satz, der
// zu den Zahlen passt. Wie in der Web-App (js/week.js).

public struct WeekReview: Equatable, Identifiable {
    public enum Topic: Equatable {
        /// Am meisten verbessert
        case better(SkillTrend)
        /// Stärkstes Thema
        case strong(SkillStat)
    }

    /// Montag
    public let from: String
    /// Sonntag
    public let to: String
    public let now: PeriodStats
    /// nil, wenn in der Woche davor nicht gelernt wurde
    public let before: PeriodStats?
    public let topic: Topic?
    public let title: String
    public let text: String

    public var id: String { from }

    /// Liegt diese Woche direkt hinter uns? Nur dann gibt es im Lernpfad eine Karte.
    public static func isFresh(_ from: String, today: String = Day.str()) -> Bool { from == Day.add(Day.monday(today), -7) }

    /// Überschrift und Satz. Das Erfreulichste zuerst; war es weniger, steht es ehrlich da – ohne Vorwurf.
    static func verdict(_ now: PeriodStats, _ before: PeriodStats?, started: Bool) -> (title: String, text: String) {
        if now.activeDays == 7 { return (tr("Jeden Tag gelernt!"), tr("Sieben von sieben Tagen. Mehr Regelmäßigkeit geht nicht.")) }
        guard let before else {
            return started
                ? (tr("Schön, dass du wieder da bist!"), tr("Nach einer Pause ist der Wiedereinstieg das Schwerste, und den hast du geschafft."))
                : (tr("Der Anfang ist gemacht!"), tr("Das war deine erste Woche. Ab jetzt siehst du hier jeden Montag, wie es weitergeht."))
        }
        var surer = false
        var faster = false
        if now.answers >= 20, before.answers >= 20 {
            if let a = now.accuracy, let b = before.accuracy { surer = a - b >= 0.03 }
            if let a = now.avgAnswerMs, let b = before.avgAnswerMs { faster = a <= 0.95 * b }
        }
        if 10 * now.xp >= 11 * before.xp {
            return (tr("Mehr geschafft als davor!"), surer ? tr("Mehr XP und dazu noch sicherer gerechnet. Stark!")
                : faster ? tr("Mehr XP und dazu noch schneller gerechnet. Stark!")
                : tr("Du hast mehr XP gesammelt als in der Woche davor. Weiter so!"))
        }
        let less = 10 * now.xp <= 9 * before.xp
        if surer && faster {
            return (tr("Sicherer und schneller geworden!"), less
                ? tr("Etwas weniger gerechnet als in der Woche davor, dafür sicherer und schneller. Das zählt.")
                : tr("Du rechnest sicherer und schneller als in der Woche davor. Dein Üben zahlt sich aus."))
        }
        if surer {
            return (tr("Sicherer geworden!"), less
                ? tr("Etwas weniger gerechnet als in der Woche davor, dafür sicherer. Das zählt.")
                : tr("Du rechnest sicherer als in der Woche davor. Dein Üben zahlt sich aus."))
        }
        if faster {
            return (tr("Schneller geworden!"), less
                ? tr("Etwas weniger gerechnet als in der Woche davor, dafür schneller. Das zählt.")
                : tr("Du rechnest schneller als in der Woche davor. Dein Üben zahlt sich aus."))
        }
        if less {
            return (tr("Eine ruhigere Woche"),
                    tr("Es war weniger als in der Woche davor, und das ist in Ordnung. Schon eine kurze Lektion am Tag hält dich im Rhythmus."))
        }
        return (tr("Schön drangeblieben!"), tr("Etwa so viel wie in der Woche davor. Genau diese Regelmäßigkeit bringt dich voran."))
    }
}

extension AppState {
    /// Montag der letzten abgeschlossenen Woche, in der gelernt wurde (nil: es gibt noch keine)
    public func lastWeek(today: String = Day.str()) -> String? {
        let start = Day.monday(today)
        return days.filter { $0.key < start && DayStat.active($0.value) }.keys.max().map { Day.monday($0) }
    }

    /// Rückblick auf die Woche ab Montag `from`
    public func weekReview(_ from: String) -> WeekReview {
        let to = Day.add(from, 6)
        let now = period(from: from, to: to)
        let prev = period(from: Day.add(from, -7), to: Day.add(from, -1))
        let before = prev.activeDays > 0 ? prev : nil
        let started = days.contains { $0.key < from && DayStat.active($0.value) }
        let v = WeekReview.verdict(now, before, started: started)
        return WeekReview(from: from, to: to, now: now, before: before, topic: weekTopic(from), title: v.title, text: v.text)
    }

    /// Von den seither geübten Themen das mit der größten Verbesserung, sonst das stärkste (nil: noch zu wenig Aufgaben)
    private func weekTopic(_ from: String) -> WeekReview.Topic? {
        let recent = { (id: String) -> Bool in (skills[id]?.last ?? "") >= from }
        if let up = skillTrends.first(where: { $0.score > 2 && recent($0.id) }) { return .better(up) }
        return strengths(.max).first { recent($0.id) }.map { .strong($0) }
    }
}
