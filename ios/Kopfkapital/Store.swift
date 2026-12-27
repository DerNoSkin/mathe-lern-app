import KopfkapitalCore
import SwiftUI

/// Was gerade im Vollbild läuft (Lernkarte, Lektion, Ergebnis, Einstieg, Neuerungen).
enum Screen: Equatable {
    case card(String, intro: Bool)
    case lesson
    case results
    case onboarding
    case news([News.Release])
}

enum Tab: Hashable { case learn, train, know, stats, profile }

/// Kurzer Hinweis am unteren Rand
struct Toast: Equatable {
    let text: String
    /// Warnung statt Bestätigung (anderes Symbol)
    var warning = false
}

/// Bildschirme nach einer Lektion
enum FlowItem {
    case result(LessonSession.Result)
    case streak
    case goal
    case quests
    case achievement(Achievement)
}

/// Zustand der laufenden Lektion. Ein eigenes Objekt, damit ein Tastendruck nur die Lektion neu zeichnet –
/// und nicht alles, was den Store beobachtet (Lernpfad, Profil, Kopfzeile unter dem Vollbild).
final class LessonModel: ObservableObject {
    @Published var session: LessonSession?
}

/// Zentrale Daten der App: Fortschritt laden und speichern, Lektionen starten und abschließen.
/// Wird nur vom Hauptthread aus benutzt (alle Aufrufe kommen aus der Oberfläche).
final class Store: ObservableObject {
    @Published var state: AppState
    /// Sprache der App (siehe Language.swift)
    @Published private(set) var lang = Lang.de
    @Published var tab: Tab = .learn
    @Published var screen: Screen?
    /// Laufende Lektion; die Lektionsansicht beobachtet `lessonModel` direkt.
    let lessonModel = LessonModel()
    var lesson: LessonSession? {
        get { lessonModel.session }
        set { lessonModel.session = newValue }
    }
    /// Unterbrochene Lektion vom Gerät, die sich fortsetzen lässt (siehe Resume.swift)
    @Published var interrupted: SavedLesson?
    let lessonFile: LessonFile
    @Published var flow: [FlowItem] = []
    /// Zählt die Bildschirme nach einer Lektion (jeder bekommt so frische Animationen und Töne)
    @Published var flowStep = 0
    /// Lernpfad soll zur aktuellen Lektion scrollen
    @Published var scrollToCurrent = UUID()
    /// Im Wissen-Tab aufzuklappende Einheit
    @Published var knowOpen: Int?
    /// Vorführmodus: Blatt eines Knotens im Lernpfad öffnen
    @Published var demoSheet: Int?
    /// Wochenrückblick, der schon geöffnet oder weggetippt wurde (sein Montag) – nur auf diesem iPhone gemerkt
    @Published var seenWeek: String? = Demo.scene == nil ? UserDefaults.standard.string(forKey: "kopfkapital.woche") : nil {
        didSet { if persist { UserDefaults.standard.set(seenWeek, forKey: "kopfkapital.woche") } }
    }
    /// Kurzer Hinweis unten (z. B. „Sicherungscode kopiert“)
    @Published var toast: Toast?
    private var toastTask: DispatchWorkItem?
    /// Zuletzt gestartetes eigenes Training (vor dem Benutzen mit `checked` prüfen). Bleibt auf diesem iPhone:
    /// Der Lernstand soll davon nicht wachsen.
    @Published private(set) var customChoice: TrainingChoice?
    private var customURL: URL { url.deletingLastPathComponent().appendingPathComponent("kopfkapital-training.json") }
    /// Lernkarte: Was passiert nach „Los geht’s“
    private var afterCard: (() -> Void)?

    private let url: URL
    /// Im Vorführmodus (Bildschirmfotos) wird nichts gespeichert.
    private let persist: Bool
    /// So liegt der Stand in der Datei – geschrieben wird nur, was sich seitdem geändert hat
    private var saved: AppState?
    private let vault = Vault()
    /// Vor dem ersten Entsperren gestartet: Der Fortschritt ist noch nicht geladen, also auch nichts schreiben
    private var waiting = false
    /// Nach jedem Speichern eines geänderten Stands (hier hängt sich der Abgleich mit der Web-App ein)
    var onSave: (() -> Void)?
    /// Fortschritt ist geladen und wird gespeichert
    var loaded: Bool { persist && !waiting }

    init() {
        let dir = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        url = dir.appendingPathComponent("kopfkapital-progress.json")
        persist = Demo.scene == nil
        lessonFile = LessonFile(persist ? dir.appendingPathComponent("kopfkapital-lesson.json") : nil)
        state = persist ? AppState() : Demo.state()
        if !persist { speak(Demo.lang) }
        load(final: false)
        Demo.apply(self)
    }

    /// Stand laden. Ist noch alles gesperrt (siehe `VaultPlan.launch`), bleibt es unberührt, bis das iPhone entsperrt ist.
    private func load(final: Bool) {
        if persist {
            let start = VaultPlan.launch(file: Vault.readFile(url), copy: Vault.read, final: final)
            waiting = start.source == .waiting
            guard !waiting else {
                for n in [UIApplication.protectedDataDidBecomeAvailableNotification, UIApplication.didBecomeActiveNotification] {
                    _ = NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in
                        guard let self, self.waiting else { return }
                        self.load(final: true)
                        // Ein Schnellstart kam vielleicht schon vor dem Laden an und wartet noch
                        NotificationCenter.default.post(name: QuickStart.requested, object: nil)
                    }
                }
                return
            }
            state = start.state
            let copied = start.source == .copy
            // Fortschritt ohne vermerkte Sprache ist aus der Zeit vor 2.3, also deutsch
            speak(Language.start(kept: state.onboarded ? (copied ? Vault.lang() : nil) ?? .de : nil))
            customChoice = (try? Data(contentsOf: customURL)).flatMap { try? JSONDecoder().decode(TrainingChoice.self, from: $0) }
            interrupted = lessonFile.read()
            // Datei da, aber nicht zu gebrauchen (beschädigt, aus einer neueren Version oder leer neben einer guten Kopie):
            // nicht beim nächsten Speichern überschreiben, sondern unter neuem Namen beiseitelegen.
            if start.source != .file, (try? url.checkResourceIsReachable()) == true {
                let aside = url.deletingLastPathComponent()
                    .appendingPathComponent("kopfkapital-progress-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.moveItem(at: url, to: aside)
            }
            if copied { save() } else { saved = state }
            // Kurz warten, bis die App zu sehen ist
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.askForReminder(then: copied ? tr("Willkommen zurück – dein Fortschritt ist wieder da") : nil)
            }
        }
        applySettings()
        if !state.onboarded { screen = .onboarding }
        checkNews()
        onSave?()
    }

    // MARK: Speichern

    func commit() {
        state.updatedAt = Int(Date().timeIntervalSince1970 * 1000)
        save()
    }

    func save() {
        guard persist, !waiting else { return }
        if state != saved {
            if write() { saved = state }
            applySettings()
            onSave?()
        }
        vault.keep(state, lang)
    }

    /// Stand vom Abgleich mit der Web-App übernehmen (schon zusammengeführt)
    func absorb(_ s: AppState) {
        guard loaded else { return }
        // Nicht gleich den nächsten Abgleich auslösen
        let hook = onSave
        onSave = nil
        defer { onSave = hook }
        let moved = s.currentNode != state.currentNode
        state = s
        save()
        if s.onboarded, screen == .onboarding { screen = nil }
        if !s.onboarded { startOver() }
        if moved { scrollToCurrent = UUID() }
    }

    /// Auf dem anderen Gerät zurückgesetzt: Der Einstieg beginnt neu – sobald weder eine Lektion läuft noch ein Blatt offen
    /// ist, denn darüber könnte iOS das Vollbild nicht zeigen.
    private func startOver() {
        Task { @MainActor [weak self] in
            while let self, !self.state.onboarded, self.screen != .onboarding {
                if self.screen == nil, !QuickStart.sheetOpen {
                    self.screen = .onboarding
                    return
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    /// false: nicht gelungen – dann versucht es das nächste Speichern noch einmal
    private func write() -> Bool {
        let data = state.json()
        if (try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil { return true }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    /// Die App geht in den Hintergrund. Danach hält iOS sie an, deshalb hier auf die Sicherheitskopie warten.
    func saveForBackground() {
        save()
        keepLesson()
        vault.finish()
        lessonFile.finish()
    }

    /// Nach dem Neuaufspielen oder mit einem Sicherungscode ist die Erinnerung eingeschaltet, iOS hat hier aber noch nie nach
    /// der Erlaubnis gefragt – ohne Nachfrage käme sie nie. Der Hinweis folgt danach, sonst läge er hinter der Frage.
    private func askForReminder(then hint: String? = nil) {
        guard state.settings.reminder else {
            if let hint { showToast(hint) }
            return
        }
        Reminder.askIfNeverAsked { ok in
            if !ok {
                self.state.settings.reminder = false
                self.commit()
            }
            if let hint { self.showToast(hint) }
        }
    }

    func applySettings() {
        SoundPlayer.shared.enabled = state.settings.sound
        Haptics.enabled = state.settings.haptics
        if persist, !waiting { Reminder.reschedule(state) }
    }

    // MARK: Lektionen starten

    func open(_ s: LessonSession) {
        // Doppeltipp: eine laufende Lektion nicht durch eine neue ersetzen
        guard !s.items.isEmpty, screen != .lesson else { return }
        lesson = s
        withAnimation(Motion.fade) { screen = .lesson }
    }

    /// Knoten im Lernpfad starten (aktuelle Lektion oder Tresor)
    func startNode(_ k: Int) {
        guard Curriculum.nodes.indices.contains(k) else { return }
        switch Curriculum.nodes[k] {
        case let .review(u, _): startReview(u)
        case let .skill(_, id): startSkill(id)
        }
    }

    func startSkill(_ id: String) {
        let go = { [weak self] in
            guard let self else { return }
            self.open(LessonSession.skillLesson(id, state: self.state))
        }
        if state.skills[id]?.seen == true { go() } else { showCard(id, intro: true, then: go) }
    }

    func startReview(_ u: Int) { open(LessonSession.review(u)) }

    func practice(_ id: String) { open(LessonSession.practice(id, state: state)) }

    func startJump(_ target: Int, from: Int? = nil) { open(LessonSession.jump(to: target, from: from ?? state.currentUnit)) }

    func startDaily() {
        if let s = LessonSession.daily(state: state) { open(s) }
    }

    func startBlitz() {
        if let s = LessonSession.blitz(state: state, seconds: Demo.blitzSeconds) { open(s) }
    }

    func startExam() {
        if let s = LessonSession.exam(state: state) { open(s) }
    }

    func startMistakes() {
        if let s = LessonSession.mistakes(state: state) { open(s) }
    }

    /// Eigenes Training starten und die Auswahl für „Nochmal starten“ merken
    func startCustom(_ c: TrainingChoice) {
        guard screen == nil, let s = LessonSession.custom(c, state: state) else { return }
        customChoice = c
        if persist { try? JSONEncoder().encode(c).write(to: customURL, options: .atomic) }
        open(s)
    }

    /// Schnellstart (App-Symbol, Siri)
    func start(_ a: QuickAction) {
        if a == .next, unfinished != nil { return resumeLesson() }
        guard QuickAction.available(state).contains(a) else { return showToast(a.unavailable) }
        switch a {
        case .next: startNode(state.currentNode)
        case .daily: startDaily()
        case .blitz: startBlitz()
        case .mistakes: startMistakes()
        }
    }

    // MARK: Lernkarte

    func showCard(_ id: String, intro: Bool = false, then: (() -> Void)? = nil) {
        afterCard = then
        withAnimation(Motion.fade) { screen = .card(id, intro: intro) }
    }

    /// „Los geht’s“ auf der Lernkarte: Karte gilt als gelesen, dann geht es weiter (meist in die Lektion).
    func cardGo() {
        // Nur solange die Karte offen ist – ein zweiter Tipp darf die gerade gestartete Lektion nicht schließen.
        guard case let .card(id, _) = screen else { return }
        let f = afterCard
        afterCard = nil
        var k = state.skills[id] ?? SkillProgress()
        if !k.seen {
            k.seen = true
            state.skills[id] = k
            commit()
        }
        if let f { f() } else { screen = nil }
    }

    func closeCard() {
        // Zu spät getippt: Die Lektion läuft schon
        guard case .card = screen else { return }
        afterCard = nil
        screen = nil
    }

    // MARK: Lektion beenden

    /// Lektion abbrechen. Die Lektion bleibt im Speicher, damit das Vollbild sauber ausblendet.
    func quitLesson() {
        // Läuft die Blitzrunde ab, während noch gefragt wird, bleibt das Ergebnis stehen
        guard screen == .lesson else { return }
        releaseLesson()
        screen = nil
    }

    func finishLesson() {
        guard screen == .lesson, let l = lesson else { return }
        let now = Date()
        let r = l.finish(into: &state, now: now, today: Day.str(now))
        releaseLesson()
        save()
        var f: [FlowItem] = [.result(r)]
        if r.streakStarted { f.append(.streak) }
        if r.goalReached { f.append(.goal) }
        if r.questsDone { f.append(.quests) }
        f += r.achievements.map { .achievement($0) }
        flow = f
        flowStep += 1
        screen = .results
        scrollToCurrent = UUID()
    }

    /// Nächster Bildschirm nach der Lektion. Der letzte bleibt stehen, bis das Vollbild ausgeblendet ist.
    func nextFlow() {
        // Doppeltipp auf den letzten Knopf: Das Vollbild schließt schon, nichts mehr tun
        guard screen == .results else { return }
        if flow.count > 1 {
            flow.removeFirst()
            flowStep += 1
        } else {
            screen = nil
            scrollToCurrent = UUID()
        }
    }

    func showToast(_ text: String, warning: Bool = false) {
        toastTask?.cancel()
        withAnimation(Motion.snappy) { toast = Toast(text: text, warning: warning) }
        let t = DispatchWorkItem { [weak self] in
            withAnimation(Motion.smooth) { self?.toast = nil }
        }
        toastTask = t
        // Eine Warnung oder ein ganzer Satz bleibt etwas länger stehen
        DispatchQueue.main.asyncAfter(deadline: .now() + (warning || text.count > 40 ? 4 : 2.4), execute: t)
    }

    // MARK: Was ist neu?

    /// Zuletzt gesehene Version, nur auf diesem Gerät: Jedes bekommt sein Update selbst
    private static let newsKey = "kk.news"

    /// Beim Start: Nach einem Update einmal zeigen, was neu ist. Wer gerade erst anfängt, braucht das nicht.
    private func checkNews() {
        guard persist else { return }
        guard state.onboarded else { return newsSeen() }
        let list = News.since(UserDefaults.standard.string(forKey: Store.newsKey))
        if !list.isEmpty, screen == nil { screen = .news(list) }
    }

    private func newsSeen() {
        if persist { UserDefaults.standard.set(News.version, forKey: Store.newsKey) }
    }

    /// Aus dem Profil: alle Versionen
    func showNews() { screen = .news(News.releases) }

    func closeNews() {
        guard case .news = screen else { return }
        newsSeen()
        screen = nil
    }

    // MARK: Einstellungen & Sicherung

    /// Andere Sprache: Die Oberfläche wird neu aufgebaut (siehe RootView), Erinnerungen werden neu geplant.
    func setLang(_ l: Lang) {
        guard l != lang else { return }
        speak(l)
        if persist { Language.keep(l) }
        applySettings()
        save()
    }

    private func speak(_ l: Lang) {
        I18n.use(l)
        lang = I18n.lang
    }

    func setGoal(_ g: Int) {
        guard g != state.settings.goal else { return }
        state.settings.goal = g
        commit()
    }

    /// Einstieg abschließen und direkt mit der ersten Lektion (oder dem Einstufungstest) loslegen.
    func finishOnboarding(goal: Int, jumpTo target: Int?) {
        guard screen == .onboarding else { return }
        state.settings.goal = goal
        state.onboarded = true
        commit()
        tab = .learn
        scrollToCurrent = UUID()
        if let target { startJump(target, from: 0) } else { startNode(state.currentNode) }
        if screen == .onboarding { screen = nil }
    }

    /// Sicherungscode einspielen (wird mit dem aktuellen Stand zusammengeführt).
    func restore(_ code: String) throws {
        var imp = try AppState.importCode(code)
        imp.resetAt = 0
        imp.updatedAt = max(imp.updatedAt, state.resetAt + 1)
        state = AppState.merge(state, imp)
        state.onboarded = true
        dropLesson()
        commit()
        askForReminder()
        if screen == .onboarding { screen = nil }
        scrollToCurrent = UUID()
    }

    func resetAll() {
        var s = AppState()
        s.resetAt = Int(Date().timeIntervalSince1970 * 1000)
        s.settings = state.settings
        s.settings.goal = 20
        state = s
        dropLesson()
        commit()
        tab = .learn
        screen = .onboarding
    }
}
