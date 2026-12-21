import KopfkapitalCore
import SwiftUI

// Lernkarte einer Fertigkeit: Erklärung, Formeln, Beispiele, Tipps, Tabellen.

struct CardView: View {
    @EnvironmentObject var store: Store
    let skill: Skill
    let intro: Bool

    var body: some View {
        let u = Curriculum.units[skill.unit]
        let uc = K.unit(skill.unit)
        let started = store.state.skillLv(skill.id) >= 1
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button { store.closeCard() } label: {
                    Image(systemName: intro ? "xmark" : "chevron.left")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(K.ink3)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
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
                    ForEach(Array(skill.card.enumerated()), id: \.offset) { _, b in
                        CardBlockView(block: b, color: uc)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            Group {
                if intro {
                    Button("Los geht’s") { store.cardGo() }
                        .buttonStyle(ChunkyButtonStyle(color: uc, edge: K.unitEdge(skill.unit)))
                } else if started {
                    Button { store.practice(skill.id) } label: {
                        HStack { Label("Jetzt üben", systemImage: "dumbbell.fill"); XPTag(xp: 10) }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: uc, edge: K.unitEdge(skill.unit)))
                } else {
                    Button("Schließen") { store.closeCard() }
                        .buttonStyle(GhostButtonStyle(fg: K.ink2))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(K.bg.ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { K.line.frame(height: 1) })
        }
        .background(K.bg.ignoresSafeArea())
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
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        case let .f(t):
            Text(rich(t))
                .font(rounded(19))
                .foregroundColor(K.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color.opacity(0.1)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(color.opacity(0.45), lineWidth: 2))
        case let .ex(q, steps):
            VStack(alignment: .leading, spacing: 8) {
                Text("BEISPIEL").font(rounded(12, .heavy)).foregroundColor(color)
                Text(q).font(rounded(17, .semibold)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(i + 1).").font(rounded(15)).foregroundColor(K.ink3)
                            Text(s).font(.system(size: 16)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4).padding(.vertical, 12)
            }
        case let .tip(t):
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb.fill").foregroundColor(K.gold2).font(.system(size: 18))
                Text(rich(t)).font(.system(size: 16)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.goldSoft))
        case let .table(rows):
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { c, cell in
                            Text(cell)
                                .font(c == 0 ? rounded(15, .semibold) : .system(size: 15))
                                .foregroundColor(K.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(r % 2 == 0 ? K.bg2 : K.bg)
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(K.line, lineWidth: 1))
        }
    }
}
