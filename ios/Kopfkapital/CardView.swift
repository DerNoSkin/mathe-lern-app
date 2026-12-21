import KopfkapitalCore
import SwiftUI

// Lernkarte einer Fertigkeit: Erklärung, Formeln, Beispiele, Tipps, Tabellen.

struct CardView: View {
    @EnvironmentObject var store: Store
    let skill: Skill
    let intro: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Blöcke sind eingeblendet (einmal beim Öffnen, kurz gestaffelt)
    @State private var shown = false
    /// Ein Knopf wurde schon gedrückt: Ein zweiter Tipp während des Ausblendens bleibt wirkungslos
    @State private var acted = false

    var body: some View {
        let u = Curriculum.units[skill.unit]
        let uc = K.unit(skill.unit)
        let edge = K.unitEdge(skill.unit)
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
                .accessibilityLabel("Schließen")
                Text(intro ? "Neue Fertigkeit" : "Lernkarte")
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
                            Text("Einheit \(skill.unit + 1) · \(u.title)").font(rounded(13, .semibold)).foregroundColor(K.ink3)
                            Text(skill.title).font(rounded(28)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            Text(skill.desc).font(.system(size: 16)).foregroundColor(K.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.bottom, 4)
                    ForEach(skill.card.indices, id: \.self) { k in
                        CardBlockView(block: skill.card[k], color: uc)
                            .modifier(CardViewAppear(shown: shown, index: k, reduceMotion: reduceMotion))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            // Knopf unten: fest, ohne Einblend-Animation und sofort antippbar
            Group {
                if intro {
                    Button("Los geht’s") { act { store.cardGo() } }
                        .buttonStyle(ChunkyButtonStyle(color: uc, edge: edge))
                } else if started {
                    Button { act { store.practice(skill.id) } } label: {
                        HStack { Label("Jetzt üben", systemImage: "dumbbell.fill"); XPTag(xp: 10) }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: uc, edge: edge))
                } else {
                    Button("Schließen") { act { store.closeCard() } }
                        .buttonStyle(GhostButtonStyle(fg: K.ink2))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(K.bg.ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { K.line.frame(height: 1) })
        }
        .background(K.bg.ignoresSafeArea())
        .onAppear {
            if !shown { shown = true }
        }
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

/// Block erscheint beim Öffnen der Karte kurz gestaffelt (nur einmal); bei „Bewegung reduzieren“ nur Überblendung.
private struct CardViewAppear: ViewModifier {
    let shown: Bool
    let index: Int
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let delay: Double = 0.05 + 0.06 * Double(min(index, 6))
        let anim: Animation = reduceMotion
            ? Animation.easeOut(duration: 0.2)
            : Animation.spring(response: 0.42, dampingFraction: 0.84).delay(delay)
        let dy: CGFloat = (shown || reduceMotion) ? 0 : 14
        content
            .opacity(shown ? 1 : 0)
            .offset(y: dy)
            .animation(anim, value: shown)
    }
}

struct CardBlockView: View {
    let block: CardBlock
    let color: Color

    var body: some View {
        switch block {
        case let .p(t):
            Text(rich(t))
                .font(.system(size: 17))
                .foregroundColor(K.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(cardViewSpoken(t))
        case let .f(t):
            CardViewFormula(text: t, color: color)
        case let .ex(q, steps):
            CardViewExample(question: q, steps: steps, color: color)
        case let .tip(t):
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(K.gold2)
                    .font(.system(size: 18))
                    .accessibilityHidden(true)
                Text(rich(t))
                    .font(.system(size: 16))
                    .foregroundColor(K.ink)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.goldSoft))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tipp: " + cardViewSpoken(t))
        case let .table(rows):
            CardViewTable(rows: rows)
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
                            .font(rounded(16, .semibold).monospacedDigit())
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
        .font(rounded(19).monospacedDigit())
        .foregroundColor(K.ink)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(color.opacity(0.45), lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Formel: " + cardViewSpoken(text))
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
            Text("BEISPIEL")
                .font(rounded(12, .heavy))
                .kerning(0.8)
                .foregroundColor(color)
                .accessibilityHidden(true)
            Text(question)
                .font(rounded(17, .semibold).monospacedDigit())
                .foregroundColor(K.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Beispiel: " + cardViewSpoken(question))
            VStack(alignment: .leading, spacing: 7) {
                ForEach(steps.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)")
                            .font(rounded(13, .heavy).monospacedDigit())
                            .foregroundColor(color)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(color.opacity(0.15)))
                        Text(steps[i])
                            .font(.system(size: 16).monospacedDigit())
                            .foregroundColor(K.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Schritt \(i + 1): " + cardViewSpoken(steps[i]))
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
                let spoken: String = row.map { cardViewSpoken($0) }.joined(separator: ": ")
                if r > 0 {
                    K.line
                        .frame(height: 1)
                        .gridCellUnsizedAxes(.horizontal)
                }
                GridRow {
                    ForEach(row.indices, id: \.self) { c in
                        CardViewTableCell(text: row[c], first: c == 0, last: c == row.count - 1, spoken: c == 0 ? spoken : nil)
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
        let font: Font = first ? rounded(15, .bold).monospacedDigit() : Font.system(size: 15).monospacedDigit()
        let maxW: CGFloat? = last ? CGFloat.infinity : nil
        Text(text)
            .font(font)
            .foregroundColor(K.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: maxW, alignment: .leading)
            .padding(.vertical, 9)
            .accessibilityHidden(spoken == nil)
            .accessibilityLabel(spoken ?? text)
    }
}

// MARK: VoiceOver

/// Rechenzeichen für VoiceOver aussprechbar machen („·“ → „mal“, „:“ → „geteilt durch“ …), **fett** entfernen.
private func cardViewSpoken(_ s: String) -> String {
    var t = " " + s.replacingOccurrences(of: "**", with: "") + " "
    let pairs: [(String, String)] = [
        (" · ", " mal "), (" : ", " geteilt durch "), (" − ", " minus "), (" ≈ ", " ungefähr "),
        (" → ", ", also "), ("ⁿ", " hoch n"), ("₁", " 1"), ("₂", " 2"),
    ]
    for p in pairs {
        t = t.replacingOccurrences(of: p.0, with: p.1)
    }
    return t.trimmingCharacters(in: .whitespaces)
}
