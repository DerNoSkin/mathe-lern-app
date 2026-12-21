import KopfkapitalCore
import SwiftUI

// Training: Tagestraining, Blitzrunde, Schwächen und gezieltes Üben einzelner Fertigkeiten.

struct TrainView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let s = store.state
        let started = s.startedSkills
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Training").font(rounded(32)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                if started.isEmpty {
                    VStack(spacing: 12) {
                        Taler(mood: .think, size: 120)
                        Text("Noch nichts zu trainieren").font(rounded(22)).foregroundColor(K.ink)
                        Text("Schließe deine erste Lektion ab – dann kannst du hier gemischt wiederholen und dich in der Blitzrunde messen.")
                            .font(.system(size: 16))
                            .foregroundColor(K.ink2)
                            .multilineTextAlignment(.center)
                        Button("Zur ersten Lektion") { store.tab = .learn }
                            .buttonStyle(ChunkyButtonStyle())
                            .padding(.top, 6)
                    }
                    .padding(.top, 30)
                    .frame(maxWidth: .infinity)
                } else {
                    Text("Wiederhole, was du gelernt hast – so bleibt dein Kopfkapital frisch.")
                        .font(.system(size: 16))
                        .foregroundColor(K.ink2)
                    TrainCard(icon: "target", title: "Tagestraining", text: "10 gemischte Aufgaben. Was dir schwerfällt, kommt öfter dran.",
                              tag: "+10 XP", color: K.pri, edge: K.pri2) { store.startDaily() }
                    TrainCard(icon: "bolt.fill", title: "Blitzrunde", text: "60 Sekunden – so viele Aufgaben wie möglich.",
                              tag: s.blitzBest > 0 ? "Rekord \(s.blitzBest)" : "Neu", color: K.gold, edge: K.gold2, fg: Color(hex: "#3d2a00")) { store.startBlitz() }
                    let weak = weakSkills(s, started)
                    if !weak.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Hier lohnt sich Übung", systemImage: "exclamationmark.triangle.fill")
                                .font(rounded(17))
                                .foregroundColor(K.badInk)
                            ForEach(weak, id: \.self) { SkillRow(id: $0) }
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(K.badSoft))
                    }
                    SectionTitle(text: "Gezielt üben", trailing: "Trefferquote")
                    ForEach(Curriculum.units.indices, id: \.self) { i in
                        let ids = Curriculum.units[i].skills.map(\.id).filter { started.contains($0) }
                        if !ids.isEmpty {
                            Text("Einheit \(i + 1) · \(Curriculum.units[i].title)")
                                .font(rounded(15, .semibold))
                                .foregroundColor(K.ink3)
                                .padding(.top, 6)
                            ForEach(ids, id: \.self) { SkillRow(id: $0) }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(K.bg)
        .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
    }

    private func weakSkills(_ s: AppState, _ started: [String]) -> [String] {
        func rate(_ id: String) -> Double {
            let k = s.skills[id] ?? SkillProgress()
            return k.t > 0 ? Double(k.c) / Double(k.t) : 1
        }
        return Array(started.filter { (s.skills[$0]?.t ?? 0) >= 5 && rate($0) < 0.8 }.sorted { rate($0) < rate($1) }.prefix(3))
    }
}

private struct TrainCard: View {
    let icon: String
    let title: String
    let text: String
    let tag: String
    let color: Color
    let edge: Color
    var fg: Color = .white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .bold))
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(Color.white.opacity(0.18)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(rounded(20))
                    Text(text).font(.system(size: 15)).opacity(0.9).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Text(tag)
                    .font(rounded(13, .heavy))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.22)))
            }
            .foregroundColor(fg)
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(CardPressStyle(color: color, edge: edge))
    }
}

/// Farbige Karte mit Kante, gibt beim Drücken nach
struct CardPressStyle: ButtonStyle {
    let color: Color
    let edge: Color

    func makeBody(configuration: Configuration) -> some View {
        let p = configuration.isPressed
        configuration.label
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(color))
            .offset(y: p ? 4 : 0)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(edge).offset(y: 4))
            .padding(.bottom, 4)
            .animation(.easeOut(duration: 0.08), value: p)
    }
}

/// Zeile einer Fertigkeit mit Trefferquote (zum Üben antippen)
struct SkillRow: View {
    @EnvironmentObject var store: Store
    let id: String

    var body: some View {
        let sk = Curriculum.skill(id)
        let k = store.state.skills[id] ?? SkillProgress()
        let acc: Int? = k.t > 0 ? Int(jsRound(100 * Double(k.c) / Double(k.t))) : nil
        Button { store.practice(id) } label: {
            HStack(spacing: 12) {
                CoinBadge(skill: sk, size: 40, color: K.unit(sk.unit))
                VStack(alignment: .leading, spacing: 6) {
                    Text(sk.title).font(rounded(16)).foregroundColor(K.ink).lineLimit(2)
                    Meter(value: Double(acc ?? 0) / 100, color: K.unit(sk.unit), height: 8)
                }
                Text(acc.map { "\($0)\u{00A0}%" } ?? "–")
                    .font(rounded(15))
                    .foregroundColor(K.ink2)
                    .frame(width: 52, alignment: .trailing)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(K.line, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(sk.title), Trefferquote \(acc.map { "\($0) Prozent" } ?? "noch keine")")
        .accessibilityHint("Zum Üben antippen")
    }
}
