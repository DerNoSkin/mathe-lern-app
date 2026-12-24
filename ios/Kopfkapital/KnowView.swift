import KopfkapitalCore
import SwiftUI

// Wissen: Spickzettel mit den wichtigsten Formeln und alle Lernkarten zum Nachschlagen.

private let CHEAT: [(String, String)] = [
    ("Prozentwert", "Grundwert · Prozentsatz : 100"),
    ("Grundwert", "Prozentwert · 100 : Prozentsatz"),
    ("Prozentsatz", "Prozentwert : Grundwert · 100"),
    ("Jahreszinsen", "K · p : 100"),
    ("Monatszinsen", "K · p · Monate : 1.200"),
    ("Tageszinsen (30/360)", "K · p · Tage : 36.000"),
    ("Zinsen über die Zinszahl", "(K · Tage : 100) : (360 : p)"),
    ("Brutto bei 19 % MwSt.", "Netto · 1,19"),
    ("Regel 72", "Verdopplung ≈ 72 : Zinssatz (Jahre)"),
    ("Annuität pro Jahr", "Darlehen · (Zins + Tilgung) : 100"),
    ("Devisen (Mengennotierung)", "Fremdwährung = Euro · Kurs"),
    ("Geld- oder Briefkurs?", "Kunde kauft Devisen → Geldkurs, verkauft → Briefkurs"),
    ("Skonto als Jahreszins (Überschlag)", "Skontosatz · 360 : (Zahlungsziel − Skontofrist)"),
    ("Ausgabepreis (Fonds)", "Rücknahmepreis + Ausgabeaufschlag"),
    ("Abgeltungsteuer", "(Ertrag − Freistellungsauftrag) : 4, dazu 5,5 % Soli auf die Steuer"),
    ("Eigenkapitalquote", "Eigenkapital : Bilanzsumme · 100"),
]

struct KnowView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var open: Set<Int> = []
    /// Abschnitte sind eingeblendet (nur beim ersten Erscheinen)
    @State private var shown = false

    var body: some View {
        // In einem Durchgang über den Lernpfad: Einheiten, in denen noch etwas offen ist
        let s = store.state
        let unfinished = Set(Curriculum.nodes.filter { !s.nodeDone($0) }.map(\.unit))
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Wissen").font(rounded(32)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                        .entrance(shown)
                    Text("Die wichtigsten Formeln und alle Lernkarten zum Nachschlagen.")
                        .font(.system(size: 16))
                        .foregroundColor(K.ink2)
                        .entrance(shown)
                    SectionTitle(text: "Spickzettel")
                        .entrance(shown, index: 1)
                    // Ändert sich nie: eigene Ansicht ohne Store, wird bei Store-Änderungen übersprungen
                    KnowCheatSheet()
                        .entrance(shown, index: 2)
                    SectionTitle(text: "Lernkarten")
                        .entrance(shown, index: 3)
                    ForEach(Curriculum.units.indices, id: \.self) { i in
                        KnowUnitCards(i: i, done: !unfinished.contains(i), isOpen: open.contains(i),
                                      onToggle: { toggle(i, proxy) },
                                      // Zweiter Tipp, während die Karte schon aufgeht: nichts tun
                                      onCard: { id in if store.screen == nil { store.showCard(id) } })
                            .equatable()
                            .entrance(shown, index: 4 + i)
                            .id("ku-\(i)")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(K.bg)
            .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
            .onAppear {
                shown = true
                jump(proxy)
            }
            .onChange(of: store.knowOpen) { _ in jump(proxy) }
        }
    }

    /// Auf- oder zuklappen (die Animation setzt die Karte selbst, siehe KnowUnitCards)
    private func toggle(_ i: Int, _ proxy: ScrollViewProxy) {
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

// MARK: Spickzettel

private struct KnowCheatSheet: View {
    var body: some View {
        // Nicht „lazy“: Geschätzte Höhen würden das Scrollziel der Lernkarten darunter verschieben
        VStack(spacing: 10) {
            ForEach(CHEAT.indices, id: \.self) { i in
                KnowCheatCard(title: CHEAT[i].0, formula: CHEAT[i].1)
            }
        }
    }
}

private struct KnowCheatCard: View {
    let title: String
    let formula: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            // Etwas dunkler als zuvor: besser lesbar (auch im Dunkelmodus)
            Text(title).font(rounded(13, .semibold)).foregroundColor(K.ink2)
            Text(formula)
                .font(rounded(18).monospacedDigit())
                .foregroundColor(K.ink)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 13)
        .padding(.leading, 18)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2).fill(K.gold).frame(width: 4).padding(.vertical, 12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + ": " + knowSpoken(formula))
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
        let uc = K.unit(i)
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
                    Text("\(i + 1)")
                        .font(rounded(16, .heavy))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(uc))
                    Text(u.title).font(rounded(17)).foregroundColor(K.ink).multilineTextAlignment(.leading)
                    Spacer()
                    if done {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(K.ok)
                            .accessibilityLabel("geschafft")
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
            .accessibilityValue(isOpen ? "aufgeklappt" : "zugeklappt")
            .accessibilityHint(isOpen ? "Zuklappen" : "Aufklappen")
            if isOpen {
                VStack(spacing: 0) {
                    ForEach(u.skills, id: \.id) { sk in
                        Button { onCard(sk.id) } label: {
                            HStack(spacing: 12) {
                                CoinBadge(skill: sk, size: 40, color: uc)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sk.title).font(rounded(16)).foregroundColor(K.ink)
                                    Text(sk.desc).font(.system(size: 14)).foregroundColor(K.ink2).lineLimit(2)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(K.ink3)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .overlay(alignment: .top) { K.line.frame(height: 1).padding(.leading, 66) }
                    }
                }
                .transition(.asymmetric(insertion: insert, removal: AnyTransition.opacity.animation(Motion.fade)))
            }
        }
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
        // Rand innen (wird vom Zuschneiden nicht halbiert); Zuschneiden hält den Inhalt beim Auf- und Zuklappen in der Karte
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(K.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: VoiceOver

/// Rechenzeichen für VoiceOver aussprechbar machen („·“ → „mal“, „:“ → „geteilt durch“ …)
private func knowSpoken(_ s: String) -> String {
    var t = " " + s + " "
    let pairs: [(String, String)] = [
        (" · ", " mal "), (" : ", " geteilt durch "), (" − ", " minus "), (" ≈ ", " ungefähr "), (" → ", ", also "),
    ]
    for p in pairs {
        t = t.replacingOccurrences(of: p.0, with: p.1)
    }
    return t.trimmingCharacters(in: .whitespaces)
}
