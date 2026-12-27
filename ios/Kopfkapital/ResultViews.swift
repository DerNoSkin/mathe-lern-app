import KopfkapitalCore
import SwiftUI
import UIKit

// Bildschirme nach einer Lektion: Ergebnis, Lernserie, Tagesziel, Tagesaufgaben, neuer Erfolg.
// Jeder Bildschirm hat einen kurzen eigenen Auftritt; „Weiter“/„Super“ sind sofort antippbar.

struct ResultFlowView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // ZStack: Beim Wechsel liegen alter und neuer Bildschirm übereinander
        ZStack {
            Group {
                switch store.flow.first {
                case let .result(r)?: ResultScreen(r: r)
                case .streak?: StreakScreen()
                case .goal?: GoalScreen()
                case .quests?: QuestsScreen()
                case let .achievement(a)?: AchievementScreen(a: a)
                case nil: K.bg
                }
            }
            .id(store.flowStep)
            .transition(screenTransition)
        }
        .animation(Motion.pick(Motion.smooth, reduceMotion), value: store.flowStep)
    }

    /// Umblättern wie bei allen Vollbildern (`OverlayHost`). Der alte Bildschirm ist dabei sofort nicht mehr antippbar
    /// (sonst gäbe es kurz zwei „Weiter“-Knöpfe).
    private var screenTransition: AnyTransition {
        if reduceMotion {
            return .asymmetric(insertion: .opacity, removal: AnyTransition.opacity.combined(with: .resultLeaving))
        }
        let insertion = AnyTransition.move(edge: .trailing).combined(with: .opacity)
        let removal = AnyTransition.move(edge: .leading).combined(with: .opacity).combined(with: .resultLeaving)
        return .asymmetric(insertion: insertion, removal: removal)
    }
}

/// Gemeinsamer Rahmen: Inhalt mittig, Knopf unten (sofort antippbar, reagiert nur auf den ersten Tipp).
/// Den Auftritt machen die Bildschirme selbst: großes Bild, dann gestaffelt der Text (`.entrance`).
private struct ResultFrame<Content: View>: View {
    var button = tr("Weiter")
    var gold = false
    /// So lange nach dem Erscheinen wirkt der Knopf noch nicht (siehe `next`)
    var pause: TimeInterval = 0.3
    /// Falsch gelöste Aufgaben zum Nachlesen
    var missed: [LessonSession.Missed] = []
    let onNext: () -> Void
    @ViewBuilder var content: Content
    @State private var tapped = false
    @State private var reading = false
    /// Seit wann der Bildschirm da ist (Laufzeit des iPhones, unabhängig von der Uhrzeit)
    @State private var since = ProcessInfo.processInfo.systemUptime

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 14) { content }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.top, 40)
                    .padding(.bottom, 16)
            }
            if !missed.isEmpty {
                Button { reading = true } label: {
                    Label(tr("\(missed.count) Fehler ansehen"), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(GhostButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }
            Button(button, action: { next() })
                .buttonStyle(gold ? ChunkyButtonStyle(color: K.gold, edge: K.gold2, fg: Color(hex: "#3d2a00")) : ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .background(K.bg.ignoresSafeArea())
        .sheet(isPresented: $reading) { MissedSheet(list: missed) }
        .onAppear {
            if Demo.scene == "missed" { reading = true }
            // VoiceOver: neuer Bildschirm im selben Vollbild
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }

    /// Der Knopf liegt auf jedem Bildschirm an derselben Stelle: Der zweite Tipp eines Doppeltipps würde den nächsten
    /// überspringen, während er noch hereinkommt. Im Vorführmodus wirkt er sofort: Klicktests tippen einmal, das aber
    /// manchmal schneller als ein Mensch.
    private func next() {
        guard !tapped, Demo.still || ProcessInfo.processInfo.systemUptime - since > pause else { return }
        tapped = true
        onNext()
    }
}

/// Alle falsch gelösten Aufgaben mit Lösungsweg – in der Blitzrunde und der Probeprüfung sieht man sie sonst nie
private struct MissedSheet: View {
    let list: [LessonSession.Missed]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(list) { MissedCard(m: $0) }
                }
                .padding(16)
            }
            .background(K.sheet.ignoresSafeArea())
            .navigationTitle(tr("\(list.count) Fehler zum Nachlesen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(tr("Fertig")) { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

private struct MissedCard: View {
    let m: LessonSession.Missed

    var body: some View {
        let q = m.q
        VStack(alignment: .leading, spacing: 8) {
            Text("\(tr(Curriculum.skill(q.skill).title)) · \(tr(q.label))").font(rounded(13, .semibold)).foregroundColor(K.ink3)
            if !q.story.isEmpty { Text(tr(q.story)).font(.system(size: 16)).foregroundColor(K.ink2) }
            Text(tr(q.prompt)).font(rounded(20)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
            if let claim = q.claim { Text(tr(claim)).font(rounded(17)).foregroundColor(K.ink) }
            line("xmark", tr("Deine Antwort:"), tr(m.given), K.badInk)
            line("checkmark", tr("Richtig:"), tr(q.answerText), K.okInk)
            if !q.steps.isEmpty {
                Divider().padding(.vertical, 2)
                StepList(steps: q.steps)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
    }

    private func line(_ icon: String, _ label: String, _ value: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon).font(.system(size: 13, weight: .heavy)).accessibilityHidden(true)
            Text("\(label) \(Text(value).font(rounded(16, .heavy)))").font(.system(size: 16))
        }
        .foregroundColor(color)
    }
}

// MARK: Ergebnis

struct ResultScreen: View {
    @EnvironmentObject var store: Store
    let r: LessonSession.Result
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var go = false

    var body: some View {
        let t = texts
        let on = go || reduceMotion
        let happy = t.mood == .cheer || t.mood == .happy
        let hop: CGFloat = happy && !reduceMotion ? 15 : 0
        let phase: CGFloat = go ? 1 : 0
        let talerScale: CGFloat = on ? 1 : 0.6
        let badgeScale: CGFloat = on ? 1 : 0.6
        // Blitzrunde und Probeprüfung enden mitten im Tippen, und „Weiter“ liegt genau dort, wo eben noch getippt wurde: länger warten,
        // sonst ist das Ergebnis weg, bevor man es gesehen hat
        ResultFrame(pause: r.kind == .blitz || r.kind == .exam ? 1 : 0.3, missed: r.missed, onNext: { store.nextFlow() }) {
            // Auftritt: Taler wächst herein und macht einen Freudensprung, darunter folgen Text und Kacheln
            Taler(mood: t.mood, size: 150)
                .modifier(ResultHop(amount: hop, animatableData: phase))
                .animation(Motion.keyframes(0.45).delay(0.45), value: go)
                .scaleEffect(talerScale)
                .opacity(go ? 1 : 0)
                .animation(Motion.pick(Motion.reveal, reduceMotion), value: go)
            Text(t.title)
                .font(rounded(30))
                .foregroundColor(K.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .entrance(go, index: 1)
            Text(t.sub)
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .entrance(go, index: 2)
            if r.perfect {
                Label(tr("Fehlerfrei: +5 Bonus-XP"), systemImage: "star.fill")
                    .font(rounded(14))
                    .foregroundColor(K.goldInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(K.goldSoft))
                    .scaleEffect(badgeScale)
                    .opacity(go ? 1 : 0)
                    .animation(Motion.pick(Motion.bouncy, reduceMotion).delay(0.4), value: go)
            }
            if r.tips > 0 {
                Text(tr("Alles richtig, davon \(plural(r.tips, "Aufgabe", "Aufgaben")) mit Tipp. Ohne Tipp gibt es 5 XP mehr."))
                    .font(.system(size: 17))
                    .foregroundColor(K.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .entrance(go, index: 2)
            }
            if let q = r.quests.first {
                Label(r.quests.count > 1 ? tr("\(r.quests.count) Tagesaufgaben geschafft") : tr("Tagesaufgabe geschafft: %a", store.state.text(q)),
                      systemImage: "checkmark.circle.fill")
                    .font(rounded(14))
                    .foregroundColor(K.okInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(K.okSoft))
                    .scaleEffect(badgeScale)
                    .opacity(go ? 1 : 0)
                    .animation(Motion.pick(Motion.bouncy, reduceMotion).delay(0.55), value: go)
            }
            HStack(spacing: 10) {
                ResultTile(label: "XP", spoken: "+\(r.xp)", gold: true, index: 0, go: go) {
                    HStack(spacing: 4) {
                        Coin(size: 20)
                        count(Double(r.xp), .plus, 0)
                    }
                }
                if r.kind == .blitz || r.kind == .exam {
                    let points = r.kind == .exam ? r.accuracy : r.score
                    ResultTile(label: tr("Punkte"), spoken: "\(points)", index: 1, go: go) {
                        count(Double(points), .plain, 1)
                    }
                } else {
                    ResultTile(label: tr("Treffer"), spoken: tr("\(r.accuracy) Prozent"), index: 1, go: go) {
                        count(Double(r.accuracy), .percent, 1)
                    }
                }
                ResultTile(label: tr("Zeit"), spoken: mmss(Double(r.ms)), index: 2, go: go) {
                    count(Double(r.ms), .time, 2)
                }
            }
            .padding(.top, 10)
        }
        .overlay(alignment: .top) {
            // Konfetti läuft gut 2 s – nicht bei „Bewegung reduzieren“ und nicht im Vorführmodus
            // (XCUITest wartet vor jeder Aktion, bis die App zur Ruhe kommt)
            if r.perfect && !reduceMotion && !Demo.still { ResultConfetti() }
        }
        .onAppear {
            let failed = (r.kind == .jump && r.failed) || (r.kind == .exam && !ExamGrade(points: r.accuracy).passed)
            SoundPlayer.shared.play(failed ? .tap : .done)
            if failed { Haptics.bump() } else { Haptics.success() }
            go = true
        }
    }

    /// Hochzählender Wert in einer Kachel
    private func count(_ target: Double, _ style: ResultCount.Style, _ index: Int) -> some View {
        let delay: Double = 0.35 + 0.1 * Double(index)
        let anim: Animation? = reduceMotion ? nil : Motion.grow.delay(delay)
        let value: Double = go || reduceMotion ? target : 0
        return ResultCount(value: value, style: style)
            .animation(anim, value: go)
    }

    private var texts: (title: String, sub: String, mood: Taler.Mood) {
        let name = tr(r.skill.map { Curriculum.skill($0).title } ?? "")
        let L = Curriculum.levels
        switch r.kind {
        case .skill:
            return (tr("Lektion geschafft!"),
                    r.lv >= L ? tr("„%a“ ist gemeistert – die nächste Lektion ist frei.", name) : tr("„%a“: Stufe \(r.lv) von \(L) geschafft.", name), .cheer)
        case .review:
            let u = r.unit ?? 0
            return (tr("Tresor geknackt!"),
                    u < Curriculum.units.count - 1
                        ? tr("Einheit \(u + 1) ist abgeschlossen. Weiter geht’s mit „%a“.", tr(Curriculum.units[u + 1].title))
                        : tr("Du hast den letzten Tresor geknackt!"), .cheer)
        case .train:
            return (tr("Training beendet!"), tr("Regelmäßiges Wiederholen hält dein Kopfkapital frisch."), .cheer)
        case .mistakes:
            return mistakeTexts(fixed: r.fixed, open: store.state.openMistakes)
        case .custom:
            let what = r.topics == 1 ? tr("\(plural(r.slots, "Aufgabe", "Aufgaben")) aus einem Thema")
                : tr("\(plural(r.slots, "Aufgabe", "Aufgaben")) aus \(r.topics) Themen")
            return (tr("Eigenes Training geschafft!"),
                    r.fixed > 0 ? tr("%a, dabei \(plural(r.fixed, "offenen Fehler", "offene Fehler")) erledigt.", what)
                        : tr("%a. Im Tab „Training“ startest du es mit einem Tipp noch einmal.", what), .cheer)
        case .practice:
            return (tr("Gut geübt!"), tr("„%a“ sitzt immer besser.", name), .cheer)
        case .blitz:
            return (tr("Zeit um!"),
                    r.record ? tr("Neuer Rekord: \(plural(r.score, "Punkt", "Punkte"))!")
                        : tr("\(plural(r.score, "Punkt", "Punkte")) – dein Rekord liegt bei \(r.blitzBest)."), r.score > 0 ? .cheer : .happy)
        case .exam:
            let g = ExamGrade(points: r.accuracy)
            guard g.passed else {
                return (tr("Note \(g.n): %a", g.text),
                        tr("\(r.accuracy) von 100 Punkten nach dem IHK\u{2011}Schlüssel. Ab 50 ist bestanden – schau dir deine Fehler an und versuch es noch einmal."), .think)
            }
            let best = r.record ? tr("Das ist dein bestes Ergebnis!") : tr("Dein bestes Ergebnis: \(r.examBest) Punkte.")
            return (tr("Note \(g.n): %a!", g.text), tr("\(r.accuracy) von 100 Punkten nach dem IHK\u{2011}Schlüssel – bestanden. %a", best), .cheer)
        case .jump:
            if r.failed {
                return (tr("Knapp daneben"),
                        tr("Mehr als 2 Fehler – kein Problem. Arbeite dich Schritt für Schritt vor oder versuch den Test später noch einmal."), .think)
            }
            return (tr("Test bestanden!"), tr("Alles vor „%a“ ist jetzt freigeschaltet.", tr(Curriculum.units[r.target ?? 0].title)), .cheer)
        }
    }

    /// Fehler-Training: Was sitzt jetzt, was ist noch offen?
    private func mistakeTexts(fixed: Int, open: Int) -> (title: String, sub: String, mood: Taler.Mood) {
        if open == 0 {
            return (tr("Alle Fehler erledigt!"),
                    fixed > 0 ? tr("\(plural(fixed, "Aufgabe sitzt", "Aufgaben sitzen")) jetzt, nichts ist mehr offen.") : tr("Nichts ist mehr offen."), .cheer)
        }
        if fixed == 0 {
            return (tr("Fehler wiederholt!"), tr("\(plural(open, "Aufgabe ist", "Aufgaben sind")) noch offen. Mit jeder Wiederholung wird es leichter."), .happy)
        }
        return (tr("Fehler wiederholt!"), tr("\(plural(fixed, "Aufgabe sitzt", "Aufgaben sitzen")) jetzt, \(plural(open, "ist", "sind")) noch offen."), .cheer)
    }
}

/// Kachel mit Wert; erscheint gestaffelt. VoiceOver hört gleich den Endwert, nicht das Hochzählen.
private struct ResultTile<V: View>: View {
    let label: String
    let spoken: String
    var gold = false
    let index: Int
    let go: Bool
    @ViewBuilder var value: V

    var body: some View {
        VStack(spacing: 6) {
            Text(label.uppercased())
                .font(rounded(12, .heavy))
                .foregroundColor(gold ? K.goldInk : K.ink3)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            value
                .font(rounded(22, .heavy))
                .foregroundColor(gold ? K.goldInk : K.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(gold ? K.goldSoft : K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(gold ? K.gold : K.line, lineWidth: 2))
        // Titel und Untertitel sind 1 und 2, danach die Kacheln
        .entrance(go, index: 3 + index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spoken)
    }
}

/// Zahl, die beim Animieren hochzählt (XP, Treffer, Zeit, Punkte)
private struct ResultCount: View, Animatable {
    enum Style { case plus, percent, time, plain }

    var value: Double
    let style: Style

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(text).monospacedDigit()
    }

    private var text: String {
        let n = Int(value.rounded())
        switch style {
        case .plus: return "+\(n)"
        case .percent: return tr("\(n)\(NB)%")
        case .time: return mmss(value)
        case .plain: return "\(n)"
        }
    }
}

// MARK: Konfetti

/// Konfetti bei fehlerfreier Lektion: startet zum Freudensprung, dauert 2 Sekunden, danach verschwindet die Zeitleiste ganz.
/// Höchstens 60 Bilder je Sekunde (nicht 120), im Stromsparmodus nur ein Drittel der Teilchen.
private struct ResultConfetti: View {
    @ObservedObject private var energy = Energy.shared
    @State private var start = Date()
    @State private var done = false
    private static let wait: Double = 0.35

    var body: some View {
        if !done {
            let count = energy.saving ? 14 : ResultConfettiPainter.most
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { ctx in
                let t: Double = ctx.date.timeIntervalSince(start) - Self.wait
                Canvas { gc, size in
                    ResultConfettiPainter.draw(&gc, size: size, t: t, count: count)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                start = Date()
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.wait + ResultConfettiPainter.duration) { done = true }
            }
        }
    }
}

private struct ResultConfettiBit {
    let dx: Double
    let vx: Double
    let vy: Double
    let spin: Double
    let flip: Double
    let phase: Double
    let w: Double
    let h: Double
    let color: Int
    let delay: Double
}

private enum ResultConfettiPainter {
    static let duration: Double = 2.0
    private static let colors: [Color] = ["#f5b400", "#1f5cff", "#0e9f6e", "#e5484d", "#ff7a1a", "#8b5cf6", "#38bdf8"].map { Color(hex: $0) }
    static let most = 40
    /// Teilchen, immer gleich verteilt (fester Startwert)
    private static let bits: [ResultConfettiBit] = makeBits(most)

    static func draw(_ gc: inout GraphicsContext, size: CGSize, t: Double, count: Int) {
        guard t >= 0, t < duration else { return }
        let fade: Double = t > duration - 0.5 ? max(0, (duration - t) / 0.5) : 1
        let ox = Double(size.width) / 2
        let oy = Double(size.height) * 0.2
        let fall: Double = 520
        // Ein Pfad je Farbe: 7 Füllungen je Bild statt einer je Teilchen
        var paths = [Path](repeating: Path(), count: colors.count)
        for b in bits.prefix(count) {
            let lt: Double = t - b.delay
            if lt <= 0 { continue }
            // Luftwiderstand: erst schnell nach außen, dann langsam nach unten trudeln
            let ease: Double = (1 - exp(-2 * lt)) / 2
            let x: Double = ox + b.dx + b.vx * ease
            let y: Double = oy + (b.vy - fall) * ease + fall * lt
            if y > Double(size.height) + 20 { continue }
            let turn: Double = abs(cos(b.flip * lt + b.phase))
            let w: Double = b.w * max(0.2, turn)
            let rect = CGRect(x: -w / 2, y: -b.h / 2, width: w, height: b.h)
            let m = CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y)).rotated(by: CGFloat(b.spin * lt))
            paths[b.color].addPath(Path(roundedRect: rect, cornerRadius: 1.5), transform: m)
        }
        gc.opacity = fade
        for (i, path) in paths.enumerated() where !path.isEmpty {
            gc.fill(path, with: .color(colors[i]))
        }
    }

    private static func makeBits(_ n: Int) -> [ResultConfettiBit] {
        var seed: UInt64 = 0x2545_F491_4F6C_DD1D
        func rnd() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 11) / 9_007_199_254_740_992
        }
        var out: [ResultConfettiBit] = []
        for _ in 0 ..< n {
            let side: Double = rnd() < 0.5 ? -1 : 1
            let dx: Double = (rnd() - 0.5) * 60
            let vx: Double = side * (80 + rnd() * 520)
            let vy: Double = -(380 + rnd() * 560)
            let spin: Double = (rnd() - 0.5) * 14
            let flip: Double = 6 + rnd() * 10
            let phase: Double = rnd() * 6.28
            let w: Double = 7 + rnd() * 5
            let h: Double = 4 + rnd() * 3
            let color: Int = Int(rnd() * 7) % 7
            let delay: Double = rnd() * 0.18
            out.append(ResultConfettiBit(dx: dx, vx: vx, vy: vy, spin: spin, flip: flip, phase: phase, w: w, h: h, color: color, delay: delay))
        }
        return out
    }
}

// MARK: Lernserie

private extension AppState {
    /// Tag der gerade beendeten Lektion (`finish` setzt `updatedAt`). Nicht „heute“: Geht es erst nach Mitternacht weiter,
    /// stünde sonst „0 XP“ beim Tagesziel, und in der Woche fehlte der Haken.
    var lessonDay: String { Day.str(Date(timeIntervalSince1970: Double(updatedAt) / 1000)) }
}

struct StreakScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    var body: some View {
        let s = store.state
        let t = s.lessonDay
        let info = s.streakInfo(t)
        let st = info.run
        let wd = (Day.weekday(t) + 6) % 7 // Montag = 0
        let days = (0 ..< 7).map { Day.add(t, $0 - wd) }
        let on = lit || reduceMotion
        // Die Zahl rollt vom alten auf den neuen Stand
        let shown = on ? st : max(0, st - 1)
        let phase: CGFloat = lit && !reduceMotion ? 1 : 0
        let flameScale: CGFloat = on ? 1 : 0.6
        let badgeScale: CGFloat = on ? 1 : 0.6
        let roll: Animation? = reduceMotion ? nil : Motion.smooth.delay(0.5)
        ResultFrame(onNext: { store.nextFlow() }) {
            VStack(spacing: -22) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 110))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: "#ffb340"), K.flame], startPoint: .top, endPoint: .bottom))
                    .modifier(ResultFlicker(animatableData: phase))
                    .animation(Motion.keyframes(0.9).delay(0.45), value: lit)
                    .scaleEffect(flameScale, anchor: .bottom)
                    .opacity(lit ? 1 : 0)
                    .animation(Motion.pick(Motion.reveal, reduceMotion), value: lit)
                Text("\(shown)")
                    .font(rounded(30, .heavy))
                    .foregroundColor(K.flame)
                    .contentTransition(.numericText())
                    .animation(roll, value: lit)
                    .padding(.horizontal, 16)
                    .frame(minWidth: 58, minHeight: 50)
                    .background(Capsule().fill(K.bg))
                    .overlay(Capsule().stroke(K.flame, lineWidth: 4))
                    .scaleEffect(badgeScale)
                    .opacity(lit ? 1 : 0)
                    .animation(Motion.pick(Motion.reveal, reduceMotion).delay(0.1), value: lit)
            }
            .frame(height: 170)
            .accessibilityHidden(true)
            Text(st == 1 ? tr("Serie gestartet!") : tr("\(fmt(Double(st))) Tage in Folge!"))
                .font(rounded(30))
                .foregroundColor(K.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .entrance(lit, index: 1)
            Text(message(info, t))
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .entrance(lit, index: 2)
            // Woche: Die früheren Tage stehen schon da, nur der heutige kommt dazu (zusammen mit der neuen Zahl)
            HStack(spacing: 6) {
                ForEach(days.indices, id: \.self) { i in
                    let d = days[i]
                    let learned = (s.days[d]?.xp ?? 0) > 0
                    // Verpasst, aber vom Serienschutz überbrückt
                    let safe = !learned && info.saved.contains(d)
                    let filled = learned && (on || d != t)
                    let check: CGFloat = filled ? 1 : 0.4
                    let dot: CGFloat = learned && !filled ? 0.85 : 1
                    let status: String = learned ? tr("gelernt") : safe ? tr("Serienschutz") : tr("nicht gelernt")
                    VStack(spacing: 6) {
                        Text(Day.name(d))
                            .font(rounded(13, d == t ? .heavy : .semibold))
                            .foregroundColor(d == t ? K.flame : K.ink3)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        ZStack {
                            Circle().fill(filled ? K.flame : safe ? K.pri : K.bg3)
                            if safe {
                                Image(systemName: "shield.fill").font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                            }
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundColor(.white)
                                .scaleEffect(check)
                                .opacity(filled ? 1 : 0)
                        }
                        .frame(width: 34, height: 34)
                        .scaleEffect(dot)
                        .animation(Motion.pick(Motion.bouncy, reduceMotion).delay(0.5), value: lit)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Day.name(d)): \(status)")
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
            .padding(.top, 10)
            .entrance(lit, index: 3)
        }
        .onAppear {
            SoundPlayer.shared.play(.combo)
            Haptics.success()
            lit = true
        }
    }

    private func message(_ i: StreakInfo, _ today: String) -> String {
        if i.earned { return tr("Du hast dir einen Serienschutz verdient: Verpasst du einmal einen Tag, bleibt deine Serie trotzdem bestehen.") }
        if i.saved.contains(Day.add(today, -1)) { return tr("Schön, dass du wieder da bist! Dein Serienschutz hat deine Serie gerettet.") }
        return i.run == 1 ? tr("Lerne morgen wieder, damit deine Serie wächst.") : tr("Stark! Komm morgen wieder, um deine Serie zu verlängern.")
    }
}

// MARK: Tagesziel

struct GoalScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var go = false

    var body: some View {
        let g = store.state.settings.goal
        let x = store.state.todayXP(store.state.lessonDay)
        let fill: CGFloat = go || reduceMotion ? 1 : 0
        // Kurzer Jubel, sobald der Ring voll ist: Funken und ein Freudensprung
        let cheer: CGFloat = go && !reduceMotion ? 1 : 0
        let fillAnimation: Animation? = reduceMotion ? nil : Motion.draw.delay(0.2)
        ResultFrame(gold: true, onNext: { store.nextFlow() }) {
            ZStack {
                Circle().stroke(K.bg3, lineWidth: 14)
                Circle()
                    .trim(from: 0, to: fill)
                    .stroke(K.gold, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(fillAnimation, value: go)
                ResultBurst(progress: cheer)
                    .fill(K.gold)
                    .animation(Motion.keyframes(0.6).delay(0.95), value: go)
                Taler(mood: .cheer, size: 112)
                    .modifier(ResultHop(amount: 11, animatableData: cheer))
                    .animation(Motion.keyframes(0.45).delay(0.95), value: go)
            }
            .frame(width: 176, height: 176)
            .entrance(go)
            .accessibilityHidden(true)
            Text(tr("Tagesziel erreicht!"))
                .font(rounded(30))
                .foregroundColor(K.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .entrance(go, index: 1)
            Text(tr("Du hast heute \(fmt(Double(x))) XP gesammelt. So wächst dein Kopfkapital Tag für Tag."))
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
                .entrance(go, index: 2)
            HStack(spacing: 6) {
                Coin(size: 20)
                Text(tr("\(fmt(Double(x))) / \(g) XP")).font(rounded(17)).foregroundColor(K.goldInk)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Capsule().fill(K.goldSoft))
            .entrance(go, index: 3)
            .accessibilityElement(children: .combine)
        }
        .onAppear {
            SoundPlayer.shared.play(.goal)
            Haptics.success()
            go = true
        }
    }
}

// MARK: Tagesaufgaben

/// Alle drei Tagesaufgaben geschafft: Der Ring schließt sich in drei Teilen, einer je Aufgabe
struct QuestsScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var go = false

    var body: some View {
        let s = store.state
        let n = s.questDays
        // Kurzer Jubel, sobald der Ring voll ist
        let cheer: CGFloat = go && !reduceMotion ? 1 : 0
        ResultFrame(gold: true, onNext: { store.nextFlow() }) {
            ZStack {
                ForEach(0 ..< 3, id: \.self) { i in part(i) }
                ResultBurst(progress: cheer)
                    .fill(K.gold)
                    .animation(Motion.keyframes(0.6).delay(1.1), value: go)
                Taler(mood: .cheer, size: 112)
                    .modifier(ResultHop(amount: 11, animatableData: cheer))
                    .animation(Motion.keyframes(0.45).delay(1.1), value: go)
            }
            .frame(width: 176, height: 176)
            .entrance(go)
            .accessibilityHidden(true)
            Text(tr("Alles erledigt!"))
                .font(rounded(30))
                .foregroundColor(K.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .entrance(go, index: 1)
            Text(n > 1 ? tr("Alle drei Tagesaufgaben an einem Tag, schon zum \(fmt(Double(n))). Mal!") : tr("Alle drei Tagesaufgaben an einem Tag!"))
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .entrance(go, index: 2)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(s.quests(s.lessonDay)) { q in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 18, weight: .semibold)).foregroundColor(K.ok)
                        Text(s.text(q)).font(rounded(16, .semibold)).foregroundColor(K.ink)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
            .entrance(go, index: 3)
        }
        .onAppear {
            SoundPlayer.shared.play(.goal)
            Haptics.success()
            go = true
        }
    }

    /// Ein Drittel des Rings: graue Bahn, darauf wächst das Gold
    private func part(_ i: Int) -> some View {
        let from: CGFloat = CGFloat(i) / 3 + 0.025
        let to: CGFloat = from + 1 / 3 - 0.05
        let end: CGFloat = go || reduceMotion ? to : from
        let style = StrokeStyle(lineWidth: 14, lineCap: .round)
        let grow: Animation? = reduceMotion ? nil : Motion.smooth.delay(0.2 + 0.3 * Double(i))
        return ZStack {
            Circle().trim(from: from, to: to).stroke(K.bg3, style: style)
            Circle().trim(from: from, to: end).stroke(K.gold, style: style).animation(grow, value: go)
        }
        .rotationEffect(.degrees(-90))
    }
}

// MARK: Erfolg

struct AchievementScreen: View {
    @EnvironmentObject var store: Store
    let a: Achievement
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var go = false

    var body: some View {
        let on = go || reduceMotion
        // Von der Kante her: Weiter gedreht sähe man das Abzeichen zuerst spiegelverkehrt
        let spin: Double = on ? 0 : 90
        let scale: CGFloat = on ? 1 : 0.6
        let burst: CGFloat = go && !reduceMotion ? 1 : 0
        ResultFrame(button: tr("Super"), gold: true, onNext: { store.nextFlow() }) {
            // Abzeichen dreht sich herein, dann springen Funken und ein Glanz huscht darüber
            ZStack {
                ResultBurst(progress: burst)
                    .fill(K.gold)
                    .animation(Motion.keyframes(0.6).delay(0.45), value: go)
                ZStack {
                    Circle().fill(K.goldSoft)
                    Circle().strokeBorder(K.gold, lineWidth: 6)
                    Image(systemName: sf(a.icon))
                        .font(.system(size: 64, weight: .bold))
                        .foregroundColor(K.gold2)
                    ResultShine(on: go && !reduceMotion)
                        .animation(Motion.draw.delay(0.5), value: go)
                }
                .clipShape(Circle())
                .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0))
                .scaleEffect(scale)
                .opacity(go ? 1 : 0)
                .animation(Motion.pick(Motion.reveal, reduceMotion), value: go)
            }
            .frame(width: 150, height: 150)
            .accessibilityHidden(true)
            Text(tr("Neuer Erfolg!"))
                .font(rounded(30))
                .foregroundColor(K.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .entrance(go, index: 1)
            (Text(a.title).bold() + Text(" – \(a.desc)"))
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
                .entrance(go, index: 2)
        }
        .onAppear {
            SoundPlayer.shared.play(.combo)
            Haptics.success()
            go = true
        }
    }
}

// MARK: Effekte

/// Ein Freudensprung, während `animatableData` von 0 auf 1 läuft: beginnt und endet in Ruhe, darum landet er weich
private struct ResultHop: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p: CGFloat = animatableData - animatableData.rounded(.down)
        let wave: CGFloat = 0.5 - 0.5 * cos(p * .pi * 2)
        let y: CGFloat = -amount * wave
        return ProjectionTransform(CGAffineTransform(translationX: 0, y: y))
    }
}

/// Flackern einer Flamme: kurzes Strecken und Wiegen um den Fußpunkt
private struct ResultFlicker: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p: CGFloat = animatableData - animatableData.rounded(.down)
        let fade: CGFloat = 1 - p
        let wave: CGFloat = sin(p * .pi * 6)
        let sway: CGFloat = sin(p * .pi * 4)
        let sy: CGFloat = 1 + 0.08 * wave * fade
        let sx: CGFloat = 1 - 0.04 * wave * fade
        let tilt: CGFloat = 0.06 * sway * fade
        let ax: CGFloat = size.width / 2
        let ay: CGFloat = size.height
        let t = CGAffineTransform(translationX: ax, y: ay).rotated(by: tilt).scaledBy(x: sx, y: sy).translatedBy(x: -ax, y: -ay)
        return ProjectionTransform(t)
    }
}

/// Funken, die einmal nach außen springen und dabei verschwinden (unsichtbar bei 0 und 1)
private struct ResultBurst: Shape {
    var progress: CGFloat
    private static let dots = 10

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard progress > 0, progress < 1 else { return p }
        let r0: CGFloat = min(rect.width, rect.height) / 2
        // Schnell hinaus, sanft auslaufen (der Taktgeber läuft gleichmäßig)
        let rest: CGFloat = 1 - progress
        let dist: CGFloat = r0 * (1.35 - 0.45 * rest * rest)
        let dot: CGFloat = 8 * sin(progress * .pi)
        for i in 0 ..< Self.dots {
            let a: CGFloat = CGFloat(i) / CGFloat(Self.dots) * 2 * .pi
            let x: CGFloat = rect.midX + cos(a) * dist
            let y: CGFloat = rect.midY + sin(a) * dist
            p.addEllipse(in: CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot))
        }
        return p
    }
}

/// Glanzstreifen, der einmal über das Abzeichen huscht
private struct ResultShine: View {
    let on: Bool

    var body: some View {
        GeometryReader { g in
            let w: CGFloat = g.size.width
            let x: CGFloat = on ? w * 1.1 : -w * 0.6
            LinearGradient(colors: [Color.white.opacity(0), Color.white.opacity(0.75), Color.white.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: w * 0.35, height: w * 1.6)
                .rotationEffect(.degrees(22))
                .offset(x: x, y: -w * 0.3)
        }
        .allowsHitTesting(false)
    }
}

/// Ausblendender Bildschirm: sofort nicht mehr antippbar und für VoiceOver (und Tests) weg
private struct ResultLeaving: ViewModifier {
    let gone: Bool

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!gone)
            .accessibilityHidden(gone)
    }
}

private extension AnyTransition {
    static var resultLeaving: AnyTransition {
        .modifier(active: ResultLeaving(gone: true), identity: ResultLeaving(gone: false))
    }
}
