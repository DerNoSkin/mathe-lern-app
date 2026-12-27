import KopfkapitalCore
import SwiftUI

// Lernpfad: Einheiten mit Banner, Lektionen im Zickzack, Tresor am Ende jeder Einheit.

private let OFFS: [CGFloat] = [0, 1, 1.6, 1, 0, -1, -1.6, -1]

enum NodeState { case done, cur, lock }

struct LearnView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: PathSheet?
    /// Wird ausgeführt, sobald das Blatt ganz geschlossen ist (sonst kann das Vollbild nicht erscheinen).
    @State private var pending: (() -> Void)?
    /// Stand, den der Pfad zeigt, solange das Vollbild offen ist. Beim Zurückkehren wird er mit Feder
    /// durch den aktuellen ersetzt: Ringe füllen sich, Farben wechseln, der neue Knoten ploppt auf.
    @State private var frozen: AppState?
    /// Zähler je Knoten – jede Erhöhung lässt den Knoten einmal aufploppen
    @State private var pops: [Int: Int] = [:]
    /// Zähler der Rückkehren aus einem Vollbild – jede lässt den aktuellen Knoten ein paarmal atmen
    @State private var wake = 0
    /// Der Pfad steht an der richtigen Stelle und darf einblenden (nur beim ersten Erscheinen)
    @State private var shown = false
    /// Planungsdaten (Klasse: Änderungen lösen kein Neuzeichnen aus)
    @State private var plan = PathPlan()

    enum PathSheet: Identifiable {
        case node(Int), jump(Int), quests, week(String)
        var id: String {
            switch self {
            case let .node(k): return "n\(k)"
            case let .jump(u): return "j\(u)"
            case .quests: return "q"
            case let .week(from): return from
            }
        }
    }

    var body: some View {
        let path = plan.path(frozen ?? store.state, pops: pops, wake: wake)
        let all = path.current >= Curriculum.nodes.count
        let title = all ? tr("Alles geschafft") : tr(Curriculum.units[Curriculum.nodes[path.current].unit].title)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(path.units, id: \.i) { u in
                        UnitSection(u: u,
                                    onNode: { k in sheet = .node(k) },
                                    // Gerade freigeschaltet, der Knopf verschwindet gleich: kein Test mehr nötig
                                    onJump: { if u.i > store.state.currentUnit { sheet = .jump(u.i) } },
                                    onGuide: {
                                        store.knowOpen = u.i
                                        store.tab = .know
                                    })
                            .equatable()
                    }
                    if all {
                        Finale()
                            .id("finale")
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            // Außen an der Liste: So bleibt der Sprung zum aktuellen Knoten beim Start unsichtbar
            .entrance(shown)
            .background(K.bg)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    TopBar(title: title)
                    QuestBar(state: frozen ?? store.state, onQuests: { sheet = .quests }, onWeek: { from in sheet = .week(from) })
                    ResumeCard()
                }
            }
            .onAppear { appear(proxy) }
            .onChange(of: store.screen) { scr in
                if scr != nil { freezeIfCovered() } else { scheduleReveal(proxy, delay: 0.45) }
            }
            .onChange(of: store.scrollToCurrent) { _ in
                // Während des Vollbilds übernimmt das Zurückkehren (reveal) das Scrollen
                if store.screen == nil { scheduleReveal(proxy, delay: frozen == nil ? 0.05 : 0.45) }
            }
            // Start vor dem ersten Entsperren: Der Stand kommt erst mit dem Aktivwerden (Store.load) – dann noch hinspringen.
            // Einen Durchlauf später, damit der Store sicher vorher dran war.
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                DispatchQueue.main.async { if shown && store.tab == .learn { appear(proxy) } }
            }
        }
        // Wer die App verlässt, kommt vielleicht über den Schnellstart zurück – ein offenes Blatt stünde ihm im Weg.
        // Ohne Animation: Bis sie zu Ende ist, gälte das Blatt noch als offen, und iOS hält die App vorher an.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { sheet = nil }
        }
        .sheet(item: $sheet, onDismiss: {
            let p = pending
            pending = nil
            plan.fromPath = p != nil
            p?()
        }) { k in
            Group {
                switch k {
                case let .node(n): NodeSheet(k: n, run: { f in run(f) })
                case let .jump(u): JumpSheet(target: u, run: { f in run(f) })
                case .quests: QuestSheet(state: store.state)
                case let .week(from): WeekSheet(state: store.state, from: from)
                }
            }
            .environmentObject(store)
        }
    }

    private func run(_ f: @escaping () -> Void) {
        pending = f
        sheet = nil
    }

    /// Erstes Erscheinen: ohne Animation zum aktuellen Knoten. Beim Zurückwechseln auf den Tab bleibt die Position,
    /// außer es ging inzwischen woanders weiter (z. B. Sicherungscode eingespielt).
    private func appear(_ proxy: ScrollViewProxy) {
        freezeIfCovered()
        let missed = frozen == nil && plan.scrolledTo != store.state.currentNode
        if !shown || missed {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                scroll(proxy, to: store.state.currentNode, animated: false)
                shown = true
            }
        }
        if let k = store.demoSheet {
            store.demoSheet = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { sheet = .node(k) }
        }
    }

    /// Vollbild geht auf: sichtbaren Stand festhalten, damit der neue Fortschritt später sichtbar animiert.
    private func freezeIfCovered() {
        if store.screen != nil && frozen == nil { frozen = store.state }
    }

    /// Mehrere Auslöser (Vollbild zu, scrollToCurrent) laufen zu einem einzigen Zurückkehren zusammen.
    private func scheduleReveal(_ proxy: ScrollViewProxy, delay: Double) {
        plan.generation += 1
        later(delay) { reveal(proxy) }
    }

    /// Verzögerter Schritt des Zurückkehrens. Er entfällt, sobald das nächste Vollbild offen ist
    /// (dessen Schließen löst ein neues Zurückkehren aus) oder ein neueres Zurückkehren begonnen hat.
    private func later(_ delay: Double, _ step: @escaping () -> Void) {
        let gen = plan.generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard plan.generation == gen, store.screen == nil else { return }
            step()
        }
    }

    /// Zurück im Pfad: sofort den neuen Stand zeigen (der fertige Knoten ploppt auf), dann weich zum neuen Knoten
    /// scrollen, der bei der Ankunft aufploppt. Gescrollt wird immer zuletzt: Mit einer freigeschalteten Einheit
    /// verschwinden Knöpfe über dem Ziel, vorher stünde es an der falschen Stelle.
    private func reveal(_ proxy: ScrollViewProxy) {
        defer { plan.fromPath = false }
        // Inzwischen ein anderer Tab: still übernehmen; gescrollt wird beim Zurückwechseln (appear)
        guard store.tab == .learn else {
            frozen = nil
            return
        }
        let live = store.state
        let target = live.currentNode
        let pop: [Int] = frozen.map { PathUnitInfo.popNodes(old: $0, new: live) } ?? []
        // Stufe geschafft, aber nicht vom Pfad aus gestartet (Schnellstart): Der Knoten ist vielleicht gar nicht zu sehen
        let move = plan.scrolledTo != target || (!plan.fromPath && pop.contains(target))
        withAnimation(Motion.pick(Motion.smooth, reduceMotion)) {
            frozen = nil
            wake += 1
        }
        if !pop.isEmpty { Haptics.bump() }
        if move {
            later(0.35) {
                if store.tab == .learn { scroll(proxy, to: target, animated: true) }
            }
        }
        if reduceMotion { return }
        for k in pop {
            later(move && k == target ? 0.7 : 0) {
                withAnimation(Motion.keyframes(0.55)) { pops[k, default: 0] += 1 }
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to k: Int, animated: Bool) {
        plan.scrolledTo = k
        let id = k >= Curriculum.nodes.count ? "finale" : "node-\(k)"
        if animated && !reduceMotion {
            withAnimation(Motion.smooth) { proxy.scrollTo(id, anchor: .center) }
        } else {
            proxy.scrollTo(id, anchor: .center)
        }
    }
}

/// Planungsdaten des Pfads. Als Klasse in @State: Änderungen zeichnen nichts neu.
private final class PathPlan {
    var generation = 0
    var scrolledTo: Int?
    /// Das Vollbild wurde auf einem Blatt des Pfads gestartet, sein Knoten ist also zu sehen
    var fromPath = false
    private var cache: PathContent?

    /// Inhalt des Pfads. Der Store meldet auch Hinweise, Tab-Wechsel und Vollbilder – neu gerechnet wird
    /// nur, wenn sich am Fortschritt etwas geändert hat.
    func path(_ s: AppState, pops: [Int: Int], wake: Int) -> PathContent {
        if let c = cache, c.pops == pops, c.wake == wake, c.skills == s.skills, c.reviews == s.reviews { return c }
        let c = PathContent(s, pops: pops, wake: wake)
        cache = c
        return c
    }
}

/// Alles, was der Pfad zeigt, zusammen mit den Daten, aus denen es berechnet wurde.
private struct PathContent {
    let skills: [String: SkillProgress]
    let reviews: [String: String]
    let pops: [Int: Int]
    let wake: Int
    let current: Int
    let units: [PathUnitInfo]

    init(_ s: AppState, pops: [Int: Int], wake: Int) {
        skills = s.skills
        reviews = s.reviews
        self.pops = pops
        self.wake = wake
        current = s.currentNode
        units = PathUnitInfo.all(s, current: current, pops: pops, wake: wake)
    }
}

/// Ein Knoten, wie ihn der Pfad zeichnet – nur einfache Werte, damit SwiftUI unveränderte Knoten überspringt.
private struct PathNodeInfo: Equatable {
    let k: Int
    let unit: Int
    /// Fertigkeit (nil = Tresor)
    let skill: String?
    let state: NodeState
    let lv: Int
    /// Zähler fürs Aufploppen
    let pop: Int
    /// Zähler der Rückkehren (nur beim aktuellen Knoten): Er atmet dann noch einmal
    let wake: Int

    static func level(_ s: AppState, _ n: PathNode) -> Int {
        n.skillId.map { min(s.skillLv($0), Curriculum.levels) } ?? 0
    }
}

/// Eine Einheit des Pfads als einfache Werte.
private struct PathUnitInfo: Equatable {
    let i: Int
    let done: Bool
    let locked: Bool
    let nodes: [PathNodeInfo]

    static func all(_ s: AppState, current cur: Int, pops: [Int: Int], wake: Int) -> [PathUnitInfo] {
        let curUnit = cur >= Curriculum.nodes.count ? Curriculum.units.count : Curriculum.nodes[cur].unit
        var byUnit: [[PathNodeInfo]] = Array(repeating: [], count: Curriculum.units.count)
        for (k, n) in Curriculum.nodes.enumerated() {
            let st: NodeState = s.nodeDone(n) ? .done : (k == cur ? .cur : .lock)
            let info = PathNodeInfo(k: k, unit: n.unit, skill: n.skillId, state: st, lv: PathNodeInfo.level(s, n),
                                    pop: pops[k] ?? 0, wake: st == .cur ? wake : 0)
            byUnit[n.unit].append(info)
        }
        return Curriculum.units.indices.map { i in
            PathUnitInfo(i: i, done: byUnit[i].allSatisfy { $0.state == .done }, locked: i > curUnit, nodes: byUnit[i])
        }
    }

    /// Knoten, die beim Zurückkehren aufploppen: der gerade fertig gewordene und der neu freie bzw. gestiegene.
    static func popNodes(old: AppState, new: AppState) -> [Int] {
        let count = Curriculum.nodes.count
        let oc = old.currentNode
        let nc = new.currentNode
        var out: [Int] = []
        if oc != nc && oc < count && new.nodeDone(Curriculum.nodes[oc]) { out.append(oc) }
        if nc < count {
            let n = Curriculum.nodes[nc]
            if oc != nc || PathNodeInfo.level(new, n) > PathNodeInfo.level(old, n) { out.append(nc) }
        }
        return out
    }
}

/// Eine Einheit: Banner, ggf. Einstufungstest, Knoten im Zickzack, Maskottchen.
/// Nur einfache Werte als Eingabe (Equatable ohne die Aktionen) – unveränderte Einheiten werden übersprungen.
private struct UnitSection: View, Equatable {
    let u: PathUnitInfo
    let onNode: (Int) -> Void
    let onJump: () -> Void
    let onGuide: () -> Void

    nonisolated static func == (a: UnitSection, b: UnitSection) -> Bool { a.u == b.u }

    var body: some View {
        let side: CGFloat = u.i % 2 == 1 ? -1 : 1
        VStack(spacing: 0) {
            UnitBanner(i: u.i, done: u.done, locked: u.locked, onGuide: onGuide)
            if u.locked {
                Button(action: onJump) {
                    Label(tr("Einstufungstest: direkt hierher springen"), systemImage: "bolt.fill")
                        .font(rounded(15, .semibold))
                        .foregroundColor(K.ink2)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(K.line, style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 12)
                .transition(AnyTransition.opacity.animation(Motion.fade))
            }
            ZStack(alignment: side > 0 ? .leading : .trailing) {
                VStack(spacing: 22) {
                    ForEach(u.nodes.indices, id: \.self) { j in
                        let n = u.nodes[j]
                        PathNodeView(n: n, onTap: { onNode(n.k) })
                            .equatable()
                            .offset(x: OFFS[j % OFFS.count] * side * 46)
                            .id("node-\(n.k)")
                    }
                }
                .frame(maxWidth: .infinity)
                Taler(mood: u.done ? .cheer : u.locked ? .think : .happy, size: 104, animated: !u.done && !u.locked)
                    .opacity(u.locked ? 0.45 : 1)
                    .saturation(u.locked ? 0.3 : 1)
                    .padding(.horizontal, 4)
                    .allowsHitTesting(false)
            }
            .padding(.top, 64)
            .padding(.bottom, 30)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("Einheit \(u.i + 1): %a", tr(Curriculum.units[u.i].title)))
    }
}

private struct UnitBanner: View {
    let i: Int
    let done: Bool
    let locked: Bool
    let onGuide: () -> Void

    var body: some View {
        let u = Curriculum.units[i]
        let title = tr(u.title)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(done ? tr("Einheit \(i + 1) · geschafft") : tr("Einheit \(i + 1)"))
                    .font(rounded(14))
                    .opacity(0.85)
                Text(title)
                    .font(rounded(24))
                    .fixedSize(horizontal: false, vertical: true)
                Text(tr(u.desc))
                    .font(.system(size: 15))
                    .opacity(0.92)
                    .padding(.top, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(locked ? tr("gesperrt") : "")
            Button(action: onGuide) {
                Image(systemName: "book.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 50, height: 50)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(locked ? K.bg : Color.white.opacity(0.12)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(locked ? K.line : Color.white.opacity(0.35), lineWidth: 2))
                    .foregroundColor(locked ? K.ink3 : .white)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(tr("Lernkarten zu %a", title))
        }
        .foregroundColor(locked ? K.ink2 : .white)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(locked ? K.bg2 : K.unit(i))
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(locked ? K.line : K.unitEdge(i)).offset(y: 4))
        )
        .padding(.bottom, 4)
    }
}

/// Ein Knoten im Pfad (Münze mit Stufenring). Equatable ohne die Aktion – unveränderte Knoten werden übersprungen.
private struct PathNodeView: View, Equatable {
    let n: PathNodeInfo
    let onTap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated static func == (a: PathNodeView, b: PathNodeView) -> Bool { a.n == b.n }

    var body: some View {
        let st = n.state
        let sk: Skill? = n.skill.map { Curriculum.skill($0) }
        let name: String = sk.map { tr($0.title) } ?? tr("Tresor: %a", tr(Curriculum.units[n.unit].title))
        let face: Color = st == .done ? K.gold : st == .lock ? K.lock : K.unit(n.unit)
        let edge: Color = st == .done ? K.gold2 : st == .lock ? K.lock2 : K.unitEdge(n.unit)
        let fg: Color = st == .done ? K.onGold : st == .lock ? K.lockInk : .white
        ZStack {
            if st == .cur {
                PathCurrentAccent(text: n.lv > 0 ? tr("Weiter") : tr("Start"), color: K.unitInk(n.unit), wake: n.wake)
                    .transition(accentTransition)
            }
            if sk != nil && st != .lock {
                LevelRing(lv: st == .done ? Curriculum.levels : n.lv, color: st == .done ? K.gold : K.unitInk(n.unit))
                    .frame(width: 100, height: 100)
                    .transition(.opacity)
            }
            Button(action: {
                Haptics.tap()
                onTap()
            }) {
                Group {
                    if let sk {
                        SkillSymbol(skill: sk, size: 30, color: fg)
                    } else {
                        Image(systemName: st == .lock ? "lock.fill" : "lock.shield.fill")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(fg)
                            .contentTransition(.opacity)
                    }
                }
                .frame(width: 76, height: 76)
            }
            .buttonStyle(NodeButtonStyle(face: face, edge: edge, ring: st != .lock))
            .accessibilityLabel("\(name) – \(status)")
            .accessibilityValue(st == .cur ? tr("aktuell") : "")
        }
        .frame(width: 100, height: 100)
        .modifier(PathPopModifier(count: CGFloat(n.pop), color: st == .done ? K.gold : K.unit(n.unit)))
    }

    /// Zustand für VoiceOver
    private var status: String {
        switch n.state {
        case .done: return tr("geschafft")
        case .lock: return tr("gesperrt")
        case .cur: return n.skill != nil ? tr("Stufe \(n.lv) von \(Curriculum.levels)") : tr("bereit")
        }
    }

    /// Sprechblase und Schein erscheinen beim Freischalten mit kleinem Zoom und blenden ruhig aus
    private var accentTransition: AnyTransition {
        let fade = AnyTransition.opacity.animation(Motion.fade)
        if reduceMotion { return fade }
        let zoom = AnyTransition.scale(scale: 0.7).combined(with: .opacity).animation(Motion.bouncy)
        return AnyTransition.asymmetric(insertion: zoom, removal: fade)
    }
}

/// Hervorhebung des aktuellen Knotens: sanft atmender Schein und wippende Sprechblase.
/// Ein paar Atemzüge, wenn der Pfad erscheint oder man in ihn zurückkehrt (`wake`), danach steht alles still.
private struct PathCurrentAccent: View {
    let text: String
    let color: Color
    let wake: Int

    var body: some View {
        IdleBreath(restart: wake) { up in
            ZStack {
                Circle()
                    .fill(color.opacity(0.16))
                    .frame(width: 118, height: 118)
                    .scaleEffect(up ? 1.05 : 0.92)
                Text(text)
                    .font(rounded(15))
                    .foregroundColor(color)
                    .contentTransition(.opacity)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(BubbleShape().fill(K.bg))
                    .overlay(BubbleShape().stroke(K.line, lineWidth: 2))
                    .fixedSize()
                    .offset(y: up ? -83 : -78)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Einmaliges Aufploppen mit Glanzring; jede Erhöhung von `count` spielt es einmal ab.
/// Die Zeit läuft linear, Überschwingen und Nachwippen stecken in der Kurve.
private struct PathPopModifier: ViewModifier, Animatable {
    var count: CGFloat
    let color: Color

    var animatableData: CGFloat {
        get { count }
        set { count = newValue }
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .overlay {
                Circle()
                    .stroke(color, lineWidth: 4)
                    .frame(width: 86, height: 86)
                    .scaleEffect(ringScale)
                    .opacity(ringOpacity)
                    .allowsHitTesting(false)
            }
    }

    /// Fortschritt der laufenden Animation (in Ruhe 0)
    private var t: Double {
        let c = Double(count)
        return c - c.rounded(.down)
    }

    private var scale: CGFloat {
        let rest = 1 - t
        let wave = sin(t * Double.pi * 2.5) * rest * rest
        return CGFloat(1 + 0.2 * wave)
    }

    private var ringScale: CGFloat { CGFloat(1 + 0.55 * t) }

    private var ringOpacity: Double { t > 0.001 ? 0.85 * (1 - t) : 0 }
}

/// Runder 3D-Knopf für die Knoten: sinkt beim Drücken sofort in seine Kante und federt beim Loslassen zurück.
private struct NodeButtonStyle: ButtonStyle {
    let face: Color
    let edge: Color
    let ring: Bool

    func makeBody(configuration: Configuration) -> some View {
        PathNodeButtonBody(configuration: configuration, face: face, edge: edge, ring: ring)
    }
}

private struct PathNodeButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let face: Color
    let edge: Color
    let ring: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = configuration.isPressed
        ZStack {
            Circle().fill(edge).frame(width: 76, height: 76).offset(y: 7)
            configuration.label
                .background(Circle().fill(face))
                .overlay(Circle().strokeBorder(Color.white.opacity(ring ? 0.22 : 0), lineWidth: 5))
                .offset(y: p ? 6 : 0)
        }
        .frame(width: 76, height: 83, alignment: .top)
        .offset(y: 3.5)
        .animation(press(p), value: p)
    }

    private func press(_ down: Bool) -> Animation {
        down ? Motion.press : Motion.pick(Motion.release, reduceMotion)
    }
}

/// Ring aus drei Bögen für die Stufen einer Fertigkeit; neue Stufen füllen sich animiert.
struct LevelRing: View {
    let lv: Int
    let color: Color
    var lineWidth: CGFloat = 6
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let n = Curriculum.levels
        let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        ZStack {
            LevelArcs(fill: CGFloat(n), count: n).stroke(K.bg3, style: style)
            LevelArcs(fill: CGFloat(min(max(lv, 0), n)), count: n).stroke(color, style: style)
        }
        .padding(lineWidth / 2)
        .animation(Motion.pick(Motion.grow, reduceMotion), value: lv)
        .accessibilityHidden(true)
    }
}

/// Bögen eines Stufenrings bis `fill` (0 … count, auch Bruchteile) – animierbar.
private struct LevelArcs: Shape {
    var fill: CGFloat
    let count: Int

    var animatableData: CGFloat {
        get { fill }
        set { fill = newValue }
    }

    func path(in r: CGRect) -> Path {
        let n = max(1, count)
        let gap: CGFloat = 0.04
        let circle = Circle().path(in: r)
        var p = Path()
        for k in 0 ..< n {
            let part: CGFloat = min(1, max(0, fill - CGFloat(k)))
            if part < 0.001 { continue }
            let a0: CGFloat = CGFloat(k) / CGFloat(n) + gap / 2
            let a1: CGFloat = CGFloat(k + 1) / CGFloat(n) - gap / 2
            let end: CGFloat = a0 + (a1 - a0) * part
            p.addPath(circle.trimmedPath(from: a0, to: end))
        }
        // Wie Circle().trim(…).rotationEffect(-90°): Start oben, im Uhrzeigersinn
        let turn = CGAffineTransform(translationX: r.midX, y: r.midY)
            .rotated(by: -CGFloat.pi / 2)
            .translatedBy(x: -r.midX, y: -r.midY)
        return p.applying(turn)
    }
}

/// Sprechblase mit Spitze nach unten
struct BubbleShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: r, cornerRadius: 12, style: .continuous)
        p.move(to: CGPoint(x: r.midX - 7, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY + 7))
        p.addLine(to: CGPoint(x: r.midX + 7, y: r.maxY))
        return p
    }
}

private struct Finale: View {
    @EnvironmentObject var store: Store

    var body: some View {
        VStack(spacing: 10) {
            Taler(mood: .cheer, size: 120, animated: false)
            Text(tr("Alles geschafft!")).font(rounded(26)).foregroundColor(K.ink)
            Text(tr("Du hast alle Einheiten gemeistert. Halte dein Kopfkapital im Training frisch."))
                .font(.system(size: 16))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
            Button(tr("Zum Training")) { store.tab = .train }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.top, 6)
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 20)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(K.goldSoft))
        .padding(.top, 10)
    }
}

// MARK: Blätter

/// Rahmen eines Blatts: nur so hoch wie sein Inhalt (wie bei Apple), auf kleinen iPhones scrollbar
struct FittedSheet<Content: View>: View {
    /// Gemessene Höhe des Inhalts; der Startwert passt schon fast, damit sich beim Öffnen nichts sichtbar anpasst
    @State var height: CGFloat = 290
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) { content }
                .padding(20)
                .padding(.top, 8)
                .background(GeometryReader { g in
                    Color.clear
                        .onAppear { height = g.size.height.rounded(.up) }
                        .onChange(of: g.size.height) { h in height = h.rounded(.up) }
                })
        }
        .softBounce()
        .background(K.sheet)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
    }
}

/// Kopf eines Blatts: Münze + Einheit + Titel + Beschreibung
private struct SheetHead<Icon: View>: View {
    let color: Color
    let small: String
    let title: String
    let desc: String
    @ViewBuilder var icon: Icon

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(color)
                icon
            }
            .frame(width: 60, height: 60)
            VStack(alignment: .leading, spacing: 3) {
                Text(small).font(rounded(13, .semibold)).foregroundColor(K.ink3)
                Text(title).font(rounded(22)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                Text(desc).font(.system(size: 15)).foregroundColor(K.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Note: View {
    let icon: String
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundColor(K.ink3).padding(.top, 2)
            Text(text).font(.system(size: 15)).foregroundColor(K.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        // Eine Stufe kräftiger als K.bg2: hebt sich auch im Dunkelmodus vom Blatt ab
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.bg3))
    }
}

/// Stufenanzeige als drei Punkte
struct Pips: View {
    let lv: Int
    var gold = false
    var color: Color = K.pri
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0 ..< Curriculum.levels, id: \.self) { k in
                Capsule().fill(k < lv ? (gold ? K.gold : color) : K.bg3).frame(width: 22, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}

struct NodeSheet: View {
    @EnvironmentObject var store: Store
    let k: Int
    let run: (@escaping () -> Void) -> Void

    var body: some View {
        let s = store.state
        let n = Curriculum.nodes[k]
        let st: NodeState = s.nodeDone(n) ? .done : k == s.currentNode ? .cur : .lock
        let u = Curriculum.units[n.unit]
        let unit = tr("Einheit \(n.unit + 1) · %a", tr(u.title))
        let coinColor: Color = st == .done ? K.gold : st == .lock ? K.lock : K.unit(n.unit)
        let fg: Color = st == .done ? K.onGold : st == .lock ? K.lockInk : .white
        let uc = K.unit(n.unit)
        let ue = K.unitEdge(n.unit)
        // Nur ein Knopf (Lernkarte noch ungelesen, Tresor): Das Blatt ist niedriger
        let short: Bool = n.skillId.map { st == .cur && s.skills[$0]?.seen != true } ?? (st != .done)
        FittedSheet(height: short ? 225 : 290) {
            switch n {
            case let .skill(_, id):
                let sk = Curriculum.skill(id)
                let lv = min(s.skillLv(id), Curriculum.levels)
                let seen = s.skills[id]?.seen == true
                SheetHead(color: coinColor, small: unit, title: tr(sk.title), desc: tr(sk.desc)) {
                    SkillSymbol(skill: sk, size: 26, color: fg)
                }
                HStack(spacing: 10) {
                    Pips(lv: st == .done ? Curriculum.levels : lv, gold: st == .done, color: K.unitInk(n.unit))
                    Text(st == .done ? tr("Gemeistert") : tr("Stufe \(lv) von \(Curriculum.levels)"))
                        .font(rounded(14, .semibold)).foregroundColor(K.ink2)
                }
                .accessibilityElement(children: .combine)
                switch st {
                case .cur:
                    Button { run { store.startNode(k) } } label: {
                        HStack { Text(seen ? tr("Lektion \(lv + 1) starten") : tr("Mit der Lernkarte starten")); XPTag(xp: 10) }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                    if seen {
                        Button { run { store.showCard(id) } } label: { Label(tr("Lernkarte ansehen"), systemImage: "book.fill") }
                            .buttonStyle(GhostButtonStyle(fg: K.ink2))
                    }
                case .done:
                    Button { run { store.practice(id) } } label: {
                        HStack { Label(tr("Nochmal üben"), systemImage: "arrow.clockwise"); XPTag(xp: 10) }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                    Button { run { store.showCard(id) } } label: { Label(tr("Lernkarte ansehen"), systemImage: "book.fill") }
                        .buttonStyle(GhostButtonStyle(fg: K.ink2))
                case .lock:
                    Note(icon: "lock.fill", text: tr("Schließe zuerst die vorherigen Lektionen ab – oder überspringe Einheiten mit dem Einstufungstest."))
                    Button { run { store.showCard(id) } } label: { Label(tr("Lernkarte vorab lesen"), systemImage: "book.fill") }
                        .buttonStyle(GhostButtonStyle(fg: K.ink2))
                }
            case .review:
                SheetHead(color: coinColor, small: unit, title: tr("Tresor: %a", tr(u.title)),
                          desc: tr("Gemischte Wiederholung der ganzen Einheit – plus ein paar Aufgaben aus früheren Einheiten.")) {
                    Image(systemName: st == .lock ? "lock.fill" : "lock.shield.fill").font(.system(size: 26, weight: .bold)).foregroundColor(fg)
                }
                switch st {
                case .cur:
                    Button { run { store.startNode(k) } } label: { HStack { Text(tr("Tresor öffnen")); XPTag(xp: 15) } }
                        .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                case .done:
                    if let d = s.reviews[u.id], d.count == 10 {
                        Note(icon: "checkmark", text: tr("Geknackt am %a.", Day.long(d)))
                    }
                    Button { run { store.startReview(n.unit) } } label: {
                        HStack { Label(tr("Nochmal wiederholen"), systemImage: "arrow.clockwise"); XPTag(xp: 15) }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                case .lock:
                    Note(icon: "lock.fill", text: tr("Der Tresor öffnet sich, wenn alle Lektionen dieser Einheit geschafft sind."))
                }
            }
        }
    }
}

struct JumpSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let target: Int
    let run: (@escaping () -> Void) -> Void

    var body: some View {
        let from = store.state.currentUnit
        let u = Curriculum.units[target]
        let what: String = from + 1 == target
            ? tr("Aufgaben aus Einheit \(target). Mit höchstens 2 Fehlern wird alles davor freigeschaltet.")
            : tr("Aufgaben aus den Einheiten \(from + 1) bis \(target). Mit höchstens 2 Fehlern wird alles davor freigeschaltet.")
        FittedSheet {
            SheetHead(color: K.unit(target), small: tr("Einstufungstest"), title: tr("Direkt zu „%a“", tr(u.title)), desc: what) {
                Image(systemName: "bolt.fill").font(.system(size: 26, weight: .bold)).foregroundColor(.white)
            }
            Button { run { store.startJump(target) } } label: { HStack { Text(tr("Test starten")); XPTag(xp: 20) } }
                .buttonStyle(ChunkyButtonStyle(color: K.unit(target), edge: K.unitEdge(target)))
            Button(tr("Abbrechen")) { dismiss() }
                .buttonStyle(GhostButtonStyle(fg: K.ink2))
        }
    }
}
