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
]

struct KnowView: View {
    @EnvironmentObject var store: Store
    @State private var open: Set<Int> = []

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Wissen").font(rounded(32)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                    Text("Die wichtigsten Formeln und alle Lernkarten zum Nachschlagen.")
                        .font(.system(size: 16))
                        .foregroundColor(K.ink2)
                    SectionTitle(text: "Spickzettel")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 10)], spacing: 10) {
                        ForEach(CHEAT.indices, id: \.self) { i in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(CHEAT[i].0).font(rounded(13, .semibold)).foregroundColor(K.ink3)
                                Text(CHEAT[i].1).font(rounded(17)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
                            .overlay(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2).fill(K.gold).frame(width: 4).padding(.vertical, 12)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    SectionTitle(text: "Lernkarten")
                    ForEach(Curriculum.units.indices, id: \.self) { i in
                        UnitCards(i: i, isOpen: Binding(get: { open.contains(i) }, set: { v in
                            if v { open.insert(i) } else { open.remove(i) }
                        }))
                        .id("ku-\(i)")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(K.bg)
            .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
            .onAppear { jump(proxy) }
            .onChange(of: store.knowOpen) { _ in jump(proxy) }
        }
    }

    /// Vom Lernpfad aus (Buch-Knopf): Einheit aufklappen und hinscrollen
    private func jump(_ proxy: ScrollViewProxy) {
        guard let i = store.knowOpen else { return }
        store.knowOpen = nil
        open.insert(i)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo("ku-\(i)", anchor: .top) }
        }
    }
}

private struct UnitCards: View {
    @EnvironmentObject var store: Store
    let i: Int
    @Binding var isOpen: Bool

    var body: some View {
        let u = Curriculum.units[i]
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { isOpen.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Text("\(i + 1)")
                        .font(rounded(16, .heavy))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(K.unit(i)))
                    Text(u.title).font(rounded(17)).foregroundColor(K.ink).multilineTextAlignment(.leading)
                    Spacer()
                    if store.state.unitDone(i) {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(K.ok)
                            .accessibilityLabel("geschafft")
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(K.ink3)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint(isOpen ? "Zuklappen" : "Aufklappen")
            if isOpen {
                VStack(spacing: 0) {
                    ForEach(u.skills, id: \.id) { sk in
                        Button { store.showCard(sk.id) } label: {
                            HStack(spacing: 12) {
                                CoinBadge(skill: sk, size: 40, color: K.unit(i))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sk.title).font(rounded(16)).foregroundColor(K.ink)
                                    Text(sk.desc).font(.system(size: 14)).foregroundColor(K.ink2).lineLimit(2)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundColor(K.ink3)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .overlay(alignment: .top) { K.line.frame(height: 1).padding(.leading, 66) }
                    }
                }
                .transition(.opacity)
            }
        }
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(K.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
