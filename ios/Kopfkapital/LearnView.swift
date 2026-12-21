import KopfkapitalCore
import SwiftUI

// Lernpfad: Einheiten mit Banner, Lektionen im Zickzack, Tresor am Ende jeder Einheit.

private let OFFS: [CGFloat] = [0, 1, 1.6, 1, 0, -1, -1.6, -1]

enum NodeState { case done, cur, lock }

struct LearnView: View {
    @EnvironmentObject var store: Store
    @State private var sheet: PathSheet?
    /// Wird ausgeführt, sobald das Blatt ganz geschlossen ist (sonst kann das Vollbild nicht erscheinen).
    @State private var pending: (() -> Void)?

    enum PathSheet: Identifiable {
        case node(Int), jump(Int)
        var id: String {
            switch self {
            case let .node(k): return "n\(k)"
            case let .jump(u): return "j\(u)"
            }
        }
    }

    var body: some View {
        let s = store.state
        let cur = s.currentNode
        let all = cur >= Curriculum.nodes.count
        let curUnit = all ? Curriculum.units.count : Curriculum.nodes[cur].unit
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(Curriculum.units.indices, id: \.self) { i in
                        UnitSection(i: i, cur: cur, locked: i > curUnit,
                                    onNode: { sheet = .node($0) },
                                    onJump: { sheet = .jump(i) },
                                    onGuide: {
                                        store.knowOpen = i
                                        store.tab = .know
                                    })
                    }
                    if all { Finale().id("finale") }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(K.bg)
            .safeAreaInset(edge: .top, spacing: 0) {
                TopBar(title: all ? "Alles geschafft" : Curriculum.units[curUnit].title)
            }
            .onAppear {
                scroll(proxy, animated: false)
                if let k = store.demoSheet {
                    store.demoSheet = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { sheet = .node(k) }
                }
            }
            .onChange(of: store.scrollToCurrent) { _ in scroll(proxy, animated: true) }
        }
        .sheet(item: $sheet, onDismiss: {
            let p = pending
            pending = nil
            p?()
        }) { k in
            Group {
                switch k {
                case let .node(n): NodeSheet(k: n, run: { f in run(f) })
                case let .jump(u): JumpSheet(target: u, run: { f in run(f) })
                }
            }
            .environmentObject(store)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private func run(_ f: @escaping () -> Void) {
        pending = f
        sheet = nil
    }

    private func scroll(_ proxy: ScrollViewProxy, animated: Bool) {
        let cur = store.state.currentNode
        let id = cur >= Curriculum.nodes.count ? "finale" : "node-\(cur)"
        DispatchQueue.main.asyncAfter(deadline: .now() + (animated ? 0.35 : 0.05)) {
            if animated {
                withAnimation(.easeInOut(duration: 0.5)) { proxy.scrollTo(id, anchor: .center) }
            } else {
                proxy.scrollTo(id, anchor: .center)
            }
        }
    }
}

private struct UnitSection: View {
    @EnvironmentObject var store: Store
    let i: Int
    let cur: Int
    let locked: Bool
    let onNode: (Int) -> Void
    let onJump: () -> Void
    let onGuide: () -> Void

    var body: some View {
        let u = Curriculum.units[i]
        let done = store.state.unitDone(i)
        let side: CGFloat = i % 2 == 1 ? -1 : 1
        let ks = Curriculum.nodes.indices.filter { Curriculum.nodes[$0].unit == i }
        VStack(spacing: 0) {
            UnitBanner(i: i, done: done, locked: locked, onGuide: onGuide)
            if locked {
                Button(action: onJump) {
                    Label("Einstufungstest: direkt hierher springen", systemImage: "bolt.fill")
                        .font(rounded(15, .semibold))
                        .foregroundColor(K.ink2)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(K.line, style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 12)
            }
            ZStack(alignment: side > 0 ? .leading : .trailing) {
                VStack(spacing: 22) {
                    ForEach(Array(ks.enumerated()), id: \.element) { j, k in
                        PathNodeView(k: k, cur: cur, onTap: { onNode(k) })
                            .offset(x: OFFS[j % OFFS.count] * side * 46)
                            .id("node-\(k)")
                    }
                }
                .frame(maxWidth: .infinity)
                Taler(mood: done ? .cheer : locked ? .think : .happy, size: 104)
                    .opacity(locked ? 0.45 : 1)
                    .saturation(locked ? 0.3 : 1)
                    .padding(.horizontal, 4)
                    .allowsHitTesting(false)
            }
            .padding(.top, 64)
            .padding(.bottom, 30)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Einheit \(i + 1): \(u.title)")
    }
}

private struct UnitBanner: View {
    let i: Int
    let done: Bool
    let locked: Bool
    let onGuide: () -> Void

    var body: some View {
        let u = Curriculum.units[i]
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Einheit \(i + 1)\(done ? " · geschafft" : "")")
                    .font(rounded(14))
                    .opacity(0.85)
                Text(u.title)
                    .font(rounded(24))
                    .fixedSize(horizontal: false, vertical: true)
                Text(u.desc)
                    .font(.system(size: 15))
                    .opacity(0.92)
                    .padding(.top, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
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
            .accessibilityLabel("Lernkarten: \(u.title)")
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

/// Ein Knoten im Pfad (Münze mit Stufenring)
private struct PathNodeView: View {
    @EnvironmentObject var store: Store
    let k: Int
    let cur: Int
    let onTap: () -> Void
    @State private var bob = false

    var body: some View {
        let n = Curriculum.nodes[k]
        let s = store.state
        let done = s.nodeDone(n)
        let st: NodeState = done ? .done : k == cur ? .cur : .lock
        let sk: Skill? = n.skillId.map { Curriculum.skill($0) }
        let lv = sk.map { min(s.skillLv($0.id), Curriculum.levels) } ?? 0
        let name = sk?.title ?? "Tresor: \(Curriculum.units[n.unit].title)"
        let status = st == .done ? "geschafft" : st == .lock ? "gesperrt" : sk != nil ? "Stufe \(lv) von \(Curriculum.levels)" : "bereit"
        let face: Color = st == .done ? K.gold : st == .lock ? K.lock : K.unit(n.unit)
        let edge: Color = st == .done ? K.gold2 : st == .lock ? K.lock2 : K.unitEdge(n.unit)
        let fg: Color = st == .done ? K.goldInk : st == .lock ? K.lockInk : .white

        ZStack {
            if sk != nil && st != .lock {
                LevelRing(lv: done ? Curriculum.levels : lv, color: st == .done ? K.gold : K.unit(n.unit))
                    .frame(width: 100, height: 100)
                    .offset(y: 0)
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
                    }
                }
                .frame(width: 76, height: 76)
            }
            .buttonStyle(NodeButtonStyle(face: face, edge: edge, ring: st != .lock))
            .accessibilityLabel("\(name) – \(status)")
            if st == .cur {
                Text(lv > 0 ? "Weiter" : "Start")
                    .font(rounded(15))
                    .foregroundColor(K.unit(n.unit))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(BubbleShape().fill(K.bg))
                    .overlay(BubbleShape().stroke(K.line, lineWidth: 2))
                    .fixedSize()
                    .offset(y: -78 + (bob ? -5 : 0))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { bob = true }
                    }
            }
        }
        .frame(width: 100, height: 100)
    }
}

/// Runder 3D-Knopf für die Knoten
private struct NodeButtonStyle: ButtonStyle {
    let face: Color
    let edge: Color
    let ring: Bool

    func makeBody(configuration: Configuration) -> some View {
        let p = configuration.isPressed
        ZStack {
            Circle().fill(edge).frame(width: 76, height: 76).offset(y: 7)
            configuration.label
                .background(Circle().fill(face))
                .overlay(Circle().strokeBorder(Color.white.opacity(ring ? 0.22 : 0), lineWidth: 5))
                .offset(y: p ? 5 : 0)
        }
        .frame(width: 76, height: 83, alignment: .top)
        .offset(y: 3.5)
        .animation(.easeOut(duration: 0.06), value: p)
    }
}

/// Ring aus drei Bögen für die Stufen einer Fertigkeit
struct LevelRing: View {
    let lv: Int
    let color: Color
    var lineWidth: CGFloat = 6

    var body: some View {
        let n = Curriculum.levels
        let gap = 0.04
        ZStack {
            ForEach(0 ..< n, id: \.self) { k in
                Circle()
                    .trim(from: Double(k) / Double(n) + gap / 2, to: Double(k + 1) / Double(n) - gap / 2)
                    .stroke(k < lv ? color : K.bg3, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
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
            Taler(mood: .cheer, size: 120)
            Text("Alles geschafft!").font(rounded(26)).foregroundColor(K.ink)
            Text("Du hast alle Einheiten gemeistert. Halte dein Kopfkapital im Training frisch.")
                .font(.system(size: 16))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
            Button("Zum Training") { store.tab = .train }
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
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.bg2))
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
        let coinColor: Color = st == .done ? K.gold : st == .lock ? K.lock : K.unit(n.unit)
        let fg: Color = st == .done ? K.goldInk : st == .lock ? K.lockInk : .white
        let uc = K.unit(n.unit)
        let ue = K.unitEdge(n.unit)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                switch n {
                case let .skill(_, id):
                    let sk = Curriculum.skill(id)
                    let lv = min(s.skillLv(id), Curriculum.levels)
                    let seen = s.skills[id]?.seen == true
                    SheetHead(color: coinColor, small: "Einheit \(n.unit + 1) · \(u.title)", title: sk.title, desc: sk.desc) {
                        SkillSymbol(skill: sk, size: 26, color: fg)
                    }
                    HStack(spacing: 10) {
                        Pips(lv: st == .done ? Curriculum.levels : lv, gold: st == .done, color: uc)
                        Text(st == .done ? "Gemeistert" : "Stufe \(lv) von \(Curriculum.levels)")
                            .font(rounded(14, .semibold)).foregroundColor(K.ink2)
                    }
                    .accessibilityElement(children: .combine)
                    switch st {
                    case .cur:
                        Button { run { store.startNode(k) } } label: {
                            HStack { Text(seen ? "Lektion \(lv + 1) starten" : "Mit der Lernkarte starten"); XPTag(xp: 10) }
                        }
                        .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                        if seen {
                            Button { run { store.showCard(id) } } label: { Label("Lernkarte ansehen", systemImage: "book.fill") }
                                .buttonStyle(GhostButtonStyle(fg: K.ink2))
                        }
                    case .done:
                        Button { run { store.practice(id) } } label: {
                            HStack { Label("Nochmal üben", systemImage: "arrow.clockwise"); XPTag(xp: 10) }
                        }
                        .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                        Button { run { store.showCard(id) } } label: { Label("Lernkarte ansehen", systemImage: "book.fill") }
                            .buttonStyle(GhostButtonStyle(fg: K.ink2))
                    case .lock:
                        Note(icon: "lock.fill", text: "Schließe zuerst die vorherigen Lektionen ab – oder überspringe Einheiten mit dem Einstufungstest.")
                        Button { run { store.showCard(id) } } label: { Label("Lernkarte vorab lesen", systemImage: "book.fill") }
                            .buttonStyle(GhostButtonStyle(fg: K.ink2))
                    }
                case .review:
                    SheetHead(color: coinColor, small: "Einheit \(n.unit + 1) · \(u.title)", title: "Tresor: \(u.title)",
                              desc: "Gemischte Wiederholung der ganzen Einheit – plus ein paar Aufgaben aus früheren Einheiten.") {
                        Image(systemName: st == .lock ? "lock.fill" : "lock.shield.fill").font(.system(size: 26, weight: .bold)).foregroundColor(fg)
                    }
                    switch st {
                    case .cur:
                        Button { run { store.startNode(k) } } label: { HStack { Text("Tresor öffnen"); XPTag(xp: 15) } }
                            .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                    case .done:
                        if let d = s.reviews[u.id], d.count == 10 {
                            Note(icon: "checkmark", text: "Geknackt am \(Day.long(d)).")
                        }
                        Button { run { store.startReview(n.unit) } } label: {
                            HStack { Label("Nochmal wiederholen", systemImage: "arrow.clockwise"); XPTag(xp: 15) }
                        }
                        .buttonStyle(ChunkyButtonStyle(color: uc, edge: ue))
                    case .lock:
                        Note(icon: "lock.fill", text: "Der Tresor öffnet sich, wenn alle Lektionen dieser Einheit geschafft sind.")
                    }
                }
            }
            .padding(20)
            .padding(.top, 8)
        }
        .background(K.bg)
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
        let range = from + 1 == target ? "Einheit \(from + 1)" : "den Einheiten \(from + 1) bis \(target)"
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SheetHead(color: K.unit(target), small: "Einstufungstest", title: "Direkt zu „\(u.title)“",
                          desc: "Aufgaben aus \(range). Mit höchstens 2 Fehlern wird alles davor freigeschaltet.") {
                    Image(systemName: "bolt.fill").font(.system(size: 26, weight: .bold)).foregroundColor(.white)
                }
                Button { run { store.startJump(target) } } label: { HStack { Text("Test starten"); XPTag(xp: 20) } }
                    .buttonStyle(ChunkyButtonStyle(color: K.unit(target), edge: K.unitEdge(target)))
                Button("Abbrechen") { dismiss() }
                    .buttonStyle(GhostButtonStyle(fg: K.ink2))
            }
            .padding(20)
            .padding(.top, 8)
        }
        .background(K.bg)
    }
}
