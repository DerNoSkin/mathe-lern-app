import KopfkapitalCore
import SwiftUI
import UIKit

// Eine Lektion: Aufgabe, Ziffernblock oder Antwortknöpfe, Rückmeldung mit Lösungsweg. Auch Blitzrunde und Einstufungstest.
// Leistung: Der Lektionszustand liegt in `store.lessonModel`; nur die Lektion beobachtet ihn. Ein Tastendruck zeichnet
// also nicht Lernpfad, Profil & Co. unter dem Vollbild neu. Die Restzeit der Blitzrunde tickt nur im Zeitbalken.

struct LessonView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        LessonStage(model: store.lessonModel)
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
    @State private var keyHaptic = LessonKeyHaptic()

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
            ScrollView {
                // ZStack: Beim Fragewechsel liegen alte und neue Aufgabe übereinander statt untereinander
                ZStack(alignment: .top) {
                    QuestionBody(l: l, onChoose: { choose($0) })
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 16)
                        .id(l.current.id)
                        .transition(questionTransition)
                }
                .frame(maxWidth: .infinity)
            }
            .softBounce()
            // Ziffernblock und Knopf bleiben im Layout (nur ausgeblendet), damit beim Wechsel nichts springt;
            // die Rückmeldung schiebt sich darüber.
            ZStack(alignment: .bottom) {
                controls(l)
                    .opacity(fb ? 0 : 1)
                    .allowsHitTesting(!fb)
                    .accessibilityHidden(fb)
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
        .alert("Lektion beenden?", isPresented: $showQuit) {
            Button("Beenden", role: .destructive) { store.quitLesson() }
            Button("Weiterlernen", role: .cancel) {}
        } message: {
            Text("Wenn du jetzt aufhörst, geht der Fortschritt dieser Lektion verloren.")
        }
        .onAppear {
            armClock(l)
            Haptics.prepare()
        }
        .onChange(of: l.start) { _ in armClock(model.session) }
        .onDisappear { clock.stop() }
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
            .accessibilityLabel("Lektion beenden")
            if let end = l.blitzEnd {
                LessonTimeBar(start: l.start, end: end)
                BlitzScore(score: l.score)
            } else {
                Meter(value: l.progress, color: K.ok, height: 16)
                    .animation(progressAnimation, value: l.progress)
                    .accessibilityElement()
                    .accessibilityLabel("Fortschritt")
                    .accessibilityValue("\(Int((l.progress * 100).rounded())) Prozent")
                if l.combo >= 3 {
                    ComboBadge(combo: l.combo)
                        .transition(comboTransition)
                }
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 4)
        .animation(comboAnimation, value: l.combo >= 3)
    }

    // MARK: Ziffernblock und Prüfen-Knopf

    @ViewBuilder
    private func controls(_ l: LessonSession) -> some View {
        let blitz = l.kind == .blitz
        let input = l.question.type == .input
        VStack(spacing: 8) {
            if input { Keypad(onKey: { key($0) }) }
            if input || !blitz {
                Button(blitz ? "OK" : "Prüfen", action: { submit() })
                    .buttonStyle(ChunkyButtonStyle(color: K.ok, edge: K.ok2))
                    .disabled(!l.canSubmit)
                    .accessibilityHint(l.canSubmit ? "" : "Erst eine Antwort eingeben")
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

    /// Fragewechsel: federnd, alte Aufgabe nach links hinaus, neue von rechts herein
    private var stepAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : .spring(response: 0.42, dampingFraction: 0.8)
    }

    /// Nach dem Prüfen: Rückmeldung federt von unten herein
    private var checkAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.8)
    }

    private var progressAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.72)
    }

    private var comboAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.6)
    }

    private var comboTransition: AnyTransition {
        reduceMotion ? AnyTransition.opacity : AnyTransition.scale(scale: 0.2).combined(with: .opacity)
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
        let pop = AnyTransition.scale(scale: 0.6).combined(with: .opacity)
        return .asymmetric(insertion: good ? pop : pop.combined(with: .lessonShakeIn), removal: .opacity)
    }

    // MARK: Aktionen

    private func timeIsUp(_ l: LessonSession) -> Bool {
        l.kind == .blitz && l.timeLeft() <= 0
    }

    private func key(_ k: String) {
        guard let l = model.session, l.phase == .ask, l.question.type == .input, !timeIsUp(l) else { return }
        keyHaptic.tap()
        model.session?.key(k)
    }

    private func choose(_ p: LessonSession.Pick) {
        guard let l = model.session, l.phase == .ask, !timeIsUp(l) else { return }
        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.65)
        withAnimation(anim) { _ = model.session?.choose(p) }
        if l.kind == .blitz {
            submit()
        } else {
            SoundPlayer.shared.play(.tap)
            Haptics.tap()
        }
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
                let c = model.session?.combo ?? 0
                SoundPlayer.shared.play(c >= 3 && c % 3 == 0 ? .combo : .ok)
                Haptics.success()
            } else {
                SoundPlayer.shared.play(.bad)
                Haptics.error()
            }
        case let .blitz(ok, text):
            SoundPlayer.shared.play(ok ? .ok : .bad)
            if ok { Haptics.tap() } else { Haptics.error() }
            showFlash(text, good: ok)
        }
    }

    private func showFlash(_ text: String, good: Bool) {
        let f = Flash(text: text, good: good)
        let anim: Animation = reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.6)
        withAnimation(anim) { flash = f }
        let said = text.hasPrefix("= ") ? "Richtig ist " + String(text.dropFirst(2)) : text
        UIAccessibility.post(notification: .announcement, argument: good ? "Richtig" : "Falsch. " + said)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            if flash == f {
                withAnimation(.easeOut(duration: 0.2)) { flash = nil }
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
        if finished {
            store.finishLesson()
        } else if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .layoutChanged, argument: nil)
        }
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

/// Einmaliger Zeitgeber für das Ende der Blitzrunde
private final class LessonClock {
    private var work: DispatchWorkItem?

    func arm(at end: Date, _ fire: @escaping () -> Void) {
        work?.cancel()
        let w = DispatchWorkItem(block: fire)
        work = w
        let delay: TimeInterval = max(0, end.timeIntervalSinceNow)
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + delay, execute: w)
    }

    func stop() {
        work?.cancel()
        work = nil
    }
}

/// Haptik für den Ziffernblock: ein vorbereiteter Erzeuger, damit auch schnelles Tippen sofort spürbar ist
private final class LessonKeyHaptic {
    private var generator: UIImpactFeedbackGenerator?

    func tap() {
        guard Haptics.enabled else { return }
        let g = generator ?? UIImpactFeedbackGenerator(style: .light)
        generator = g
        g.impactOccurred()
        g.prepare()
    }
}

private extension View {
    /// Kurze Inhalte sollen nicht federn (ab iOS 16.4).
    @ViewBuilder func softBounce() -> some View {
        if #available(iOS 16.4, *) {
            self.scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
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

/// Hüpfer bei richtiger Antwort: zwei kleiner werdende Sprünge
private struct LessonHop: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p: CGFloat = animatableData - animatableData.rounded(.down)
        let fade: CGFloat = 1 - p
        let wave: CGFloat = abs(sin(p * .pi * 2))
        let y: CGFloat = -amount * fade * wave
        return ProjectionTransform(CGAffineTransform(translationX: 0, y: y))
    }
}

/// Federndes Aufploppen (Zähler in der Kopfzeile)
private struct LessonPop: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p: CGFloat = animatableData - animatableData.rounded(.down)
        let fade: CGFloat = (1 - p) * (1 - p)
        let wave: CGFloat = sin(p * .pi * 2.5)
        let s: CGFloat = 1 + amount * fade * wave
        let cx: CGFloat = size.width / 2
        let cy: CGFloat = size.height / 2
        let t = CGAffineTransform(translationX: cx, y: cy).scaledBy(x: s, y: s).translatedBy(x: -cx, y: -cy)
        return ProjectionTransform(t)
    }
}

/// Grünes Aufleuchten: ein Rahmen, der sich kurz ausdehnt und verblasst
private struct LessonGlow: View, Animatable {
    var animatableData: CGFloat
    let color: Color
    let radius: CGFloat

    var body: some View {
        let p: CGFloat = animatableData - animatableData.rounded(.down)
        let spread: CGFloat = 10 * p
        let strength = Double(sin(p * .pi))
        RoundedRectangle(cornerRadius: radius + spread, style: .continuous)
            .stroke(color, lineWidth: 3)
            .padding(-spread)
            .opacity(strength)
            .allowsHitTesting(false)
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

/// Restzeit der Blitzrunde. Nur dieser Balken wird im Takt neu gezeichnet, nicht die ganze Lektion.
/// In den letzten 10 Sekunden wird er rot und pulsiert dezent.
private struct LessonTimeBar: View {
    let start: Date
    let end: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Vorführmodus (Oberflächentests): keine Dauerbewegung, nur ein Schritt pro Sekunde –
    /// XCUITest wartet vor jeder Aktion, bis die App zur Ruhe kommt.
    private var calm: Bool { Demo.scene != nil }

    var body: some View {
        let period: TimeInterval = calm ? 1 : 0.2
        TimelineView(.periodic(from: start, by: period)) { ctx in
            bar(left: max(0, end.timeIntervalSince(ctx.date)))
        }
    }

    private func bar(left: TimeInterval) -> some View {
        let total: TimeInterval = max(1, end.timeIntervalSince(start))
        let frac = CGFloat(min(1, left / total))
        let hurry = left < 10
        let still = reduceMotion || calm
        let beat: CGFloat = hurry && !still ? CGFloat(0.5 + 0.5 * cos(2 * Double.pi * left)) : 0
        let pulse: CGFloat = 1 + 0.22 * beat
        let tick: Animation? = calm ? nil : .linear(duration: 0.2)
        return GeometryReader { g in
            let minWidth: CGFloat = frac > 0 ? 16 : 0
            ZStack(alignment: .leading) {
                Capsule().fill(K.bg3)
                Capsule().fill(hurry ? K.bad : K.gold)
                    .frame(width: max(minWidth, g.size.width * frac))
            }
        }
        .frame(height: 16)
        .scaleEffect(x: 1, y: pulse)
        .animation(tick, value: left)
        .accessibilityElement()
        .accessibilityLabel("Restzeit")
        .accessibilityValue("\(Int(left.rounded(.up))) Sekunden")
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Punkte der Blitzrunde: Ziffern rollen, das Ganze ploppt kurz
private struct BlitzScore: View {
    let score: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pop: CGFloat = reduceMotion ? 0 : 0.28
        let anim: Animation? = reduceMotion ? nil : .linear(duration: 0.45)
        HStack(spacing: 2) {
            Image(systemName: "bolt.fill").foregroundColor(K.gold)
            Text("\(score)").font(rounded(17)).foregroundColor(K.gold2)
                .contentTransition(.numericText())
        }
        .modifier(LessonPop(amount: pop, animatableData: CGFloat(score)))
        .animation(anim, value: score)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Punkte: \(score)")
    }
}

/// Kombo ab 3 richtigen Antworten in Folge: ploppt mit Flamme auf
private struct ComboBadge: View {
    let combo: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pop: CGFloat = reduceMotion ? 0 : 0.32
        let anim: Animation? = reduceMotion ? nil : .linear(duration: 0.5)
        HStack(spacing: 2) {
            Image(systemName: "flame.fill").foregroundColor(K.flame)
            Text("\(combo)").font(rounded(17)).foregroundColor(K.flame)
                .contentTransition(.numericText())
        }
        .modifier(LessonPop(amount: pop, animatableData: CGFloat(combo)))
        .animation(anim, value: combo)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(combo) richtig in Folge")
    }
}

// MARK: Aufgabe

private struct QuestionBody: View {
    let l: LessonSession
    let onChoose: (LessonSession.Pick) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let q = l.question
        let big = q.expr || (q.story.isEmpty && q.prompt.count <= 30)
        let fb = l.phase == .feedback
        let mood: Taler.Mood = fb ? (l.ok == true ? .cheer : .sad) : .think
        let hop: CGFloat = mood == .cheer && !reduceMotion ? 8 : 0
        let answered = CGFloat(l.right + l.wrong)
        VStack(alignment: .leading, spacing: 14) {
            if l.isRetry {
                Label("Fehler von vorhin – neue Aufgabe", systemImage: "arrow.clockwise")
                    .font(rounded(13, .semibold))
                    .foregroundColor(K.goldInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(K.goldSoft))
            }
            Text(q.label)
                .font(rounded(20))
                .foregroundColor(K.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !q.story.isEmpty || !big {
                HStack(alignment: .top, spacing: 8) {
                    // Nur die Stimmung wechselt; bei richtiger Antwort hüpft Taler kurz
                    Taler(mood: mood, size: 64)
                        .modifier(LessonHop(amount: hop, animatableData: answered))
                        .animation(.linear(duration: 0.5), value: answered)
                    VStack(alignment: .leading, spacing: 8) {
                        if !q.story.isEmpty {
                            Text(q.story).font(.system(size: 16)).foregroundColor(K.ink)
                        }
                        if !big {
                            Text(q.prompt).font(rounded(19, .semibold)).foregroundColor(K.ink)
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
                Text(q.prompt)
                    .font(rounded(42, .semibold))
                    .foregroundColor(K.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
            }
            if let claim = q.claim {
                Text(claim)
                    .font(rounded(22))
                    .foregroundColor(K.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.bg2))
                    .frame(maxWidth: .infinity)
            }
            switch q.type {
            case .input: AnswerBox(l: l)
            case .choice: Options(l: l, onChoose: onChoose)
            case .tf: TrueFalse(l: l, onChoose: onChoose)
            }
        }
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

/// Antwortfeld: Ziffern ploppen beim Tippen auf; nach dem Prüfen rot mit Schütteln oder grün mit Hüpfer.
private struct AnswerBox: View {
    let l: LessonSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let q = l.question
        let state: Bool? = l.phase == .feedback ? l.ok : nil
        let color: Color = state == true ? K.okInk : state == false ? K.badInk : K.ink
        let border: Color = state == true ? K.ok : state == false ? K.bad : K.line
        let fill: Color = state == true ? K.okSoft : state == false ? K.badSoft : K.bg
        let glow: Color = state == true && !reduceMotion ? K.ok : .clear
        let shake: CGFloat = state == false && !reduceMotion ? 9 : 0
        let hop: CGFloat = state == true && !reduceMotion ? 10 : 0
        let answered = CGFloat(l.right + l.wrong)
        let typed = fmtTyping(l.input)
        let size = LessonTypedSize.fit(typed, unit: q.unit, expr: q.expr)
        let effect: Animation? = reduceMotion ? nil : .linear(duration: 0.5)
        let typing: Animation? = reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.6)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if q.expr { Text("=").font(rounded(36)).foregroundColor(K.ink3) }
            LessonTyped(text: typed, size: size, color: color, strike: state == false, caret: state == nil)
            if !q.unit.isEmpty {
                Text(q.unit).font(rounded(20, .semibold)).foregroundColor(K.ink2)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 20)
        .frame(minWidth: 220, minHeight: 72)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(border, lineWidth: 2.5))
        .animation(.easeOut(duration: 0.22), value: state)
        .overlay(LessonGlow(animatableData: answered, color: glow, radius: 18))
        .modifier(LessonShake(amount: shake, animatableData: answered))
        .modifier(LessonHop(amount: hop, animatableData: answered))
        .animation(effect, value: answered)
        .frame(maxWidth: .infinity)
        .animation(typing, value: typed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Deine Antwort")
        .accessibilityValue(l.input.isEmpty ? "leer" : "\(typed) \(q.unit)")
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
            LessonCaret(height: size * 0.78, on: caret)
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
        let pop = AnyTransition.scale(scale: 0.2, anchor: .bottom).combined(with: .opacity)
        return .asymmetric(insertion: pop, removal: .opacity)
    }
}

/// Dezenter Cursor. Blinkt im Halbsekundentakt mit kurzem Überblenden (kein Dauer-Animieren).
private struct LessonCaret: View {
    let height: CGFloat
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Blinken nur im normalen Betrieb; im Vorführmodus bleibt der Cursor stehen (XCUITest wartet auf Ruhe)
        if on && !reduceMotion && Demo.scene == nil {
            TimelineView(.periodic(from: .now, by: 0.55)) { ctx in
                let lit = Int(ctx.date.timeIntervalSinceReferenceDate / 0.55) % 2 == 0
                bar
                    .opacity(lit ? 0.85 : 0.12)
                    .animation(.easeInOut(duration: 0.12), value: lit)
            }
        } else {
            bar.opacity(on ? 0.85 : 0)
        }
    }

    private var bar: some View {
        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            .fill(K.pri)
            .frame(width: 3, height: height)
    }
}

/// Schriftgröße der Eingabe: so groß wie möglich, ohne dass das Antwortfeld zu breit wird (auch auf dem SE).
private enum LessonTypedSize {
    static func fit(_ text: String, unit: String, expr: Bool) -> CGFloat {
        let screen: CGFloat = UIScreen.main.bounds.width
        let unitWidth: CGFloat = unit.isEmpty ? 0 : CGFloat(unit.count) * 12 + 8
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
        let release: Animation? = pressed || reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.5)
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
            .animation(.easeOut(duration: 0.18), value: look)
    }
}

/// Antwortknopf mit Zustand: nach dem Prüfen hüpft die richtige Antwort, eine falsche schüttelt sich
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
        let hop: CGFloat = lk == .right && !reduceMotion ? 9 : 0
        let effect: Animation? = reduceMotion ? nil : .linear(duration: 0.5)
        let verdict: String = lk == .right ? "richtig" : lk == .wrong ? "falsch" : ""
        Button { onChoose(pick) } label: { label }
            .buttonStyle(OptionStyle(look: lk, height: height))
            .disabled(l.phase == .feedback)
            .modifier(LessonShake(amount: shake, animatableData: answered))
            .modifier(LessonHop(amount: hop, animatableData: answered))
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
        let opts = q.options ?? []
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
                    Label(v ? "Stimmt" : "Stimmt nicht", systemImage: v ? "checkmark" : "xmark")
                }
            }
        }
        .padding(.top, 4)
    }
}

// MARK: Ziffernblock

private struct Keypad: View {
    let onKey: (String) -> Void
    private static let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [",", "0", "del"]]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Self.rows.indices, id: \.self) { r in
                HStack(spacing: 8) {
                    ForEach(Self.rows[r], id: \.self) { k in
                        Button { onKey(k) } label: { face(k) }
                            .buttonStyle(KeyStyle())
                            .accessibilityLabel(k == "del" ? "Löschen" : k == "," ? "Komma" : k)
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
            Text(k).font(rounded(26, .semibold))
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
        let release: Animation? = pressed || reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.55)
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
        let shown = iconIn || reduceMotion
        let iconScale: CGFloat = shown ? 1 : 0.2
        let iconTurn: Double = shown ? 0 : (ok ? -90 : 90)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: ok ? "checkmark" : "xmark")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(ok ? K.ok : K.bad))
                    .scaleEffect(iconScale)
                    .rotationEffect(.degrees(iconTurn))
                VStack(alignment: .leading, spacing: 3) {
                    Text(ok ? (l.praiseText.isEmpty ? "Richtig!" : l.praiseText) : "Nicht ganz")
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
            Button(ok ? "Weiter" : "Verstanden", action: { onNext() })
                .buttonStyle(ChunkyButtonStyle(color: ok ? K.ok : K.bad, edge: ok ? K.ok2 : K.bad2))
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .background((ok ? K.okSoft : K.badSoft).ignoresSafeArea(edges: .bottom))
        .onAppear {
            if !reduceMotion {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.5).delay(0.08)) { iconIn = true }
            }
            UIAccessibility.post(notification: .announcement, argument: ok ? "Richtig" : "Nicht ganz. \(sub)")
        }
    }

    /// Lösungsweg zum Auf- und Zuklappen (weich, mit Drehpfeil)
    private func way(_ steps: [String]) -> some View {
        let toggle: Animation = reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.36, dampingFraction: 0.86)
        let reveal: AnyTransition = reduceMotion ? .opacity : AnyTransition.move(edge: .top).combined(with: .opacity)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(toggle) { showWay.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text("Lösungsweg").font(rounded(16)).foregroundColor(K.ink2)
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
            .accessibilityLabel("Lösungsweg")
            .accessibilityValue(showWay ? "aufgeklappt" : "zugeklappt")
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
            VStack(alignment: .leading, spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(i + 1).").font(rounded(15)).foregroundColor(K.ink3)
                        Text(steps[i]).font(.system(size: 16)).foregroundColor(K.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 180)
        .fixedSize(horizontal: false, vertical: true)
        .softBounce()
    }
}
