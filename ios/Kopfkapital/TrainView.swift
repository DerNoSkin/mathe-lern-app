import KopfkapitalCore
import SwiftUI

// Training: oben, was sich heute lohnt (Tagestraining, offene Fehler, Schwächen), klein daneben Blitzrunde und Probeprüfung,
// darunter selbst gewählt: eigenes Training und einzelne Themen.

/// Alles, was der Tab zeigt, fertig gerechnet
private struct TrainData {
    /// Fertigkeit mit der Trefferquote der letzten Antworten in Prozent (nil: noch keine Antwort)
    struct Row: Identifiable {
        let id: String
        let acc: Int?
    }

    struct Section: Identifiable {
        /// Nummer der Einheit
        let id: Int
        /// Durchschnitt der Themen in Prozent (nil: noch keine Antwort)
        let acc: Int?
        let rows: [Row]
    }

    let blitzBest: Int
    /// Bestes Ergebnis der Probeprüfung (nil: noch zu wenige Themen begonnen)
    let examBest: Int?
    let openMistakes: Int
    let weak: [Row]
    /// Einheiten mit mindestens einer begonnenen Fertigkeit
    let sections: [Section]

    init(_ s: AppState) {
        blitzBest = s.blitzBest
        openMistakes = s.openMistakes
        let row = { (id: String) -> Row in Row(id: id, acc: s.skills[id]?.currentAcc.map { wholePercent($0) }) }
        // Dieselben Themen wie unter „Schwächen“ in der Statistik (nach den letzten Antworten)
        weak = s.weaknesses(3).map { row($0.id) }
        let started = Set(s.startedSkills)
        examBest = started.count >= LessonSession.examTopics ? s.examBest : nil
        sections = Curriculum.units.indices.compactMap { i -> Section? in
            let ids = Curriculum.units[i].skills.map(\.id).filter { started.contains($0) }
            guard !ids.isEmpty else { return nil }
            let accs = ids.compactMap { s.skills[$0]?.currentAcc }
            let acc: Int? = accs.isEmpty ? nil : wholePercent(accs.reduce(0, +) / Double(accs.count))
            return Section(id: i, acc: acc, rows: ids.map(row))
        }
    }
}

struct TrainView: View {
    @EnvironmentObject var store: Store
    @State private var memo = TabMemo<TrainData>()

    var body: some View {
        let d: TrainData? = memo.refresh(store, .train) { s, _ in TrainData(s) }
        TrainPage(rev: memo.rev, choice: store.customChoice, d: d, store: store)
            .equatable()
    }
}

/// Inhalt des Tabs: wird nur neu aufgebaut, wenn neu gerechnet wurde (nicht bei Hinweisen, Tab-Wechseln, Vollbild)
private struct TrainPage: View, Equatable {
    let rev: Int
    /// Gemerktes eigenes Training (noch nicht geprüft)
    let choice: TrainingChoice?
    let d: TrainData?
    let store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Karten sind eingeblendet (nur beim ersten Erscheinen des Tabs)
    @State private var appeared = false
    /// Aufgeklappte Einheiten unter „Gezielt üben“ (nil: noch nie angetippt)
    @State private var open: Set<Int>?
    /// Blatt „Eigenes Training“
    @State private var choosing = false
    /// Wird gestartet, sobald das Blatt ganz geschlossen ist (sonst kann das Vollbild nicht erscheinen)
    @State private var pending: TrainingChoice?

    nonisolated static func == (a: TrainPage, b: TrainPage) -> Bool { a.rev == b.rev && a.choice == b.choice }

    var body: some View {
        ScrollViewReader { proxy in
            page(proxy)
        }
        // Ein offenes Blatt stünde dem Schnellstart im Weg (wie im Lernpfad); die Auswahl bleibt erhalten
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { choosing = false }
        }
        .sheet(isPresented: $choosing, onDismiss: {
            guard let c = pending else { return }
            pending = nil
            store.startCustom(c)
        }) {
            CustomTrainingView(store: store) { c in
                pending = c
                choosing = false
            }
        }
    }

    private func page(_ proxy: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Training")).font(rounded(32)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                if let d {
                    if d.sections.isEmpty {
                        empty.entrance(appeared)
                    } else {
                        content(d, proxy)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(K.bg)
        .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
        .onAppear {
            appeared = true
            if Demo.scene == "custom" { choosing = true }
        }
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Taler(mood: .think, size: 120)
            Text(tr("Noch nichts zu trainieren")).font(rounded(22)).foregroundColor(K.ink)
            Text(tr("Schließe deine erste Lektion ab – dann kannst du hier gemischt wiederholen und dich in der Blitzrunde messen."))
                .font(.system(size: 16))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
            Button(tr("Zur ersten Lektion")) { store.tab = .learn }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.top, 6)
        }
        .padding(.top, 30)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func content(_ d: TrainData, _ proxy: ScrollViewProxy) -> some View {
        TrainCard(icon: "target", title: tr("Tagestraining"), text: tr("10 gemischte Aufgaben. Was dir schwerfällt, kommt öfter dran."),
                  tag: "+10 XP", color: K.pri, edge: K.pri2) { start { store.startDaily() } }
            .entrance(appeared, index: 0)
        // Offene Fehler ändern sich nur im Vollbild: Beim Zurückkehren ist die Kachel schon da oder schon weg,
        // ohne dass sichtbar etwas verrutscht. Violett wie Einheit 4 (weiße Schrift 7:1, im Abzeichen 4,6:1).
        if d.openMistakes > 0 {
            TrainCard(icon: "arrow.counterclockwise", title: tr("Fehler wiederholen"), text: tr("Neue Aufgaben derselben Art"),
                      tag: tr("\(d.openMistakes) offen"), color: K.unit(3), edge: K.unitEdge(3), size: .slim) { start { store.startMistakes() } }
                .entrance(appeared, index: 1)
        }
        HStack(spacing: 10) {
            TrainCard(icon: "bolt.fill", title: tr("Blitzrunde"), text: tr("60 Sekunden Tempo"),
                      tag: d.blitzBest > 0 ? tr("Rekord \(d.blitzBest)") : tr("Neu"),
                      color: K.gold, edge: K.gold2, fg: Color(hex: "#3d2a00"), size: d.examBest == nil ? .slim : .half) { start { store.startBlitz() } }
            if let best = d.examBest {
                TrainCard(icon: "graduationcap.fill", title: tr("Probeprüfung"), text: tr("20 Aufgaben mit Note"),
                          tag: best > 0 ? tr("Rekord \(best)") : tr("Neu"),
                          color: K.unit(1), edge: K.unitEdge(1), size: .half) { start { store.startExam() } }
            }
        }
        // Beide Kacheln so hoch wie die höhere
        .fixedSize(horizontal: false, vertical: true)
        .entrance(appeared, index: 2)
        if !d.weak.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Label(tr("Hier lohnt sich Übung"), systemImage: "exclamationmark.triangle.fill")
                    .font(rounded(17))
                    .foregroundColor(K.badInk)
                    .padding(.bottom, 4)
                ForEach(d.weak) { r in
                    SkillRow(id: r.id, acc: r.acc, slim: true) { start { store.practice(r.id) } }
                        .equatable()
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.bg))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(K.line, lineWidth: 1.5))
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(K.badSoft))
            .entrance(appeared, index: 3)
        }
        own(choice?.checked(store.state))
            .entrance(appeared, index: 4)
        SectionTitle(text: tr("Gezielt üben"), trailing: tr("zuletzt richtig"))
            .entrance(appeared, index: 5)
        // Bei ein, zwei Einheiten lohnt sich das Zuklappen nicht
        let shown: Set<Int> = open ?? (d.sections.count <= 2 ? Set(d.sections.map(\.id)) : [])
        ForEach(d.sections) { u in
            topics(u, isOpen: shown.contains(u.id)) { toggle(u.id, shown, proxy) }
                .entrance(appeared, index: 5)
                .id("tu-\(u.id)")
        }
    }

    /// Eigenes Training: mit gemerkter Auswahl genügt ein Tipp
    private func own(_ c: TrainingChoice?) -> some View {
        CardBox(padding: 14) {
            VStack(spacing: 12) {
                Button { start { choosing = true } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(K.pri))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(tr("Eigenes Training")).font(rounded(17)).foregroundColor(K.ink)
                                Spacer(minLength: 0)
                                if c != nil { Text(tr("Ändern")).font(rounded(15, .semibold)).foregroundColor(K.pri) }
                            }
                            Text(c?.name(store.state) ?? tr("Themen, Länge und Schwierigkeit bestimmst du."))
                                .font(.system(size: 14))
                                .foregroundColor(K.ink2)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            if let c {
                                Text(tr("\(c.count) Aufgaben") + " · " + c.mode.title.lowercased())
                                    .font(rounded(13, .semibold))
                                    .foregroundColor(K.ink3)
                            }
                        }
                        .multilineTextAlignment(.leading)
                        if c == nil {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(K.ink3)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                if let c {
                    Button { start { store.startCustom(c) } } label: {
                        HStack { Text(tr("Nochmal starten")); XPTag(xp: c.xp(store.state)) }
                    }
                    .buttonStyle(GhostButtonStyle())
                }
            }
        }
    }

    /// Aufklappbare Einheit unter „Gezielt üben“ (wie die Lernkarten im Tab Wissen)
    private func topics(_ u: TrainData.Section, isOpen: Bool, onToggle: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let insert: AnyTransition = reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: AnyTransition.offset(y: -8))
        return VStack(spacing: 0) {
            Button(action: onToggle) {
                HStack(spacing: 12) {
                    Text("\(u.id + 1)")
                        .font(rounded(16, .heavy))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(K.unit(u.id)))
                    Text(tr(Curriculum.units[u.id].title)).font(rounded(17)).foregroundColor(K.ink).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Text(percent(u.acc)).font(rounded(15).monospacedDigit()).foregroundColor(K.ink2)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(K.ink3)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(isOpen ? tr("aufgeklappt") : tr("zugeklappt"))
            .accessibilityHint(isOpen ? tr("Zuklappen") : tr("Aufklappen"))
            if isOpen {
                VStack(spacing: 0) {
                    ForEach(u.rows) { r in
                        SkillRow(id: r.id, acc: r.acc) { start { store.practice(r.id) } }
                            .equatable()
                            .overlay(alignment: .top) { K.line.frame(height: 1).padding(.leading, 66) }
                    }
                }
                .transition(.asymmetric(insertion: insert, removal: AnyTransition.opacity.animation(Motion.fade)))
            }
        }
        .background(shape.fill(K.bg2))
        .overlay(shape.strokeBorder(K.line, lineWidth: 1))
        .clipShape(shape)
    }

    private func toggle(_ i: Int, _ shown: Set<Int>, _ proxy: ScrollViewProxy) {
        withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { open = shown.symmetricDifference([i]) }
        guard !shown.contains(i) else { return }
        // Ragt der Inhalt unten aus dem Bild, gleitet die Liste gerade so weit nach, dass er sichtbar ist
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard open?.contains(i) == true else { return }
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { proxy.scrollTo("tu-\(i)") }
        }
    }

    /// Nur starten, wenn gerade nichts anderes im Vollbild läuft (schneller Doppeltipp startet sonst zweimal)
    private func start(_ f: () -> Void) {
        guard store.screen == nil else { return }
        f()
    }
}

private func percent(_ acc: Int?) -> String { acc.map { tr("\($0)\(NB)%") } ?? "–" }

private struct TrainCard: View {
    /// Groß, schlank über die volle Breite oder als halbe Kachel
    enum Size { case main, slim, half }

    let icon: String
    let title: String
    let text: String
    let tag: String
    let color: Color
    let edge: Color
    var fg: Color = .white
    var size = Size.main
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .foregroundColor(fg)
                .multilineTextAlignment(.leading)
                .padding(size == .main ? 16 : 12)
                .frame(maxWidth: .infinity, maxHeight: size == .half ? .infinity : nil, alignment: .topLeading)
        }
        .buttonStyle(CardPressStyle(color: color, edge: edge))
    }

    @ViewBuilder
    private var label: some View {
        switch size {
        case .main:
            HStack(spacing: 14) {
                symbol(52)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title).font(rounded(20)).frame(maxWidth: .infinity, alignment: .leading)
                        badge
                    }
                    detail(15)
                }
            }
        case .slim:
            HStack(spacing: 12) {
                symbol(38)
                texts.frame(maxWidth: .infinity, alignment: .leading)
                badge
            }
        case .half:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 2) {
                    symbol(34)
                    Spacer(minLength: 0)
                    badge
                }
                texts
            }
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 1) {
            // „Probeprüfung“ passt auf dem kleinsten iPhone gerade so in die halbe Breite
            Text(title).font(rounded(17)).lineLimit(size == .half ? 1 : 2).minimumScaleFactor(0.8)
            detail(14)
        }
    }

    private func detail(_ s: CGFloat) -> some View {
        Text(text).font(.system(size: s)).opacity(0.9).fixedSize(horizontal: false, vertical: true)
    }

    private func symbol(_ s: CGFloat) -> some View {
        Image(systemName: icon)
            .font(.system(size: s / 2, weight: .bold))
            .frame(width: s, height: s)
            .background(Circle().fill(Color.white.opacity(0.18)))
            .accessibilityHidden(true)
    }

    private var badge: some View {
        Text(tag)
            .font(rounded(size == .half ? 12 : 13, .heavy))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, size == .main ? 9 : 7)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.white.opacity(0.22)))
    }
}

/// Farbige Karte mit Kante, gibt beim Drücken federnd nach
struct CardPressStyle: ButtonStyle {
    let color: Color
    let edge: Color

    func makeBody(configuration: Configuration) -> some View {
        TrainPressBody(configuration: configuration, color: color, edge: edge)
    }
}

/// Eigene Ansicht, damit die Umgebung („Bewegung reduzieren“) sicher gelesen wird
private struct TrainPressBody: View {
    let configuration: ButtonStyleConfiguration
    let color: Color
    let edge: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = configuration.isPressed
        // Runter schnell, beim Loslassen mit leichtem Nachfedern
        let anim: Animation = p ? Motion.press : Motion.pick(Motion.release, reduceMotion)
        let dy: CGFloat = p ? 4 : 0
        let scale: CGFloat = (p && !reduceMotion) ? 0.985 : 1
        configuration.label
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(color))
            .offset(y: dy)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(edge).offset(y: 4))
            .padding(.bottom, 4)
            .scaleEffect(scale)
            .animation(anim, value: p)
    }
}

/// Zeile einer Fertigkeit mit aktueller Trefferquote (zum Üben antippen)
private struct SkillRow: View, Equatable {
    let id: String
    /// Trefferquote der letzten Antworten in Prozent (nil: noch keine Antwort)
    let acc: Int?
    /// Ohne Balken
    var slim = false
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Balken füllt sich beim ersten Erscheinen
    @State private var filled = false

    nonisolated static func == (a: SkillRow, b: SkillRow) -> Bool { a.id == b.id && a.acc == b.acc }

    var body: some View {
        let sk = Curriculum.skill(id)
        let title = tr(sk.title)
        let said: String = acc.map { tr("%a, zuletzt \($0) Prozent richtig", title) } ?? tr("%a, noch keine Antworten", title)
        let uc = K.unit(sk.unit)
        let rate: Double = filled || reduceMotion ? Double(acc ?? 0) / 100 : 0
        Button(action: action) {
            HStack(spacing: 12) {
                CoinBadge(skill: sk, size: slim ? 32 : 40, color: uc)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(rounded(16)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                    if !slim { Meter(value: rate, color: K.unitInk(sk.unit), height: 8, animation: Motion.grow.delay(0.15)) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(percent(acc))
                    .font(rounded(15).monospacedDigit())
                    .foregroundColor(K.ink2)
                    .frame(width: 52, alignment: .trailing)
            }
            .multilineTextAlignment(.leading)
            .padding(.leading, slim ? 8 : 14)
            .padding(.trailing, slim ? 12 : 14)
            .padding(.vertical, slim ? 6 : 10)
            .frame(minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(said)
        .accessibilityHint(tr("Zum Üben antippen"))
        .onAppear { filled = true }
    }
}
