import KopfkapitalCore
import SwiftUI
import UIKit

// Eine Lektion: Aufgabe, Ziffernblock oder Antwortknöpfe, Rückmeldung mit Lösungsweg. Auch Blitzrunde, Einstufungstest und
// Probeprüfung.
// Leistung: Der Lektionszustand liegt in `store.lessonModel`; nur die Lektion beobachtet ihn. Ein Tastendruck zeichnet
// also nicht Lernpfad, Profil & Co. unter dem Vollbild neu. Die Restzeit der Blitzrunde tickt nur im Zeitbalken.

struct LessonView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        // Gleitet die Lektion hinaus (Ergebnis kommt, Vollbild schließt), ist sie sofort nicht mehr antippbar und für VoiceOver
        // (und Tests) weg. Sonst gäbe es kurz zwei Knöpfe „Weiter“, und das X fragte über dem Ergebnis „Lektion beenden?“.
        let here = store.screen == .lesson
        LessonStage(model: store.lessonModel)
            .allowsHitTesting(here)
            .accessibilityHidden(!here)
    }
}

/// Die eigentliche Lektion. Beobachtet das Lektionsmodell; der Store dient für Abschluss und Abbruch.
private struct LessonStage: View {
    @EnvironmentObject var store: Store
    @ObservedObject var model: LessonModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showQuit = false
    @State private var flash: Flash?
    /// Einmaliger Zeitgeber für das Ende der Blitzrunde (statt eines Dauer-Takts für die ganze Lektion)
    @State private var clock = LessonClock()
    /// Der Ziffernblock blendet nach der Rückmeldung gerade wieder ein (siehe `settle`)
    @State private var settling = false
    /// Der nächste Tipp erst nach kurzer Pause: Ein Doppeltipp deckt nicht gleich zwei Schritte auf
    @State private var hintFrom: TimeInterval = 0
    /// Seit wann die App im Hintergrund ist
    @State private var left: Date?
    /// VoiceOver: Aufgabe, zu der der Fokus nach dem Fragewechsel springt
    @AccessibilityFocusState private var spoken: UUID?

    struct Flash: Equatable {
        let id = UUID()
        let text: String
        let good: Bool
    }

    var body: some View {
        if let l = model.session {
            content(l)
        } else {
            K.bg
        }
    }

    @ViewBuilder
    private func content(_ l: LessonSession) -> some View {
        let q = l.question
        let fb = l.phase == .feedback
        VStack(spacing: 0) {
            header(l)
            // ZStack: Beim Fragewechsel liegen alte und neue Aufgabe übereinander statt untereinander
            ZStack(alignment: .top) {
                QuestionPage(l: l, focus: $spoken, onChoose: { choose($0) })
                    .id(l.current.id)
                    .transition(questionTransition)
            }
            // Ziffernblock und Knopf bleiben im Layout (nur ausgeblendet), damit beim Wechsel nichts springt;
            // die Rückmeldung schiebt sich darüber.
            ZStack(alignment: .bottom) {
                controls(l, silent: fb || settling)
                    .opacity(fb ? 0 : 1)
                    .allowsHitTesting(!fb)
                if fb {
                    FeedbackPanel(l: l, onNext: { next() })
                        .id(l.current.id)
                        .transition(panelTransition)
                        .zIndex(1)
                }
            }
        }
        .background(K.bg.ignoresSafeArea())
        .overlay(alignment: .bottomLeading) { solutionHint(q) }
        .overlay(alignment: .top) { flashView }
        .alert(l.kind == .exam ? tr("Probeprüfung abbrechen?") : tr("Lektion beenden?"), isPresented: $showQuit) {
            Button(l.kind == .exam ? tr("Abbrechen") : tr("Beenden"), role: .destructive) { store.quitLesson() }
            Button(l.kind == .exam ? tr("Weiterrechnen") : tr("Weiterlernen"), role: .cancel) {}
        } message: {
            Text(l.kind == .exam ? tr("Wenn du jetzt aufhörst, wird sie nicht gewertet.")
                : tr("Wenn du jetzt aufhörst, geht der Fortschritt dieser Lektion verloren."))
        }
        .onAppear {
            armClock(l)
            Haptics.prepare()
            StayAwake.poke()
        }
        .onChange(of: l.current.id) { _ in StayAwake.poke() }
        .onChange(of: l.start) { _ in armClock(model.session) }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in left = Date() }
        // Zurück aus dem Hintergrund: Die Zeit dort zählt nicht zur Antwort. Ist die Blitzrunde inzwischen abgelaufen, sofort
        // das Ergebnis zeigen.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            if let left { model.session?.skip(Date().timeIntervalSince(left)) }
            left = nil
            armClock(model.session)
        }
        .onDisappear {
            clock.stop()
            StayAwake.stop()
        }
    }

    // MARK: Kopfzeile

    private func header(_ l: LessonSession) -> some View {
        HStack(spacing: 14) {
            Button { showQuit = true } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(K.ink3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(tr("Lektion beenden"))
            if let end = l.blitzEnd {
                LessonTimeBar(start: l.start, end: end)
                BlitzScore(score: l.score)
            } else {
                Meter(value: l.progress, color: K.ok, height: 16, animation: Motion.grow)
                    .accessibilityElement()
                    .accessibilityLabel(tr("Fortschritt"))
                    .accessibilityValue(tr("\(Int((l.progress * 100).rounded())) Prozent"))
                if l.kind == .exam {
                    let n = min(l.done + 1, l.slots)
                    Text("\(n) / \(l.slots)")
                        .font(rounded(16).monospacedDigit())
                        .foregroundColor(K.ink2)
                        .fixedSize()
                        .accessibilityLabel(tr("Aufgabe \(n) von \(l.slots)"))
                } else if l.combo >= 3 {
                    ComboBadge(combo: l.combo)
                        .transition(comboTransition)
                }
                if l.hasHints { hintButton(l) }
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 4)
        .animation(comboAnimation(l.combo >= 3), value: l.combo >= 3)
    }

    /// Glühbirne ganz rechts, neben dem Fortschritt: immer da, aber nicht im Weg
    private func hintButton(_ l: LessonSession) -> some View {
        let ready = l.canHint
        return Button { hint() } label: {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(ready ? K.gold2 : K.ink3)
                .opacity(ready ? 1 : 0.45)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .disabled(!ready)
        .animation(Motion.fade, value: ready)
        .padding(.leading, -8)
        .padding(.trailing, -10)
        .accessibilityLabel(l.hints > 0 ? tr("Nächsten Schritt zeigen") : tr("Tipp zeigen"))
    }

    // MARK: Ziffernblock und Prüfen-Knopf

    /// `silent`: für VoiceOver ausgeblendet. Das steht an den einzelnen Teilen und nicht außen herum: Unter iOS 26 meldet
    /// „Prüfen“ sonst nach dem Einblenden die Fläche des ganzen Blocks, und VoiceOver tippt auf die „8“ statt auf den Knopf.
    @ViewBuilder
    private func controls(_ l: LessonSession, silent: Bool) -> some View {
        let blitz = l.kind == .blitz
        let input = l.question.type == .input
        let title: String = blitz ? "OK" : l.kind == .exam ? tr("Weiter") : tr("Prüfen")
        VStack(spacing: 8) {
            if input { Keypad(onKey: { key($0) }).equatable().accessibilityHidden(silent) }
            if input || !blitz {
                CheckButton(title: title, ready: l.canSubmit, onTap: { submit() }).equatable().accessibilityHidden(silent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    // MARK: Überlagerungen

    /// Nur im Vorführ-/Testmodus: Lösung für die automatischen Oberflächentests
    @ViewBuilder
    private func solutionHint(_ q: Question) -> some View {
        if Demo.scene != nil {
            Text(Demo.solution(q))
                .font(.system(size: 2))
                .opacity(0.02)
                .accessibilityIdentifier("kk.solution")
                .allowsHitTesting(false)
        }
    }

    /// Blitzrunde: kurzer Hinweis „+1“ bzw. die richtige Lösung
    @ViewBuilder
    private var flashView: some View {
        if let f = flash {
            Text(f.text)
                .font(rounded(26, .heavy))
                .foregroundColor(f.good ? K.okInk : K.badInk)
                // Zahlen bleiben auf einer Zeile, der Satz bei „Stimmt nicht“ darf auf zwei
                .lineLimit(f.text.hasPrefix("= ") ? 1 : 2)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(Capsule().fill(f.good ? K.okSoft : K.badSoft))
                .padding(.top, 64)
                .id(f.id)
                .transition(flashTransition(good: f.good))
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }

    // MARK: Animationen

    /// Fragewechsel: alte Aufgabe gleitet nach links hinaus, neue von rechts herein (ohne Nachschwingen)
    private var stepAnimation: Animation { Motion.pick(Motion.smooth, reduceMotion) }

    /// Nach dem Prüfen: Rückmeldung gleitet von unten herein (ohne Federn, sonst blitzt unter ihr der Hintergrund durch)
    private var checkAnimation: Animation { Motion.pick(Motion.smooth, reduceMotion) }

    /// Combo-Anzeige: kommt als kleine Belohnung leicht federnd, geht ruhig
    private func comboAnimation(_ on: Bool) -> Animation {
        Motion.pick(on ? Motion.bouncy : Motion.smooth, reduceMotion)
    }

    private var comboTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let pop = AnyTransition.scale(scale: 0.6).combined(with: .opacity)
        return .asymmetric(insertion: pop, removal: .opacity)
    }

    private var questionTransition: AnyTransition {
        if reduceMotion {
            return .asymmetric(insertion: .opacity, removal: AnyTransition.opacity.combined(with: .lessonLeaving))
        }
        let insertion = AnyTransition.move(edge: .trailing).combined(with: .opacity)
        let removal = AnyTransition.move(edge: .leading).combined(with: .opacity).combined(with: .lessonLeaving)
        return .asymmetric(insertion: insertion, removal: removal)
    }

    private var panelTransition: AnyTransition {
        let base: AnyTransition = reduceMotion ? .opacity : .move(edge: .bottom)
        return .asymmetric(insertion: base, removal: base.combined(with: .lessonLeaving))
    }

    private func flashTransition(good: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        let pop = AnyTransition.scale(scale: 0.8).combined(with: .opacity)
        return .asymmetric(insertion: good ? pop : pop.combined(with: .lessonShakeIn), removal: .opacity)
    }

    // MARK: Aktionen

    private func timeIsUp(_ l: LessonSession) -> Bool {
        l.kind == .blitz && l.timeLeft() <= 0
    }

    private func key(_ k: String) {
        guard let l = model.session, l.phase == .ask, l.question.type == .input, !timeIsUp(l) else { return }
        Haptics.tap()
        model.session?.key(k)
        if model.session?.canSubmit == true { Haptics.expectResult() }
        StayAwake.poke()
    }

    private func choose(_ p: LessonSession.Pick) {
        guard let l = model.session, l.phase == .ask, !timeIsUp(l) else { return }
        let anim: Animation? = reduceMotion ? nil : Motion.snappy
        withAnimation(anim) { _ = model.session?.choose(p) }
        if l.kind == .blitz {
            submit()
        } else {
            SoundPlayer.shared.play(.tap)
            Haptics.tap()
            Haptics.expectResult()
        }
    }

    /// Nächster Schritt des Lösungswegs
    private func hint() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now >= hintFrom, model.session?.canHint == true else { return }
        hintFrom = now + 0.4
        var text: String?
        withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { text = model.session?.hint() }
        guard let text else { return }
        SoundPlayer.shared.play(.tap)
        Haptics.tap()
        StayAwake.poke()
        UIAccessibility.post(notification: .announcement, argument: tr("Tipp: %a", tr(text)))
        store.keepLesson()
    }

    private func submit() {
        // Doppeltipp: Die zweite Prüfung findet keine offene Antwort mehr (canSubmit ist dann falsch).
        guard let l = model.session, l.canSubmit, !timeIsUp(l) else { return }
        let anim: Animation = l.kind == .blitz ? stepAnimation : checkAnimation
        var out: LessonSession.SubmitOutcome?
        withAnimation(anim) { out = model.session?.submit() }
        guard let out else { return }
        switch out {
        case let .feedback(ok):
            if ok {
                // Mit Tipp zählt die Aufgabe nicht in Folge, also auch kein Combo-Ton
                let c = model.session?.hints == 0 ? model.session?.combo ?? 0 : 0
                SoundPlayer.shared.play(c >= 3 && c % 3 == 0 ? .combo : .ok)
                Haptics.success()
            } else {
                SoundPlayer.shared.play(.bad)
                Haptics.error()
            }
            store.keepLesson()
        case let .blitz(ok, text):
            SoundPlayer.shared.play(ok ? .ok : .bad)
            if ok { Haptics.tap() } else { Haptics.error() }
            showFlash(text, good: ok)
        case let .exam(_, end):
            // Klingt und fühlt sich bei jeder Antwort gleich an: Ob es richtig war, sagt erst die Note
            SoundPlayer.shared.play(.tap)
            Haptics.tap()
            if end { return store.finishLesson() }
            store.keepLesson()
            focusQuestion()
        }
    }

    /// `text`: „+1“ oder die Lösung, auf Deutsch
    private func showFlash(_ text: String, good: Bool) {
        // Das „= “ davor kennt das Wörterbuch nicht: Übersetzt wird nur die Lösung („= 3 Monate“)
        let answer: String? = text.hasPrefix("= ") ? tr(String(text.dropFirst(2))) : nil
        let f = Flash(text: answer.map { "= " + $0 } ?? tr(text), good: good)
        withAnimation(Motion.pick(Motion.snappy, reduceMotion)) { flash = f }
        let wrong: String = answer.map { tr("Falsch. Richtig ist %a", $0) } ?? tr("Falsch, %a", tr(text))
        UIAccessibility.post(notification: .announcement, argument: good ? tr("Richtig") : wrong)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            if flash == f {
                withAnimation(Motion.fade) { flash = nil }
            }
        }
    }

    private func next() {
        // Doppeltipp auf „Weiter“ mitten in der Lektion: Die nächste Aufgabe ist schon da (Phase .ask).
        guard model.session?.phase == .feedback else { return }
        // Ob die Lektion zu Ende ist, entscheidet der Kern. Am Ende bleibt die Rückmeldung stehen und
        // jeder weitere Tipp meldet wieder „fertig“; finishLesson() wirkt nur, solange die Lektion angezeigt wird.
        var finished = false
        withAnimation(stepAnimation) { finished = model.session?.next() ?? true }
        if finished { store.finishLesson() } else { settle() }
    }

    /// Für VoiceOver gälte sonst der Stand vom Beginn der Überblendung weiter („unsichtbar“), bis die erste Taste gedrückt
    /// ist. Deshalb wird der Ziffernblock erst danach freigegeben; der Fokus springt zur neuen Aufgabe. Tippen geht sofort.
    private func settle() {
        settling = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            settling = false
        }
        focusQuestion()
    }

    /// VoiceOver springt nach dem Fragewechsel zur neuen Aufgabe
    private func focusQuestion() {
        guard UIAccessibility.isVoiceOverRunning else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { spoken = model.session?.current.id }
    }

    // MARK: Ende der Blitzrunde

    private func armClock(_ l: LessonSession?) {
        guard let end = l?.blitzEnd else {
            clock.stop()
            return
        }
        clock.arm(at: end) { timeUp(end) }
    }

    /// Zeit abgelaufen: Ergebnis zeigen – genau einmal und nur für diese Runde. Ist gerade der Abbrechen-Dialog offen,
    /// wird er geschlossen (die Runde ist ohnehin vorbei, die Punkte sollen nicht verloren gehen).
    private func timeUp(_ end: Date) {
        guard store.screen == .lesson, model.session?.blitzEnd == end else { return }
        if showQuit {
            showQuit = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { finishBlitz(end) }
        } else {
            finishBlitz(end)
        }
    }

    private func finishBlitz(_ end: Date) {
        guard store.screen == .lesson, model.session?.blitzEnd == end else { return }
        store.finishLesson()
    }
}

/// Einmaliger Zeitgeber für das Ende der Blitzrunde. Eigener Zeitgeber statt `asyncAfter`: Das darf das System um ein
/// Zehntel der Wartezeit verschieben – bei 60 Sekunden stünde der leere Balken bis zu 6 Sekunden lang da.
private final class LessonClock {
    private var timer: DispatchSourceTimer?

    func arm(at end: Date, _ fire: @escaping () -> Void) {
        stop()
        let delay: TimeInterval = max(0, end.timeIntervalSinceNow)
        let t = DispatchSource.makeTimerSource(queue: .main)
        // Uhrzeit statt Laufzeit: Die Runde läuft weiter, während die App im Hintergrund ist
        t.schedule(wallDeadline: .now() + delay, leeway: .milliseconds(30))
        t.setEventHandler { [weak self] in
            self?.stop()
            fire()
        }
        timer = t
        t.resume()
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }
}

// MARK: Effekte

/// Schütteln bei falscher Antwort. `animatableData` läuft bei jedem Auslösen um 1 weiter.
private struct LessonShake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p: CGFloat = animatableData - animatableData.rounded(.down)
        let fade: CGFloat = 1 - p
        let wave: CGFloat = sin(p * .pi * 6)
        let x: CGFloat = amount * fade * wave
        return ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}

/// Sanftes An- und Abschwellen um die Mitte (richtige Antwort, Zähler, Zeitbalken). `animatableData` läuft bei jedem
/// Auslösen um 1 weiter, dazwischen ist die Ansicht unverändert.
private struct LessonPulse: GeometryEffect {
    var x: CGFloat
    var y: CGFloat
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p: CGFloat = animatableData - animatableData.rounded(.down)
        // Beginnt und endet in Ruhe, darum wirkt es weich
        let wave: CGFloat = 0.5 - 0.5 * cos(p * .pi * 2)
        let sx: CGFloat = 1 + x * wave
        let sy: CGFloat = 1 + y * wave
        let cx: CGFloat = size.width / 2
        let cy: CGFloat = size.height / 2
        let t = CGAffineTransform(translationX: cx, y: cy).scaledBy(x: sx, y: sy).translatedBy(x: -cx, y: -cy)
        return ProjectionTransform(t)
    }
}

/// Ausblendende Aufgabe oder Rückmeldung: sofort nicht mehr antippbar und für VoiceOver (und Tests) weg
private struct LessonLeaving: ViewModifier {
    let gone: Bool

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!gone)
            .accessibilityHidden(gone)
    }
}

private extension AnyTransition {
    static var lessonLeaving: AnyTransition {
        .modifier(active: LessonLeaving(gone: true), identity: LessonLeaving(gone: false))
    }

    /// Erscheinen mit kurzem Schütteln (falsche Antwort in der Blitzrunde)
    static var lessonShakeIn: AnyTransition {
        .modifier(active: LessonShake(amount: 8, animatableData: 0), identity: LessonShake(amount: 8, animatableData: 1))
    }
}

// MARK: Kopfzeile

/// Restzeit der Blitzrunde. Nur dieser Balken wird im Takt neu gezeichnet, nicht die ganze Lektion: vier feste Schritte je
/// Sekunde von gut einem Punkt. Das wirkt ruhig, und dazwischen steht das Bild – eine Animation von Schritt zu Schritt
/// liefe 60 Sekunden lang mit voller Bildrate.
/// In den letzten 10 Sekunden ist er rot und schwillt zu jeder vollen Sekunde einmal sanft an.
private struct LessonTimeBar: View {
    let start: Date
    let end: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var energy = Energy.shared

    var body: some View {
        // Vorführmodus: ein Schritt je Sekunde – XCUITest wartet vor jeder Aktion, bis die App zur Ruhe kommt
        let step: TimeInterval = Demo.still ? 1 : 0.25
        TimelineView(.periodic(from: start, by: step)) { ctx in
            bar(left: max(0, end.timeIntervalSince(ctx.date)))
        }
    }

    private func bar(left: TimeInterval) -> some View {
        let total: TimeInterval = max(1, end.timeIntervalSince(start))
        let frac = CGFloat(min(1, left / total))
        // Volle Sekunden; das Hundertstel fängt Rundungsreste ab, sonst käme der Herzschlag mal einen Schritt später
        let seconds: Double = max(0, (left - 0.01).rounded(.up))
        let hurry = seconds <= 10
        let beats: CGFloat = hurry ? CGFloat(11 - seconds) : 0
        let calm = reduceMotion || energy.saving || Demo.still
        let beat: Animation? = calm ? nil : Motion.keyframes(0.4)
        return GeometryReader { g in
            let least: CGFloat = frac > 0 ? 16 : 0
            ZStack(alignment: .leading) {
                Capsule().fill(K.bg3)
                Capsule().fill(hurry ? K.bad : K.gold)
                    .animation(Motion.fade, value: hurry)
                    .frame(width: max(least, g.size.width * frac))
            }
        }
        .frame(height: 16)
        .modifier(LessonPulse(x: 0, y: calm ? 0 : 0.25, animatableData: beats))
        .animation(beat, value: beats)
        .accessibilityElement()
        .accessibilityLabel(tr("Restzeit"))
        .accessibilityValue(tr("\(Int(seconds)) Sekunden"))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Punkte der Blitzrunde: Ziffern rollen, das Ganze schwillt kurz an
private struct BlitzScore: View {
    let score: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let swell: CGFloat = reduceMotion ? 0 : 0.14
        let beat: Animation? = reduceMotion ? nil : Motion.keyframes(0.4)
        HStack(spacing: 2) {
            Image(systemName: "bolt.fill").foregroundColor(K.gold)
            Text("\(score)").font(rounded(17)).foregroundColor(K.gold2)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : Motion.snappy, value: score)
        }
        .modifier(LessonPulse(x: swell, y: swell, animatableData: CGFloat(score)))
        .animation(beat, value: score)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("Punkte: \(score)"))
    }
}

/// Kombo ab 3 richtigen Antworten in Folge, mit Flamme; schwillt bei jeder weiteren kurz an
private struct ComboBadge: View {
    let combo: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let swell: CGFloat = reduceMotion ? 0 : 0.14
        let beat: Animation? = reduceMotion ? nil : Motion.keyframes(0.4)
        HStack(spacing: 2) {
            Image(systemName: "flame.fill").foregroundColor(K.flame)
            Text("\(combo)").font(rounded(17)).foregroundColor(K.flame)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : Motion.snappy, value: combo)
        }
        .modifier(LessonPulse(x: swell, y: swell, animatableData: CGFloat(combo)))
        .animation(beat, value: combo)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("\(combo) richtig in Folge"))
    }
}

// MARK: Aufgabe

/// Eine Aufgabe mit eigener Scrollansicht: Jede neue Aufgabe beginnt oben, auch wenn die alte gescrollt war.
private struct QuestionPage: View {
    let l: LessonSession
    let focus: AccessibilityFocusState<UUID?>.Binding
    let onChoose: (LessonSession.Pick) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                QuestionBody(l: l, focus: focus, onChoose: onChoose)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                    .frame(maxWidth: .infinity)
            }
            .softBounce()
            // Kleines iPhone, langer Text: Beim Tippen rückt das Antwortfeld ins Bild (sonst bewegt sich nichts)
            .onChange(of: l.input) { _ in
                withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { proxy.scrollTo(QuestionBody.answerID) }
            }
            // Ebenso nach einem Tipp: Er steht direkt über dem Antwortfeld. Einen Durchlauf später, dann ist er im Layout.
            .onChange(of: l.hints) { _ in
                DispatchQueue.main.async {
                    withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { proxy.scrollTo(QuestionBody.answerID) }
                }
            }
        }
    }
}

private struct QuestionBody: View {
    static let answerID = "answer"

    let l: LessonSession
    let focus: AccessibilityFocusState<UUID?>.Binding
    let onChoose: (LessonSession.Pick) -> Void

    var body: some View {
        let q = l.question
        // Die Aufgabe selbst ist immer deutsch, übersetzt wird erst hier
        let prompt = tr(q.prompt)
        let big = q.expr || (q.story.isEmpty && prompt.count <= 30)
        let fb = l.phase == .feedback
        let mood: Taler.Mood = fb ? (l.ok == true ? .cheer : .sad) : .think
        VStack(alignment: .leading, spacing: 14) {
            if l.isRetry {
                Label(tr("Fehler von vorhin – neue Aufgabe"), systemImage: "arrow.clockwise")
                    .font(rounded(13, .semibold))
                    .foregroundColor(K.goldInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(K.goldSoft))
            }
            Text(tr(q.label))
                .font(rounded(20))
                .foregroundColor(K.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused(focus, equals: l.current.id)
            if !q.story.isEmpty || !big {
                HStack(alignment: .top, spacing: 8) {
                    // Nur die Stimmung wechselt; bei richtiger Antwort hüpft Taler von selbst
                    Taler(mood: mood, size: 64)
                    VStack(alignment: .leading, spacing: 8) {
                        if !q.story.isEmpty {
                            Text(tr(q.story)).font(.system(size: 16)).foregroundColor(K.ink)
                        }
                        if !big {
                            Text(prompt).font(rounded(19, .semibold)).foregroundColor(K.ink)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(SpeechBubble().fill(K.bg2))
                    .overlay(SpeechBubble().stroke(K.line, lineWidth: 1.5))
                }
            }
            if big {
                Text(prompt)
                    .font(rounded(Self.promptSize(prompt), .semibold))
                    .foregroundColor(K.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
            }
            if let claim = q.claim {
                Text(tr(claim))
                    .font(rounded(22))
                    .foregroundColor(K.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.bg2))
                    .frame(maxWidth: .infinity)
            }
            if l.hints > 0 {
                HintBox(steps: l.shownHints)
                    .transition(.opacity)
            }
            Group {
                switch q.type {
                case .input: AnswerBox(l: l)
                case .choice: Options(l: l, onChoose: onChoose)
                case .tf: TrueFalse(l: l, onChoose: onChoose)
                }
            }
            .id(Self.answerID)
        }
    }

    /// Große Aufgabe: 42 pt. Nur ein sehr langes Wort („Oprocentowanie“) macht sie kleiner, sonst bräche es mittendrin um.
    private static func promptSize(_ s: String) -> CGFloat {
        // Geschützte Leerzeichen („1 234,50 €“) trennen nicht
        let longest = s.split(separator: " ").map(\.count).max() ?? 0
        guard longest > 11 else { return 42 }
        let room: CGFloat = UIScreen.main.bounds.width - 40
        return min(42, (room / (CGFloat(longest) * 0.6)).rounded(.down))
    }
}

/// Aufgedeckte Schritte des Lösungswegs, zwischen Aufgabe und Antwort
private struct HintBox: View {
    let steps: [String]

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 17))
                .foregroundColor(K.gold2)
                .accessibilityHidden(true)
            StepList(steps: steps)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.goldSoft))
    }
}

/// Sprechblase mit Spitze nach links (zum Maskottchen)
private struct SpeechBubble: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: r, cornerRadius: 16, style: .continuous)
        p.move(to: CGPoint(x: r.minX, y: r.minY + 20))
        p.addLine(to: CGPoint(x: r.minX - 8, y: r.minY + 27))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + 34))
        return p
    }
}

/// Antwortfeld: Ziffern ploppen beim Tippen auf; nach dem Prüfen rot mit Schütteln oder grün mit kurzem Anschwellen
/// (genauso die Antwortknöpfe, siehe `OptionButton`).
private struct AnswerBox: View {
    let l: LessonSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let q = l.question
        let state: Bool? = l.phase == .feedback ? l.ok : nil
        let color: Color = state == true ? K.okInk : state == false ? K.badInk : K.ink
        let border: Color = state == true ? K.ok : state == false ? K.bad : K.line
        let fill: Color = state == true ? K.okSoft : state == false ? K.badSoft : K.bg
        let shake: CGFloat = state == false && !reduceMotion ? 8 : 0
        let swell: CGFloat = state == true && !reduceMotion ? 0.04 : 0
        let answered = CGFloat(l.right + l.wrong)
        let typed = typing(l.input)
        let unit = tr(q.unit)
        // €5 statt 5 €
        let before = I18n.lang == .en && q.unit == "€"
        let size = LessonTypedSize.fit(typed, unit: unit, expr: q.expr)
        let said = before ? unit + typed : "\(typed) \(unit)"
        let effect: Animation? = reduceMotion ? nil : Motion.keyframes(0.45)
        let pop: Animation? = reduceMotion ? nil : Motion.snappy
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if q.expr { Text("=").font(rounded(36)).foregroundColor(K.ink3) }
            if before { unitText(unit) }
            // Wird es doch einmal eng, gibt die Einheit nach und nicht die Zahl
            LessonTyped(text: typed, size: size, color: color, strike: state == false, caret: state == nil)
                .layoutPriority(1)
            if !before && !unit.isEmpty { unitText(unit) }
        }
        .lineLimit(1)
        .padding(.horizontal, 20)
        .frame(minWidth: 220, minHeight: 72)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(border, lineWidth: 2.5))
        .animation(Motion.fade, value: state)
        .modifier(LessonShake(amount: shake, animatableData: answered))
        .modifier(LessonPulse(x: swell, y: swell, animatableData: answered))
        .animation(effect, value: answered)
        .frame(maxWidth: .infinity)
        .animation(pop, value: typed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Deine Antwort"))
        .accessibilityValue(l.input.isEmpty ? tr("leer") : said)
    }

    private func unitText(_ s: String) -> some View {
        Text(s).font(rounded(20, .semibold)).foregroundColor(K.ink2).minimumScaleFactor(0.6)
    }
}

/// Eingetippte Zahl: Jedes neue Zeichen ploppt auf, dahinter ein dezenter Cursor.
private struct LessonTyped: View {
    let text: String
    let size: CGFloat
    let color: Color
    let strike: Bool
    let caret: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let chars = Array(text)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(chars.indices, id: \.self) { i in
                Text(String(chars[i]))
                    .foregroundColor(color)
                    .strikethrough(strike, color: color)
                    .transition(charTransition)
            }
            LessonCaret(height: size * 0.78, on: caret, text: text)
                .padding(.horizontal, 2)
            if chars.isEmpty {
                Text("?")
                    .foregroundColor(K.ink3.opacity(0.5))
                    .transition(.opacity)
            }
        }
        .font(rounded(size))
    }

    private var charTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let pop = AnyTransition.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity)
        return .asymmetric(insertion: pop, removal: .opacity)
    }
}

/// Dezenter Cursor: blinkt nach jeder Eingabe noch rund zehn Sekunden, dann bleibt er sichtbar stehen. Beim Nachdenken
/// über einer Aufgabe läuft so nichts mehr. Im Stromsparmodus und bei „Bewegung reduzieren“ steht er immer.
private struct LessonCaret: View {
    let height: CGFloat
    let on: Bool
    /// Eingabe: Jede Änderung lässt das Blinken neu beginnen
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var energy = Energy.shared
    @State private var lit = true

    /// Wechsel hell/dunkel, je 0,55 s; gerade Anzahl, damit der Cursor am Ende sichtbar ist
    private static let blinks = 18

    private struct Cue: Equatable {
        let text: String
        let active: Bool
    }

    var body: some View {
        let cue = Cue(text: text, active: on && !reduceMotion && !energy.saving && !Demo.still)
        let strength: Double = lit ? 0.85 : 0.12
        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            .fill(K.pri)
            .frame(width: 3, height: height)
            .opacity(on ? strength : 0)
            .animation(Motion.fade, value: lit)
            .task(id: cue) { await blink(cue.active) }
    }

    /// Endet von selbst; die nächste Eingabe (oder das Ausblenden) bricht sie ab
    @MainActor
    private func blink(_ active: Bool) async {
        lit = true
        guard active else { return }
        for _ in 0 ..< Self.blinks {
            try? await Task.sleep(nanoseconds: 550_000_000)
            if Task.isCancelled { return }
            lit.toggle()
        }
    }
}

/// Schriftgröße der Eingabe: so groß wie möglich, ohne dass das Antwortfeld zu breit wird (auch auf dem SE).
private enum LessonTypedSize {
    static func fit(_ text: String, unit: String, expr: Bool) -> CGFloat {
        let screen: CGFloat = UIScreen.main.bounds.width
        // Lange Einheiten („percentage points“) sind je Zeichen etwas schmaler
        let perChar: CGFloat = unit.count > 13 ? 10.5 : 12
        let unitWidth: CGFloat = unit.isEmpty ? 0 : CGFloat(unit.count) * perChar + 8
        let exprWidth: CGFloat = expr ? 30 : 0
        // Ränder der Aufgabe (2 × 20) und des Feldes (2 × 20), Cursor und etwas Luft
        let room: CGFloat = screen - 80 - unitWidth - exprWidth - 16
        var ems: CGFloat = 0
        for ch in text {
            let w: CGFloat = ch.isNumber ? 0.66 : 0.36
            ems += w
        }
        guard ems > 0 else { return 36 }
        let raw: CGFloat = room / ems
        let stepped: CGFloat = (raw / 2).rounded(.down) * 2
        return min(36, max(16, stepped))
    }
}

// MARK: Antwortknöpfe

/// Darstellung eines Antwortknopfs je nach Zustand
private enum OptionLook: Equatable {
    case normal, picked, right, wrong

    var bg: Color {
        switch self {
        case .normal: return K.bg
        case .picked: return K.priSoft
        case .right: return K.okSoft
        case .wrong: return K.badSoft
        }
    }

    var line: Color {
        switch self {
        case .normal: return K.line
        case .picked: return K.pri
        case .right: return K.ok
        case .wrong: return K.bad
        }
    }

    var fg: Color {
        switch self {
        case .normal: return K.ink
        case .picked: return K.pri
        case .right: return K.okInk
        case .wrong: return K.badInk
        }
    }
}

private func look(_ l: LessonSession, _ p: LessonSession.Pick, correct: Bool) -> OptionLook {
    if l.phase == .feedback {
        if correct { return .right }
        if l.pick == p { return .wrong }
        return .normal
    }
    return l.pick == p ? .picked : .normal
}

/// 3D-Antwortknopf: sinkt beim Drücken ein und federt zurück
private struct OptionStyle: ButtonStyle {
    let look: OptionLook
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        OptionBody(configuration: configuration, look: look, height: height)
    }
}

private struct OptionBody: View {
    let configuration: ButtonStyleConfiguration
    let look: OptionLook
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed
        let edge: CGFloat = 4
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let release: Animation? = pressed || reduceMotion ? nil : Motion.release
        configuration.label
            .font(rounded(19))
            .foregroundColor(look.fg)
            .multilineTextAlignment(.center)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(shape.fill(look.bg))
            .overlay(shape.stroke(look.line, lineWidth: 2))
            .offset(y: pressed ? edge : 0)
            .background(shape.fill(look.line).offset(y: edge))
            .padding(.bottom, edge)
            .contentShape(Rectangle())
            .animation(release, value: pressed)
            .animation(Motion.fade, value: look)
    }
}

/// Antwortknopf mit Zustand: nach dem Prüfen schwillt die richtige Antwort kurz an, eine falsche schüttelt sich
private struct OptionButton<Content: View>: View {
    let l: LessonSession
    let pick: LessonSession.Pick
    let correct: Bool
    var height: CGFloat = 62
    let onChoose: (LessonSession.Pick) -> Void
    @ViewBuilder var label: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let lk = look(l, pick, correct: correct)
        let answered = CGFloat(l.right + l.wrong)
        let shake: CGFloat = lk == .wrong && !reduceMotion ? 8 : 0
        let swell: CGFloat = lk == .right && !reduceMotion ? 0.04 : 0
        let effect: Animation? = reduceMotion ? nil : Motion.keyframes(0.45)
        let verdict: String = lk == .right ? tr("richtig") : lk == .wrong ? tr("falsch") : ""
        Button { onChoose(pick) } label: { label }
            .buttonStyle(OptionStyle(look: lk, height: height))
            .disabled(l.phase == .feedback)
            .modifier(LessonShake(amount: shake, animatableData: answered))
            .modifier(LessonPulse(x: swell, y: swell, animatableData: answered))
            .animation(effect, value: answered)
            .accessibilityAddTraits(l.pick == pick ? .isSelected : [])
            .accessibilityValue(verdict)
    }
}

private struct Options: View {
    let l: LessonSession
    let onChoose: (LessonSession.Pick) -> Void

    var body: some View {
        let q = l.question
        let opts = (q.options ?? []).map { tr($0) }
        let one = opts.contains { $0.count > 12 }
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: one ? 1 : 2)
        LazyVGrid(columns: cols, spacing: 10) {
            ForEach(opts.indices, id: \.self) { i in
                OptionButton(l: l, pick: .index(i), correct: i == q.correctIndex, onChoose: onChoose) {
                    Text(opts[i])
                }
            }
        }
        .padding(.top, 4)
    }
}

private struct TrueFalse: View {
    let l: LessonSession
    let onChoose: (LessonSession.Pick) -> Void

    var body: some View {
        let q = l.question
        HStack(spacing: 10) {
            ForEach([true, false], id: \.self) { v in
                OptionButton(l: l, pick: .bool(v), correct: v == q.correctBool, height: 72, onChoose: onChoose) {
                    Label(v ? tr("Stimmt") : tr("Stimmt nicht"), systemImage: v ? "checkmark" : "xmark")
                }
            }
        }
        .padding(.top, 4)
    }
}

// MARK: Ziffernblock

/// Equatable ohne die Aktion: Ein Tastendruck ändert nur das Antwortfeld, der Ziffernblock wird übersprungen.
private struct Keypad: View, Equatable {
    let onKey: (String) -> Void
    private static let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [",", "0", "del"]]

    nonisolated static func == (a: Keypad, b: Keypad) -> Bool { true }

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Self.rows.indices, id: \.self) { r in
                HStack(spacing: 8) {
                    ForEach(Self.rows[r], id: \.self) { k in
                        Button { onKey(k) } label: { face(k) }
                            .buttonStyle(KeyStyle())
                            .accessibilityLabel(k == "del" ? tr("Löschen") : k == "," ? tr("Komma") : k)
                    }
                }
            }
        }
        .frame(height: keypadHeight)
    }

    @ViewBuilder
    private func face(_ k: String) -> some View {
        if k == "del" {
            Image(systemName: "delete.left").font(.system(size: 22, weight: .semibold))
        } else {
            // Die Taste zeigt „,“ oder „.“, die Lektion bekommt immer „,“
            Text(k == "," ? decimalSign : k).font(rounded(26, .semibold))
        }
    }

    private var keypadHeight: CGFloat {
        // Kleine iPhones (SE): etwas flacher, damit die Aufgabe sichtbar bleibt
        // 4 Reihen à 46 bzw. 54 pt (inklusive 4 pt Kante) plus 3 Abstände à 8 pt
        let small: CGFloat = 208
        let normal: CGFloat = 240
        return UIScreen.main.bounds.height < 700 ? small : normal
    }
}

/// „Prüfen“ bzw. „OK“ in der Blitzrunde. Equatable ohne die Aktion (wie `Keypad`).
private struct CheckButton: View, Equatable {
    let title: String
    let ready: Bool
    let onTap: () -> Void

    nonisolated static func == (a: CheckButton, b: CheckButton) -> Bool { a.title == b.title && a.ready == b.ready }

    var body: some View {
        Button(title, action: { onTap() })
            .buttonStyle(ChunkyButtonStyle(color: K.ok, edge: K.ok2))
            .disabled(!ready)
            .accessibilityHint(ready ? "" : tr("Erst eine Antwort eingeben"))
    }
}

/// Taste mit 3D-Kante wie die großen Knöpfe: sinkt beim Drücken sofort ein, federt beim Loslassen zurück
private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        KeyBody(configuration: configuration)
    }
}

private struct KeyBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed
        let edge: CGFloat = 4
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let release: Animation? = pressed || reduceMotion ? nil : Motion.release
        configuration.label
            .foregroundColor(K.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(pressed ? K.bg3 : K.bg2))
            .overlay(shape.stroke(K.line, lineWidth: 1.5))
            .offset(y: pressed ? edge : 0)
            .background(shape.fill(K.line).offset(y: edge))
            .padding(.bottom, edge)
            .contentShape(Rectangle())
            .animation(release, value: pressed)
    }
}

// MARK: Rückmeldung

private struct FeedbackPanel: View {
    let l: LessonSession
    let onNext: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showWay: Bool
    @State private var iconIn = false
    /// Seit wann die Rückmeldung da ist (Laufzeit des iPhones, unabhängig von der Uhrzeit)
    @State private var since = ProcessInfo.processInfo.systemUptime

    init(l: LessonSession, onNext: @escaping () -> Void) {
        self.l = l
        self.onNext = onNext
        // Bei Fehlern den Lösungsweg gleich zeigen
        _showWay = State(initialValue: l.ok != true)
    }

    var body: some View {
        let q = l.question
        let ok = l.ok == true
        let sub = l.feedbackSub
        let title: String = !ok ? tr("Nicht ganz") : l.praiseText.isEmpty ? tr("Richtig!") : tr(l.praiseText)
        let shown = iconIn || reduceMotion
        let iconScale: CGFloat = shown ? 1 : 0.4
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: ok ? "checkmark" : "xmark")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(ok ? K.ok : K.bad))
                    .scaleEffect(iconScale)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(rounded(22))
                        .foregroundColor(ok ? K.okInk : K.badInk)
                    if !sub.isEmpty {
                        Text(sub)
                            .font(rounded(16, .semibold))
                            .foregroundColor(ok ? K.okInk : K.badInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            if !q.steps.isEmpty {
                way(q.steps)
            }
            Button(ok ? tr("Weiter") : tr("Verstanden"), action: { proceed(ok) })
                .buttonStyle(ChunkyButtonStyle(color: ok ? K.ok : K.bad, edge: ok ? K.ok2 : K.bad2))
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .background((ok ? K.okSoft : K.badSoft).ignoresSafeArea(edges: .bottom))
        .onAppear {
            if !reduceMotion {
                withAnimation((ok ? Motion.bouncy : Motion.smooth).delay(0.08)) { iconIn = true }
            }
            UIAccessibility.post(notification: .announcement, argument: ok ? tr("Richtig") : "\(title). \(sub)")
        }
    }

    /// „Verstanden“ liegt genau dort, wo eben noch „Prüfen“ war: Der zweite Tipp eines Doppeltipps würde die Lösung
    /// überspringen, bevor man sie gesehen hat. „Weiter“ nach einer richtigen Antwort geht sofort, im Vorführmodus auch
    /// „Verstanden“: Klicktests tippen einmal, das aber manchmal schneller als ein Mensch.
    private func proceed(_ ok: Bool) {
        guard ok || Demo.still || ProcessInfo.processInfo.systemUptime - since > 0.3 else { return }
        onNext()
    }

    /// Lösungsweg zum Auf- und Zuklappen (weich, mit Drehpfeil)
    private func way(_ steps: [String]) -> some View {
        let toggle: Animation = Motion.pick(Motion.snappy, reduceMotion)
        let reveal: AnyTransition = reduceMotion ? .opacity : AnyTransition.move(edge: .top).combined(with: .opacity)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(toggle) { showWay.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(tr("Lösungsweg")).font(rounded(16)).foregroundColor(K.ink2)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(K.ink2)
                        .rotationEffect(.degrees(showWay ? 90 : 0))
                }
                .frame(minHeight: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("Lösungsweg"))
            .accessibilityValue(showWay ? tr("aufgeklappt") : tr("zugeklappt"))
            // Eigener Rahmen, der beim Aufklappen mitwächst und den hereingleitenden Inhalt abschneidet
            VStack(alignment: .leading, spacing: 0) {
                if showWay {
                    LessonSteps(steps: steps)
                        .padding(.top, 8)
                        .transition(reveal)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
        }
    }
}

/// Schritte des Lösungswegs: kurze Wege ganz, lange (selten) in einem Scrollbereich von höchstens 180 pt
private struct LessonSteps: View {
    let steps: [String]

    var body: some View {
        ScrollView {
            StepList(steps: steps)
        }
        .frame(maxHeight: 180)
        .fixedSize(horizontal: false, vertical: true)
        .softBounce()
    }
}

/// Nummerierte Schritte eines Lösungswegs (`steps` auf Deutsch, wie sie in der Aufgabe stehen)
struct StepList: View {
    let steps: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(steps.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(i + 1).").font(rounded(15)).foregroundColor(K.ink3)
                    Text(tr(steps[i])).font(.system(size: 16)).foregroundColor(K.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
