import KopfkapitalCore
import SwiftUI
import UIKit

// Eine Lektion: Aufgabe, Ziffernblock oder Antwortknöpfe, Rückmeldung mit Lösungsweg. Auch Blitzrunde und Einstufungstest.

struct LessonView: View {
    @EnvironmentObject var store: Store
    @State private var showQuit = false
    @State private var now = Date()
    @State private var flash: Flash?
    @State private var showWay = false

    struct Flash: Equatable {
        let id = UUID()
        let text: String
        let good: Bool
    }

    private let ticker = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    var body: some View {
        if let l = store.lesson {
            content(l)
        } else {
            K.bg
        }
    }

    @ViewBuilder
    private func content(_ l: LessonSession) -> some View {
        let q = l.question
        let blitz = l.kind == .blitz
        VStack(spacing: 0) {
            header(l)
            ScrollView {
                QuestionBody(l: l, onChoose: { choose($0) })
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                    .id(l.current.id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            }
            .softBounce()
            if l.phase == .feedback {
                FeedbackPanel(l: l, showWay: $showWay, onNext: { next() })
                    .transition(.move(edge: .bottom))
            } else {
                VStack(spacing: 8) {
                    if q.type == .input { Keypad(onKey: { key($0) }) }
                    if q.type == .input || !blitz {
                        Button(blitz ? "OK" : "Prüfen", action: submit)
                            .buttonStyle(ChunkyButtonStyle(color: K.ok, edge: K.ok2))
                            .disabled(!l.canSubmit)
                            .accessibilityHint(l.canSubmit ? "" : "Erst eine Antwort eingeben")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 8)
            }
        }
        .background(K.bg.ignoresSafeArea())
        .overlay(alignment: .bottomLeading) {
            // Nur im Vorführ-/Testmodus: Lösung für die automatischen Oberflächentests
            if Demo.scene != nil {
                Text(Demo.solution(q))
                    .font(.system(size: 2))
                    .opacity(0.02)
                    .accessibilityIdentifier("kk.solution")
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            if let f = flash {
                Text(f.text)
                    .font(rounded(26, .heavy))
                    .foregroundColor(f.good ? K.okInk : K.badInk)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(f.good ? K.okSoft : K.badSoft))
                    .padding(.top, 64)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                    .id(f.id)
                    .accessibilityHidden(true)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: l.phase == .feedback)
        .animation(.easeOut(duration: 0.2), value: flash)
        .onReceive(ticker) { t in
            guard blitz else { return }
            now = t
            if l.timeLeft(t) <= 0 && !showQuit && store.screen == .lesson { store.finishLesson() }
        }
        .alert("Lektion beenden?", isPresented: $showQuit) {
            Button("Beenden", role: .destructive) { store.quitLesson() }
            Button("Weiterlernen", role: .cancel) {}
        } message: {
            Text("Wenn du jetzt aufhörst, geht der Fortschritt dieser Lektion verloren.")
        }
    }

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
            if l.kind == .blitz {
                let left = l.timeLeft(now)
                Meter(value: left / LessonSession.blitzSeconds, color: left < 10 ? K.bad : K.gold, height: 16)
                    .animation(.linear(duration: 0.2), value: left)
                    .accessibilityElement()
                    .accessibilityLabel("Restzeit")
                    .accessibilityValue("\(Int(left.rounded(.up))) Sekunden")
                HStack(spacing: 2) {
                    Image(systemName: "bolt.fill").foregroundColor(K.gold)
                    Text("\(l.score)").font(rounded(17)).foregroundColor(K.gold2)
                        .contentTransition(.numericText())
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Punkte: \(l.score)")
            } else {
                Meter(value: l.progress, color: K.ok, height: 16)
                    .accessibilityElement()
                    .accessibilityLabel("Fortschritt")
                    .accessibilityValue("\(Int((l.progress * 100).rounded())) Prozent")
                if l.combo >= 3 {
                    HStack(spacing: 2) {
                        Image(systemName: "bolt.fill").foregroundColor(K.gold)
                        Text("\(l.combo)").font(rounded(17)).foregroundColor(K.gold2)
                    }
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(l.combo) richtig in Folge")
                }
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 4)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: l.combo >= 3)
    }

    // MARK: Aktionen

    private func key(_ k: String) {
        Haptics.tap()
        store.lesson?.key(k)
    }

    private func choose(_ p: LessonSession.Pick) {
        guard let l = store.lesson, l.phase == .ask else { return }
        store.lesson?.choose(p)
        if l.kind == .blitz {
            submit()
        } else {
            SoundPlayer.shared.play(.tap)
            Haptics.tap()
        }
    }

    private func submit() {
        guard let out = store.lesson?.submit() else { return }
        switch out {
        case let .feedback(ok):
            showWay = !ok
            if ok {
                let c = store.lesson?.combo ?? 0
                SoundPlayer.shared.play(c >= 3 && c % 3 == 0 ? .combo : .ok)
                Haptics.success()
            } else {
                SoundPlayer.shared.play(.bad)
                Haptics.error()
            }
        case let .blitz(ok, text):
            SoundPlayer.shared.play(ok ? .ok : .bad)
            if ok { Haptics.tap() } else { Haptics.error() }
            let f = Flash(text: text, good: ok)
            flash = f
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
                if flash == f { flash = nil }
            }
        }
    }

    private func next() {
        guard store.lesson != nil else { return }
        if store.lesson?.next() == true {
            store.finishLesson()
        }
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

// MARK: Aufgabe

private struct QuestionBody: View {
    let l: LessonSession
    let onChoose: (LessonSession.Pick) -> Void

    var body: some View {
        let q = l.question
        let big = q.expr || (q.story.isEmpty && q.prompt.count <= 30)
        let fb = l.phase == .feedback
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
                    Taler(mood: fb ? (l.ok == true ? .cheer : .sad) : .think, size: 64)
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
        p.move(to: CGPoint(x: r.minX, y: 20))
        p.addLine(to: CGPoint(x: r.minX - 8, y: 27))
        p.addLine(to: CGPoint(x: r.minX, y: 34))
        return p
    }
}

private struct AnswerBox: View {
    let l: LessonSession

    var body: some View {
        let q = l.question
        let state: Bool? = l.phase == .feedback ? l.ok : nil
        let color: Color = state == true ? K.okInk : state == false ? K.badInk : K.ink
        let border: Color = state == true ? K.ok : state == false ? K.bad : K.line
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if q.expr { Text("=").foregroundColor(K.ink3) }
            if l.input.isEmpty {
                Text("?").foregroundColor(K.ink3.opacity(0.5))
            } else {
                Text(fmtTyping(l.input))
                    .foregroundColor(color)
                    .strikethrough(state == false, color: color)
            }
            if !q.unit.isEmpty {
                Text(q.unit).font(rounded(20, .semibold)).foregroundColor(K.ink2)
            }
        }
        .font(rounded(36))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(.horizontal, 20)
        .frame(minWidth: 220, minHeight: 72)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(border, lineWidth: 2.5))
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Deine Antwort")
        .accessibilityValue(l.input.isEmpty ? "leer" : "\(fmtTyping(l.input)) \(q.unit)")
    }
}

/// Darstellung eines Antwortknopfs je nach Zustand
private struct OptionLook: ViewModifier {
    enum Look { case normal, picked, right, wrong }
    let look: Look
    var height: CGFloat = 62

    private var bg: Color {
        switch look {
        case .normal: return K.bg
        case .picked: return K.priSoft
        case .right: return K.okSoft
        case .wrong: return K.badSoft
        }
    }

    private var line: Color {
        switch look {
        case .normal: return K.line
        case .picked: return K.pri
        case .right: return K.ok
        case .wrong: return K.bad
        }
    }

    private var fg: Color {
        switch look {
        case .normal: return K.ink
        case .picked: return K.pri
        case .right: return K.okInk
        case .wrong: return K.badInk
        }
    }

    func body(content: Content) -> some View {
        content
            .font(rounded(19))
            .foregroundColor(fg)
            .multilineTextAlignment(.center)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(bg)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(line).offset(y: 3))
            )
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(line, lineWidth: 2))
            .padding(.bottom, 3)
    }
}

private func look(_ l: LessonSession, _ p: LessonSession.Pick, correct: Bool) -> OptionLook.Look {
    if l.phase == .feedback {
        if correct { return .right }
        if l.pick == p { return .wrong }
        return .normal
    }
    return l.pick == p ? .picked : .normal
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
                let p = LessonSession.Pick.index(i)
                let lk = look(l, p, correct: i == q.correctIndex)
                Button { onChoose(p) } label: {
                    Text(opts[i]).modifier(OptionLook(look: lk))
                }
                .buttonStyle(PressableStyle())
                .disabled(l.phase == .feedback)
                .accessibilityAddTraits(l.pick == p ? .isSelected : [])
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
                let p = LessonSession.Pick.bool(v)
                let lk = look(l, p, correct: v == q.correctBool)
                Button { onChoose(p) } label: {
                    Label(v ? "Stimmt" : "Stimmt nicht", systemImage: v ? "checkmark" : "xmark")
                        .modifier(OptionLook(look: lk, height: 72))
                }
                .buttonStyle(PressableStyle())
                .disabled(l.phase == .feedback)
                .accessibilityAddTraits(l.pick == p ? .isSelected : [])
            }
        }
        .padding(.top, 4)
    }
}

// MARK: Ziffernblock

private struct Keypad: View {
    let onKey: (String) -> Void
    private let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ",", "0", "del"]

    var body: some View {
        GeometryReader { g in
            let h = max(44, min(58, (g.size.height - 3 * 8) / 4))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(keys, id: \.self) { k in
                    Button { onKey(k) } label: {
                        Group {
                            if k == "del" {
                                Image(systemName: "delete.left").font(.system(size: 22, weight: .semibold))
                            } else {
                                Text(k).font(rounded(26, .semibold))
                            }
                        }
                        .foregroundColor(K.ink)
                        .frame(maxWidth: .infinity, minHeight: h, maxHeight: h)
                    }
                    .buttonStyle(KeyStyle())
                    .accessibilityLabel(k == "del" ? "Löschen" : k == "," ? "Komma" : k)
                }
            }
        }
        .frame(height: keypadHeight)
    }

    private var keypadHeight: CGFloat {
        // Kleine iPhones (SE): etwas flacher, damit die Aufgabe sichtbar bleibt
        // 4 Reihen à 46 bzw. 54 pt plus 3 Abstände à 8 pt
        let small: CGFloat = 208
        let normal: CGFloat = 240
        return UIScreen.main.bounds.height < 700 ? small : normal
    }
}

private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let p = configuration.isPressed
        configuration.label
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p ? K.bg3 : K.bg2))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(K.line, lineWidth: 1.5))
            .scaleEffect(p ? 0.96 : 1)
            .animation(.easeOut(duration: 0.06), value: p)
    }
}

// MARK: Rückmeldung

private struct FeedbackPanel: View {
    let l: LessonSession
    @Binding var showWay: Bool
    let onNext: () -> Void

    var body: some View {
        let q = l.question
        let ok = l.ok == true
        let sub = l.feedbackSub
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: ok ? "checkmark" : "xmark")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(ok ? K.ok : K.bad))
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
                DisclosureGroup(isExpanded: $showWay) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(q.steps.enumerated()), id: \.offset) { i, s in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("\(i + 1).").font(rounded(15)).foregroundColor(K.ink3)
                                    Text(s).font(.system(size: 16)).foregroundColor(K.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                    }
                    .frame(maxHeight: 180)
                } label: {
                    Text("Lösungsweg").font(rounded(16)).foregroundColor(K.ink2)
                }
                .tint(K.ink2)
            }
            Button(ok ? "Weiter" : "Verstanden", action: onNext)
                .buttonStyle(ChunkyButtonStyle(color: ok ? K.ok : K.bad, edge: ok ? K.ok2 : K.bad2))
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .background((ok ? K.okSoft : K.badSoft).ignoresSafeArea(edges: .bottom))
        .onAppear {
            if !ok { showWay = true } // Bei Fehlern den Lösungsweg gleich zeigen
            UIAccessibility.post(notification: .announcement, argument: ok ? "Richtig" : "Nicht ganz. \(sub)")
        }
    }
}
