import KopfkapitalCore
import SwiftUI

// Vorführmodus für automatische Bildschirmfotos (Startargument „-kkDemo <Szene>“).
// Nutzt einen erfundenen Lernstand im Speicher und schreibt nichts auf das Gerät.

enum Demo {
    /// Gewählte Szene oder nil im normalen Betrieb
    static let scene: String? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-kkDemo"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }()

    /// Sprache im Vorführmodus („-kkLang en“), sonst Deutsch
    static let lang: Lang = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-kkLang"), i + 1 < a.count else { return .de }
        return Lang(rawValue: a[i + 1]) ?? .de
    }()

    /// Im Vorführmodus steht alles still, damit Bilder und Tests gleich bleiben. „-kkLively“ zeigt die Bewegung wie im Alltag.
    static let still = scene != nil && !ProcessInfo.processInfo.arguments.contains("-kkLively")
    /// Rechenzeit in Ruhe messen (siehe `DemoProbe`)
    static let probe = scene != nil && ProcessInfo.processInfo.arguments.contains("-kkProbe")

    /// Fehlende Übersetzungen für die Oberflächentests nennen (siehe `DemoGaps`)
    static let gaps = scene != nil && ProcessInfo.processInfo.arguments.contains("-kkGaps")

    /// So oft selbst die Sprache wechseln („-kkSwitch 30“, siehe `DemoSwitch`)
    static let switches: Int = {
        let a = ProcessInfo.processInfo.arguments
        guard scene != nil, let i = a.firstIndex(of: "-kkSwitch"), i + 1 < a.count else { return 0 }
        return Int(a[i + 1]) ?? 0
    }()

    /// Dauer der Blitzrunde – in den Oberflächentests über „-kkBlitz <Sekunden>“ wählbar (der Simulator tippt langsam)
    static let blitzSeconds: TimeInterval = {
        let a = ProcessInfo.processInfo.arguments
        guard scene != nil, let i = a.firstIndex(of: "-kkBlitz"), i + 1 < a.count, let s = TimeInterval(a[i + 1])
        else { return LessonSession.blitzSeconds }
        return s
    }()

    /// Abschnitt der Statistik, zu dem die Szene springt
    static var statsAnchor: String? {
        switch scene {
        case "stats-charts": return "charts"
        case "stats-progress": return "progress"
        case "stats-skills": return "skills"
        case "stats-more": return "calendar"
        case "stats-records": return "records"
        default: return nil
        }
    }

    /// Abschnitt des Profils, zu dem die Szene springt
    static var profileAnchor: String? {
        switch scene {
        case "expiry": return "installation"
        case "sync", "sync-setup", "sync-on": return "sync"
        default: return nil
        }
    }

    /// Lernstand: Einheit 1 fertig, Einheit 2 halb, eine Woche Lernserie, davor fünf Wochen mit Lücken
    /// (anfangs langsamer und unsicherer, zuletzt schneller und sicherer – für die Statistik)
    static func state() -> AppState {
        let today = Day.str()
        var s = AppState(today: Day.add(today, -40))
        s.onboarded = scene != "onboarding"
        guard s.onboarded else { return s }
        s.completeUnitsBefore(1, today: Day.add(today, -6))
        let u1 = Curriculum.units[1].skills.map(\.id)
        s.setSkillLevel(u1[0], 3)
        s.setSkillLevel(u1[1], 1)
        s.skills[u1[0]]?.seen = true
        s.skills[u1[1]]?.seen = true
        for (k, id) in s.startedSkills.enumerated() {
            s.skills[id]?.t = 12 + k
            s.skills[id]?.c = k % 4 == 1 ? 7 : 11 + k
            s.skills[id]?.last = Day.add(today, -(k % 5))
            // Verlauf: die ersten Antworten langsamer und unsicherer als die letzten
            for i in 0 ..< 24 {
                let ok = i < 12 ? (i + k) % 3 != 0 : (i + k) % 8 != 0
                s.skills[id]?.addTimed(ok: ok, ms: (i < 12 ? 9200 : 5600) + 170 * ((i * 7 + k) % 11))
            }
        }
        for back in stride(from: 36, through: 8, by: -1) where back % 3 != 0 || back % 7 == 1 {
            let xp = [20, 15, 25, 30, 20][back % 5]
            let t = xp / 2 + 4
            let c = Int(Double(t) * (0.7 + 0.006 * Double(36 - back)))
            let avg = 9800 - 105 * (36 - back)
            s.addDay(xp: xp, n: xp / 10, c: c, t: t, ms: t * (avg + 2600), rt: t * avg, rn: t, p: max(1, xp / 10 - 1),
                     today: Day.add(today, -back))
        }
        for (k, xp) in [0, 25, 30, 15, 40, 20, 35, 10].enumerated() where xp > 0 {
            let t = xp / 2 + 2
            let avg = 6900 - 70 * k
            s.addDay(xp: xp, n: xp / 10, c: xp / 2, t: t, ms: t * (avg + 2600), rt: t * avg, rn: t, p: max(1, xp / 10 - 1),
                     today: Day.add(today, k - 7))
        }
        for (h, n) in [(7, 5), (8, 3), (12, 4), (18, 6), (19, 11), (20, 8), (21, 4), (23, 1)] { s.hours[h] = n }
        s.comboBest = 18
        s.perfect = 6
        s.blitzBest = 14
        s.mistakes = ["add:1": 2, "div:1": 2]
        _ = s.newAchievements(today: today)
        s.settings.goal = 20
        return s
    }

    /// Szene aufbauen, nachdem der Store bereit ist
    static func apply(_ store: Store) {
        guard let scene else { return }
        let u1 = Curriculum.units[1].skills.map(\.id)
        switch scene {
        case "train", "custom": store.tab = .train
        case "know":
            store.tab = .know
            store.knowOpen = 6
        case "search", "formulas": store.tab = .know
        case "profile", "expiry", "sync", "sync-setup", "sync-on": store.tab = .profile
        case "stats", "stats-charts", "stats-progress", "stats-skills", "stats-more", "stats-records": store.tab = .stats
        case "card": store.showCard("zj")
        case "intro": store.startSkill(u1[2])
        case "sheet": store.demoSheet = store.state.currentNode
        case "lesson", "feedback", "feedback-long", "choice", "result", "streak", "goal", "ach":
            var qs: [Question] = []
            if scene == "choice" {
                for _ in 0 ..< 300 {
                    let q = Engine.makeQuestion("ps", 2)
                    if q.type == .choice { qs = [q]; break }
                }
            }
            if scene == "feedback-long" {
                // Längster Lösungsweg der App: Kapital berechnen, 6 Schritte
                for _ in 0 ..< 300 {
                    let q = Engine.makeQuestion("zk", 2, forceInput: true)
                    if q.steps.count >= 6 { qs = [q]; break }
                }
            }
            if qs.isEmpty { qs = (0 ..< 8).map { _ in Engine.makeQuestion(u1[1], 2, forceInput: true) } }
            var l = LessonSession(kind: .skill, questions: qs, skill: u1[1], lv: 2, unit: 1)
            switch scene {
            case "lesson":
                answer(&l, right: true, submit: false)
            case "feedback", "feedback-long":
                answer(&l, right: false, submit: true)
            case "result", "streak", "goal", "ach":
                if scene == "streak" { store.state.days[Day.str()] = nil }
                if scene == "ach" { store.state.perfect = 9 }
                while true {
                    answer(&l, right: true, submit: true)
                    if l.next() { break }
                }
            default: break
            }
            store.lesson = l
            store.screen = .lesson
            if ["result", "streak", "goal", "ach"].contains(scene) {
                store.finishLesson()
                if scene == "streak" || scene == "goal" { store.nextFlow() }
                if scene == "ach" {
                    store.nextFlow()
                    store.nextFlow()
                }
            }
        case "news": store.screen = .news(News.since(nil))
        case "quests":
            store.state.addDay(xp: 60, n: 8, c: 60, t: 64, ms: 900_000, rt: 500_000, rn: 64, p: 4)
            store.commit()
            store.flow = [.quests]
            store.screen = .results
        case "exam", "grade", "missed":
            // Probeprüfung: mittendrin (noch zwei Aufgaben) oder fertig mit drei Fehlern
            if var l = LessonSession.exam(state: store.state) {
                for k in 0 ..< (scene == "exam" ? 18 : 20) { answer(&l, right: k % 7 != 3, submit: true) }
                store.lesson = l
                store.screen = .lesson
                if scene != "exam" { store.finishLesson() }
            }
        case "resume":
            // Unterbrochene Lektion, wie vom Gerät gelesen: drei Aufgaben beantwortet, eine davon falsch
            var l = LessonSession.practice(u1[0], state: store.state)
            for k in 0 ..< 3 {
                answer(&l, right: k != 1, submit: true)
                _ = l.next()
            }
            store.interrupted = SavedLesson(l, state: store.state)?.data().flatMap { SavedLesson(data: $0) }
        case "blitz":
            if var l = LessonSession.blitz(state: store.state) {
                for _ in 0 ..< 5 { answer(&l, right: true, submit: true) }
                answer(&l, right: true, submit: false)
                store.lesson = l
                store.screen = .lesson
            }
        default: break
        }
    }

    /// Lösung als Text für die Oberflächentests: „input:2,5“, „choice:<Text>“ oder „tf:1“
    /// Antworten zur Auswahl so, wie sie auf dem Knopf stehen; Zahlen in deutscher Schreibweise
    static func solution(_ q: Question) -> String {
        switch q.type {
        case .input: return "input:" + js(q.answer ?? 0).replacingOccurrences(of: ".", with: ",")
        case .choice: return "choice:" + tr(q.options?[q.correctIndex ?? 0] ?? "")
        case .tf: return "tf:" + ((q.correctBool ?? true) ? "1" : "0")
        }
    }

    /// Antwort eintippen (richtig oder falsch) und optional prüfen
    private static func answer(_ l: inout LessonSession, right: Bool, submit: Bool) {
        let q = l.question
        switch q.type {
        case .input:
            let a = q.answer ?? 0
            l.input = js(right ? a : a + 1).replacingOccurrences(of: ".", with: ",")
        case .choice:
            let c = q.correctIndex ?? 0
            l.choose(.index(right ? c : (c + 1) % max(1, q.options?.count ?? 1)))
        case .tf:
            let c = q.correctBool ?? true
            l.choose(.bool(right ? c : !c))
        }
        if submit { _ = l.submit() }
    }
}

/// Messhilfe für den Test „In Ruhe steht das Bild still“ (Startargument „-kkProbe“): misst ab 15 Sekunden nach dem Erscheinen
/// höchstens sechsmal fünf Sekunden lang die Rechenzeit der App und nennt die kleinste als unsichtbare Beschriftung „kk.probe“ (Millisekunden).
struct DemoProbe: View {
    @State private var text = "…"

    var body: some View {
        if Demo.probe {
            Text(text)
                .font(.system(size: 2))
                .opacity(0.02)
                .accessibilityIdentifier("kk.probe")
                .allowsHitTesting(false)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 15) { measure(6, .max) }
                }
        }
    }

    /// Mehrmals 5 Sekunden, es zählt die ruhigste Messung: Was dauernd läuft, steckt in jeder. Ein langsamer Mac baut
    /// dagegen bis zu 30 Sekunden nach dem Start noch auf und kommt erst danach zur Ruhe
    private func measure(_ left: Int, _ best: Int) {
        guard left > 0, best > 250 else {
            text = String(best)
            return
        }
        let before = clock()
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            measure(left - 1, min(best, Int(Double(clock() - before) / Double(CLOCKS_PER_SEC) * 1000)))
        }
    }
}

/// Prüfhilfe für die Sprachen (Startargument „-kkGaps“): nennt als unsichtbare Beschriftung „kk.gaps“ jeden deutschen Text,
/// der seit dem Sprachwechsel gezeigt wurde und keine Übersetzung hat („–“: keiner).
struct DemoGaps: View {
    @State private var text = "…"
    private let tick = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        if Demo.gaps {
            Text(text)
                .font(.system(size: 2))
                .opacity(0.02)
                .accessibilityIdentifier("kk.gaps")
                .allowsHitTesting(false)
                .onReceive(tick) { _ in text = I18n.missing.isEmpty ? "–" : I18n.missing.sorted().joined(separator: " | ") }
        }
    }
}

/// Messhilfe für den Test „Sprache wechseln, so oft man will“ (Startargument „-kkSwitch 30“): schaltet im Profil reihum um wie
/// ein Tipp auf die Auswahl und nennt am Ende als unsichtbare Beschriftung „kk.switch“ die längste Zeit, in der die App
/// dabei nicht reagiert hat (Millisekunden).
struct DemoSwitch: View {
    @EnvironmentObject var store: Store
    @State private var text = "…"

    var body: some View {
        if Demo.switches > 0 {
            Text(text)
                .font(.system(size: 2))
                .opacity(0.02)
                .accessibilityIdentifier("kk.switch")
                .allowsHitTesting(false)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) { step(Demo.switches, 0) }
                }
        }
    }

    private func step(_ left: Int, _ longest: Int) {
        guard left > 0 else {
            text = String(longest)
            return
        }
        let all = Lang.allCases
        let next = all[((all.firstIndex(of: store.lang) ?? 0) + 1) % all.count]
        let start = ProcessInfo.processInfo.systemUptime
        LangPicker.choose(next, store, inProfile: true)
        // Zehn Pulse im Abstand von 60 ms: Kommt einer zu spät, war die App so lange beschäftigt
        pulse(10, start, 0) { late in step(left - 1, max(longest, late)) }
    }

    private func pulse(_ left: Int, _ last: TimeInterval, _ late: Int, _ done: @escaping (Int) -> Void) {
        guard left > 0 else { return done(late) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            let now = ProcessInfo.processInfo.systemUptime
            pulse(left - 1, now, max(late, Int((now - last) * 1000) - 60), done)
        }
    }
}
