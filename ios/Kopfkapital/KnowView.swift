import KopfkapitalCore
import SwiftUI

// Wissen: Suche, alle Lernkarten und die Formelsammlung zum Nachschlagen.

private enum KnowPart: CaseIterable {
    case cards, formulas

    var title: String { self == .cards ? tr("Lernkarten") : tr("Formeln") }
}

/// Was der Tab vom Lernstand braucht, fertig gerechnet
private struct KnowData {
    /// Die schwächsten Themen (dieselben wie unter „Schwächen“ in der Statistik)
    let weak: [SkillStat]
    /// Einheiten, in denen noch etwas offen ist
    let unfinished: Set<Int>
}

struct KnowView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var memo = TabMemo<KnowData>()
    @State private var open: Set<Int> = []
    /// Abschnitte sind eingeblendet (nur beim ersten Erscheinen)
    @State private var shown = false
    @State private var part: KnowPart = Demo.scene == "formulas" ? .formulas : .cards
    @State private var query = Demo.scene == "search" ? tr("Zins") : ""
    /// Suchfeld hat die Tastatur
    @FocusState private var typing: Bool

    var body: some View {
        let d: KnowData? = memo.refresh(store, .know) { s, _ in
            KnowData(weak: s.weaknesses(2), unfinished: Set(Curriculum.nodes.filter { !s.nodeDone($0) }.map(\.unit)))
        }
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(tr("Wissen")).font(rounded(32)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                        .entrance(shown)
                    KnowSearchField(query: $query, typing: $typing)
                        .entrance(shown)
                    if query.contains(where: { !$0.isWhitespace }) {
                        KnowHits(query: query, onCard: card).equatable()
                    } else {
                        Picker(tr("Ansicht"), selection: $part.animation(Motion.fade)) {
                            ForEach(KnowPart.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .entrance(shown, index: 1)
                        switch part {
                        case .cards: if let d { cards(d, proxy).transition(Self.swap) }
                        case .formulas: KnowFormulas(onCard: card).equatable().transition(Self.swap)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(K.bg)
            .scrollDismissesKeyboard(.immediately)
            .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .onAppear {
                shown = true
                jump(proxy)
            }
            .onChange(of: store.knowOpen) { _ in jump(proxy) }
            .onChange(of: part) { _ in typing = false }
        }
    }

    /// Beim Umschalten blendet der neue Teil ein, der alte ist sofort weg
    private static let swap = AnyTransition.asymmetric(insertion: .opacity, removal: .identity)

    // Nicht „lazy“: Geschätzte Höhen würden das Scrollziel (siehe `jump`) verschieben
    private func cards(_ d: KnowData, _ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if !d.weak.isEmpty {
                SectionTitle(text: tr("Nochmal ansehen"))
                    .entrance(shown, index: 2)
                VStack(spacing: 0) {
                    ForEach(d.weak, id: \.id) { w in
                        KnowRow(id: w.id, detail: AttributedString(tr("zuletzt \(wholePercent(w.acc))\(NB)% richtig")), first: w.id == d.weak[0].id, onCard: card)
                    }
                }
                .modifier(KnowBox())
                .entrance(shown, index: 2)
                SectionTitle(text: tr("Alle Einheiten"))
                    .entrance(shown, index: 3)
            }
            ForEach(Curriculum.units.indices, id: \.self) { i in
                KnowUnitCards(i: i, done: !d.unfinished.contains(i), isOpen: open.contains(i),
                              onToggle: { toggle(i, proxy) }, onCard: card)
                    .equatable()
                    .entrance(shown, index: 3 + i)
                    .id("ku-\(i)")
            }
        }
    }

    private func card(_ id: String) {
        // Zweiter Tipp, während die Karte schon aufgeht: nichts tun
        guard store.screen == nil else { return }
        typing = false
        store.showCard(id)
    }

    /// Auf- oder zuklappen (die Animation setzt die Karte selbst, siehe KnowUnitCards)
    private func toggle(_ i: Int, _ proxy: ScrollViewProxy) {
        typing = false
        if open.contains(i) {
            _ = open.remove(i)
            return
        }
        _ = open.insert(i)
        // Ragt der Inhalt unten aus dem Bild, gleitet die Liste gerade so weit nach, dass er sichtbar ist
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard open.contains(i) else { return }
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { proxy.scrollTo("ku-\(i)") }
        }
    }

    /// Vom Lernpfad aus (Buch-Knopf): Einheit aufklappen und hinscrollen. Aufgeklappt wird ohne Animation –
    /// der Tab geht gerade erst auf, und die Liste ist sofort lang genug für das Scrollziel (letzte Einheiten).
    private func jump(_ proxy: ScrollViewProxy) {
        guard let i = store.knowOpen else { return }
        store.knowOpen = nil
        guard Curriculum.units.indices.contains(i) else { return }
        typing = false
        query = ""
        part = .cards
        _ = open.insert(i)
        // Erst nach dem Layout scrollen, damit das Ziel an der richtigen Stelle steht
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            if reduceMotion {
                proxy.scrollTo("ku-\(i)", anchor: .top)
            } else {
                withAnimation(Motion.smooth) { proxy.scrollTo("ku-\(i)", anchor: .top) }
            }
        }
    }
}

// MARK: Lernkarten einer Einheit

/// Aufklappbare Einheit. Einfache Werte + Equatable: wird bei fremden Store-Änderungen übersprungen.
private struct KnowUnitCards: View, Equatable {
    let i: Int
    let done: Bool
    let isOpen: Bool
    let onToggle: () -> Void
    let onCard: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated static func == (a: KnowUnitCards, b: KnowUnitCards) -> Bool {
        a.i == b.i && a.done == b.done && a.isOpen == b.isOpen
    }

    var body: some View {
        let u = Curriculum.units[i]
        // Inhalt blendet ein und rutscht dabei ein kleines Stück nach unten; die Karte schneidet ihn zu.
        // Beim Zuklappen ist er schnell weg, während die Karte sich schließt.
        let insert: AnyTransition = reduceMotion
            ? AnyTransition.opacity
            : AnyTransition.opacity.combined(with: AnyTransition.offset(y: -8))
        VStack(spacing: 0) {
            Button {
                withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { onToggle() }
            } label: {
                HStack(spacing: 12) {
                    KnowNumber(i: i)
                    Text(tr(u.title)).reading(17, .bold, .rounded).foregroundColor(K.ink).multilineTextAlignment(.leading)
                    Spacer()
                    if done {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(K.ok)
                            .accessibilityLabel(tr("geschafft"))
                    }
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
                    ForEach(u.skills, id: \.id) { sk in
                        KnowRow(id: sk.id, detail: AttributedString(tr(sk.desc)), onCard: onCard)
                    }
                }
                .transition(.asymmetric(insertion: insert, removal: AnyTransition.opacity.animation(Motion.fade)))
            }
        }
        .modifier(KnowBox())
    }
}

// MARK: Suche

private struct KnowSearchField: View {
    @Binding var query: String
    let typing: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(K.ink2)
                .accessibilityHidden(true)
            TextField(tr("Lernkarten durchsuchen"), text: $query, prompt: Text(tr("Thema, Formel oder Begriff")).foregroundColor(K.ink2))
                .reading(17)
                .foregroundColor(K.ink)
                .focused(typing)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(maxWidth: .infinity, minHeight: 45)
                .accessibilityLabel(tr("Lernkarten durchsuchen"))
            if !query.isEmpty {
                Button {
                    query = ""
                    typing.wrappedValue = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(K.ink3)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("Suche löschen"))
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 2)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(typing.wrappedValue ? K.pri : K.line, lineWidth: 1.5))
        .contentShape(Rectangle())
        .onTapGesture { typing.wrappedValue = true }
    }
}

/// Treffer zum Suchtext. Gesucht wird nur, wenn sich der Text ändert (Equatable).
private struct KnowHits: View, Equatable {
    let query: String
    let onCard: (String) -> Void

    nonisolated static func == (a: KnowHits, b: KnowHits) -> Bool { a.query == b.query }

    var body: some View {
        let hits = CardSearch.find(query)
        if hits.isEmpty {
            VStack(spacing: 10) {
                Taler(mood: .think, size: 88)
                Text(tr("Nichts gefunden")).font(rounded(22)).foregroundColor(K.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(tr("Versuch es mit einem kürzeren Wort, zum Beispiel „Zins“ oder „Rabatt“."))
                    .reading(16)
                    .foregroundColor(K.ink2)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 30)
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 0) {
                ForEach(hits) { h in
                    KnowRow(id: h.id, title: marked(h.title), detail: marked(h.text), formula: h.kind == .f, first: h.id == hits[0].id, onCard: onCard)
                }
            }
            .modifier(KnowBox())
            .accessibilityElement(children: .contain)
            .accessibilityLabel(counted(hits.count, "Treffer", "Treffer"))
        }
    }

    /// Fundstellen hervorheben
    private func marked(_ pieces: [SearchHit.Piece]) -> AttributedString {
        var out = AttributedString()
        for p in pieces {
            var t = AttributedString(p.text)
            if p.hit {
                t.backgroundColor = K.goldSoft
                t.foregroundColor = K.goldInk
            }
            out += t
        }
        return out
    }
}

// MARK: Formelsammlung

/// Alle Formeln auf einen Blick. Ändert sich nur mit der Sprache (dann entsteht der Tab neu): wird bei Store-Änderungen übersprungen.
private struct KnowFormulas: View, Equatable {
    let onCard: (String) -> Void

    nonisolated static func == (a: KnowFormulas, b: KnowFormulas) -> Bool { true }

    var body: some View {
        VStack(spacing: 12) {
            ForEach(FormulaGroup.all) { g in
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        KnowNumber(i: g.unit)
                        Text(tr(Curriculum.units[g.unit].title)).reading(17, .bold, .rounded).foregroundColor(K.ink)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    ForEach(g.topics) { t in topic(t, first: t.id == g.topics[0].id) }
                }
                .modifier(KnowBox())
            }
        }
    }

    private func topic(_ t: FormulaGroup.Topic, first: Bool) -> some View {
        let title = tr(Curriculum.skill(t.id).title)
        return Button { onCard(t.id) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).reading(13, .semibold, .rounded).foregroundColor(K.ink2)
                    ForEach(t.formulas, id: \.self) { KnowFormula(text: AttributedString($0)).reading(16, .bold, .rounded, digits: true) }
                }
                .foregroundColor(K.ink)
                Spacer(minLength: 0)
                KnowArrow()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .overlay(alignment: .top) { K.line.frame(height: 1).padding(.leading, first ? 0 : 14) }
        .accessibilityLabel(title + ": " + t.formulas.map(spoken).joined(separator: "; "))
    }
}

/// Formel: Passt sie nicht in eine Zeile, bricht sie nach dem ersten =, ≈ oder → um
private struct KnowFormula: View {
    let text: AttributedString

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(text)
            Text(broken).fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
    }

    private var broken: AttributedString {
        var t = text
        let signs = [" = ", " ≈ ", " → "].compactMap { t.range(of: $0) }
        guard let r = signs.min(by: { $0.lowerBound < $1.lowerBound }) else { return t }
        t.characters.replaceSubrange(t.characters.index(before: r.upperBound) ..< r.upperBound, with: "\n")
        return t
    }
}

// MARK: Bausteine

/// Zeile, die eine Lernkarte öffnet
private struct KnowRow: View {
    let id: String
    var title: AttributedString?
    let detail: AttributedString
    var formula = false
    /// Erste Zeile ihrer Karte: keine Linie darüber
    var first = false
    let onCard: (String) -> Void

    var body: some View {
        let sk = Curriculum.skill(id)
        let name = tr(sk.title)
        let said = String(detail.characters)
        Button { onCard(id) } label: {
            HStack(spacing: 12) {
                CoinBadge(skill: sk, size: 40, color: K.unit(sk.unit))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title ?? AttributedString(name)).reading(16, .bold, .rounded).foregroundColor(K.ink)
                    if formula {
                        KnowFormula(text: detail).reading(15, .bold, .rounded, digits: true).foregroundColor(K.ink)
                    } else {
                        Text(detail).reading(14).foregroundColor(K.ink2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                KnowArrow()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .overlay(alignment: .top) { if !first { K.line.frame(height: 1).padding(.leading, 66) } }
        .accessibilityLabel(name + ", " + (formula ? spoken(said) : said))
    }
}

private struct KnowArrow: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(K.ink3)
            .accessibilityHidden(true)
    }
}

/// Nummer einer Einheit
private struct KnowNumber: View {
    let i: Int

    var body: some View {
        Text("\(i + 1)")
            .font(rounded(16, .heavy))
            .foregroundColor(.white)
            .frame(width: 34, height: 34)
            .background(Circle().fill(K.unit(i)))
    }
}

private struct KnowBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
            // Rand innen (wird vom Zuschneiden nicht halbiert); Zuschneiden hält den Inhalt beim Auf- und Zuklappen in der Karte
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(K.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
