import KopfkapitalCore
import SwiftUI

// Lernkarte einer Fertigkeit: Erklärung, Formeln, Beispiele, Tipps, Tabellen.

struct CardView: View {
    @EnvironmentObject var store: Store
    let skill: Skill
    let intro: Bool
    /// Abschnitte sind eingeblendet (einmal beim Öffnen, kurz gestaffelt)
    @State private var shown = false
    /// Ein Knopf wurde schon gedrückt: Ein zweiter Tipp während des Ausblendens bleibt wirkungslos
    @State private var acted = false

    var body: some View {
        let title = tr(skill.title)
        let unit = tr("Einheit \(skill.unit + 1) · %a", tr(Curriculum.units[skill.unit].title))
        let uc = K.unit(skill.unit)
        let edge = K.unitEdge(skill.unit)
        // Sehr lange Wörter („Verteilungsrechnung“) passen neben der Münze nur etwas kleiner in eine Zeile
        let long = title.split(separator: " ").contains { $0.count >= 18 }
        let started = store.state.skillLv(skill.id) >= 1
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                // Großes Trefferfeld, damit das Kreuz auch einhändig gut zu treffen ist
                Button { act { store.closeCard() } } label: {
                    Image(systemName: intro ? "xmark" : "chevron.left")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(K.ink2)
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(tr("Schließen"))
                Text(intro ? tr("Neue Fertigkeit") : tr("Lernkarte"))
                    .font(rounded(17))
                    .foregroundColor(K.ink2)
                Spacer()
            }
            .padding(.horizontal, 6)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 14) {
                        CoinBadge(skill: skill, size: 72, color: uc)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(unit).reading(13, .semibold, .rounded).foregroundColor(K.ink3)
                            Text(title).font(rounded(long ? 25 : 28)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            Text(tr(skill.desc)).reading(16).foregroundColor(K.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.bottom, 4)
                    .entrance(shown)
                    ForEach(skill.card.indices, id: \.self) { k in
                        CardBlockView(block: skill.card[k], color: K.unitInk(skill.unit))
                            .entrance(shown, index: k + 1)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            // Knopf unten: fest, ohne Einblend-Animation und sofort antippbar
            Group {
                if intro {
                    Button(tr("Los geht’s")) { act { store.cardGo() } }
                        .buttonStyle(ChunkyButtonStyle(color: uc, edge: edge))
                } else if started {
                    Button { act { store.practice(skill.id) } } label: {
                        HStack { Label(tr("Jetzt üben"), systemImage: "dumbbell.fill"); XPTag(xp: 10) }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: uc, edge: edge))
                } else {
                    Button(tr("Schließen")) { act { store.closeCard() } }
                        .buttonStyle(GhostButtonStyle(fg: K.ink2))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(K.bg.ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { K.line.frame(height: 1) })
        }
        .background(K.bg.ignoresSafeArea())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onAppear { shown = true }
        // VoiceOver: Zwei-Finger-Geste „Zurück“ schließt die Karte
        .accessibilityAction(.escape) { act { store.closeCard() } }
    }

    /// Knopfaktion nur einmal ausführen. Ein schneller zweiter Tipp (während die Karte ausblendet)
    /// würde sonst z. B. die gerade gestartete Lektion wieder schließen.
    private func act(_ f: () -> Void) {
        guard !acted else { return }
        acted = true
        f()
        // Steht die Karte danach noch (Lektion konnte nicht starten), bleibt sie bedienbar
        if case .card = store.screen { acted = false }
    }
}

/// Baustein einer Lernkarte. Die Texte sind deutsch und werden hier übersetzt.
struct CardBlockView: View {
    let block: CardBlock
    let color: Color

    var body: some View {
        switch block {
        case let .p(text):
            let t = tr(text)
            Text(rich(t))
                .reading(17)
                .foregroundColor(K.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(spoken(t))
        case let .f(t):
            CardViewFormula(text: tr(t), color: color)
        case let .ex(q, steps):
            CardViewExample(question: tr(q), steps: steps.map { tr($0) }, color: color)
        case let .tip(text):
            let t = tr(text)
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(K.gold2)
                    .font(.system(size: 18))
                    .accessibilityHidden(true)
                Text(rich(t))
                    .reading(16)
                    .foregroundColor(K.ink)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.goldSoft))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("Tipp: %a", spoken(t)))
        case let .table(rows):
            CardViewTable(rows: rows.map { r in r.map { tr($0) } })
        }
    }
}

// MARK: Formel

/// Formel in einer Zeile – passt sie nicht, sauber umbrochen: links „Jahreszinsen =“, darunter die Rechnung.
private struct CardViewFormula: View {
    let text: String
    let color: Color

    var body: some View {
        let parts = cardViewSplitFormula(text)
        Group {
            if let parts {
                ViewThatFits(in: .horizontal) {
                    Text(rich(text))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    VStack(spacing: 3) {
                        Text(rich(parts.lhs))
                            .reading(16, .semibold, .rounded, digits: true)
                            .foregroundColor(K.ink2)
                        Text(rich(parts.rhs))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text(rich(text))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .reading(19, .bold, .rounded, digits: true)
        .foregroundColor(K.ink)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(color.opacity(0.45), lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Formel: %a", spoken(text)))
    }
}

private struct CardViewFormulaParts {
    let lhs: String
    let rhs: String
}

/// „Jahreszinsen = Kapital · Zinssatz : 100“ → „Jahreszinsen =“ und „Kapital · Zinssatz : 100“ (am ersten =, ≈ oder →)
private func cardViewSplitFormula(_ t: String) -> CardViewFormulaParts? {
    guard !t.contains("**") else { return nil }
    var best: Range<String.Index>?
    for sep in [" = ", " ≈ ", " → "] {
        guard let r = t.range(of: sep) else { continue }
        if let b = best, b.lowerBound <= r.lowerBound { continue }
        best = r
    }
    guard let r = best else { return nil }
    let lhs = String(t[..<r.lowerBound]).trimmingCharacters(in: .whitespaces)
    let rhs = String(t[r.upperBound...]).trimmingCharacters(in: .whitespaces)
    guard !lhs.isEmpty, !rhs.isEmpty else { return nil }
    let op = String(t[r]).trimmingCharacters(in: .whitespaces)
    return CardViewFormulaParts(lhs: lhs + " " + op, rhs: rhs)
}

// MARK: Beispiel

private struct CardViewExample: View {
    let question: String
    let steps: [String]
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("BEISPIEL"))
                .font(rounded(12, .heavy))
                .kerning(0.8)
                .foregroundColor(color)
                .accessibilityHidden(true)
            Text(question)
                .reading(17, .semibold, .rounded, digits: true)
                .foregroundColor(K.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(tr("Beispiel: %a", spoken(question)))
            VStack(alignment: .leading, spacing: 7) {
                ForEach(steps.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)")
                            .font(rounded(13, .heavy).monospacedDigit())
                            .foregroundColor(color)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(color.opacity(0.15)))
                        Text(steps[i])
                            .reading(16, digits: true)
                            .foregroundColor(K.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(tr("Schritt \(i + 1): %a", spoken(steps[i])))
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.leading, 18)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4).padding(.vertical, 12)
        }
    }
}

// MARK: Tabelle

/// Erste Spalte so breit wie nötig, letzte Spalte nimmt den Rest; feine Linien zwischen den Zeilen.
private struct CardViewTable: View {
    let rows: [[String]]

    var body: some View {
        Grid(alignment: Alignment(horizontal: .leading, vertical: .firstTextBaseline), horizontalSpacing: 16, verticalSpacing: 0) {
            ForEach(rows.indices, id: \.self) { r in
                let row = rows[r]
                let line: String = row.map(spoken).joined(separator: ": ")
                if r > 0 {
                    K.line
                        .frame(height: 1)
                        .gridCellUnsizedAxes(.horizontal)
                }
                GridRow {
                    ForEach(row.indices, id: \.self) { c in
                        CardViewTableCell(text: row[c], first: c == 0, last: c == row.count - 1, spoken: c == 0 ? line : nil)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(K.line, lineWidth: 1))
    }
}

private struct CardViewTableCell: View {
    let text: String
    let first: Bool
    let last: Bool
    /// Ganze Zeile für VoiceOver (nur an der ersten Zelle, die übrigen sind verborgen)
    let spoken: String?

    var body: some View {
        let maxW: CGFloat? = last ? CGFloat.infinity : nil
        Text(text)
            .reading(15, first ? .bold : .regular, first ? .rounded : .default, digits: true)
            .foregroundColor(K.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: maxW, alignment: .leading)
            .padding(.vertical, 9)
            .accessibilityHidden(spoken == nil)
            .accessibilityLabel(spoken ?? text)
    }
}
