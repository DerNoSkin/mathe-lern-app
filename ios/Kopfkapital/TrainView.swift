import KopfkapitalCore
import SwiftUI

// Training: Tagestraining, Blitzrunde, Schwächen und gezieltes Üben einzelner Fertigkeiten.

struct TrainView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Karten sind eingeblendet (nur beim ersten Erscheinen des Tabs)
    @State private var appeared = false

    var body: some View {
        let s = store.state
        let started = s.startedSkills
        let startedSet = Set(started)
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
                    .modifier(TrainAppear(shown: appeared, index: 0, reduceMotion: reduceMotion))
                } else {
                    Text("Wiederhole, was du gelernt hast – so bleibt dein Kopfkapital frisch.")
                        .font(.system(size: 16))
                        .foregroundColor(K.ink2)
                    TrainCard(icon: "target", title: "Tagestraining", text: "10 gemischte Aufgaben. Was dir schwerfällt, kommt öfter dran.",
                              tag: "+10 XP", color: K.pri, edge: K.pri2) { start { store.startDaily() } }
                        .modifier(TrainAppear(shown: appeared, index: 0, reduceMotion: reduceMotion))
                    TrainCard(icon: "bolt.fill", title: "Blitzrunde", text: "60 Sekunden – so viele Aufgaben wie möglich.",
                              tag: s.blitzBest > 0 ? "Rekord \(s.blitzBest)" : "Neu", color: K.gold, edge: K.gold2, fg: Color(hex: "#3d2a00")) { start { store.startBlitz() } }
                        .modifier(TrainAppear(shown: appeared, index: 1, reduceMotion: reduceMotion))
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
                        .modifier(TrainAppear(shown: appeared, index: 2, reduceMotion: reduceMotion))
                    }
                    SectionTitle(text: "Gezielt üben", trailing: "Trefferquote")
                    ForEach(Curriculum.units.indices, id: \.self) { i in
                        let ids = Curriculum.units[i].skills.map(\.id).filter { startedSet.contains($0) }
                        if !ids.isEmpty {
                            Text("Einheit \(i + 1) · \(Curriculum.units[i].title)")
                                .font(rounded(15, .semibold))
                                .foregroundColor(K.ink3)
                                .padding(.top, 6)
                                .accessibilityAddTraits(.isHeader)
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
        .onAppear {
            if !appeared { appeared = true }
        }
    }

    /// Nur starten, wenn gerade nichts anderes im Vollbild läuft (schneller Doppeltipp startet sonst zweimal)
    private func start(_ f: () -> Void) {
        guard store.screen == nil else { return }
        f()
    }

    private func weakSkills(_ s: AppState, _ started: [String]) -> [String] {
        func rate(_ id: String) -> Double {
            let k = s.skills[id] ?? SkillProgress()
            return k.t > 0 ? Double(k.c) / Double(k.t) : 1
        }
        return Array(started.filter { (s.skills[$0]?.t ?? 0) >= 5 && rate($0) < 0.8 }.sorted { rate($0) < rate($1) }.prefix(3))
    }
}

/// Dezentes Einblenden beim ersten Erscheinen, leicht gestaffelt; bei „Bewegung reduzieren“ nur Überblendung.
/// Der Zustand springt sofort um – Knöpfe sind also gleich antippbar, nur das Bild läuft nach.
private struct TrainAppear: ViewModifier {
    let shown: Bool
    let index: Int
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let delay: Double = 0.04 + 0.06 * Double(index)
        let anim: Animation = reduceMotion
            ? Animation.easeOut(duration: 0.2)
            : Animation.spring(response: 0.45, dampingFraction: 0.82).delay(delay)
        let dy: CGFloat = (shown || reduceMotion) ? 0 : 16
        content
            .opacity(shown ? 1 : 0)
            .offset(y: dy)
            .animation(anim, value: shown)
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
                    .accessibilityHidden(true)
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
        let anim: Animation = reduceMotion
            ? Animation.easeOut(duration: 0.08)
            : (p ? Animation.spring(response: 0.2, dampingFraction: 0.8) : Animation.spring(response: 0.34, dampingFraction: 0.55))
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

/// Zeile einer Fertigkeit mit Trefferquote (zum Üben antippen)
struct SkillRow: View {
    @EnvironmentObject var store: Store
    let id: String

    var body: some View {
        let k = store.state.skills[id] ?? SkillProgress()
        // Inhalt mit einfachen Werten: wird bei fremden Änderungen am Store übersprungen
        TrainSkillRowBody(id: id, c: k.c, t: k.t, action: {
            guard store.screen == nil else { return }
            store.practice(id)
        })
        .equatable()
    }
}

private struct TrainSkillRowBody: View, Equatable {
    let id: String
    let c: Int
    let t: Int
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Balken füllt sich beim ersten Erscheinen
    @State private var filled = false

    nonisolated static func == (a: TrainSkillRowBody, b: TrainSkillRowBody) -> Bool {
        a.id == b.id && a.c == b.c && a.t == b.t
    }

    var body: some View {
        let sk = Curriculum.skill(id)
        let uc = K.unit(sk.unit)
        let acc: Int? = t > 0 ? Int(jsRound(100 * Double(c) / Double(t))) : nil
        let accText: String = acc.map { "\($0)\u{00A0}%" } ?? "–"
        let rate: Double = filled ? Double(acc ?? 0) / 100 : 0
        Button(action: action) {
            HStack(spacing: 12) {
                CoinBadge(skill: sk, size: 40, color: uc)
                VStack(alignment: .leading, spacing: 6) {
                    Text(sk.title).font(rounded(16)).foregroundColor(K.ink).lineLimit(2)
                    Meter(value: rate, color: uc, height: 8)
                }
                Text(accText)
                    .font(rounded(15).monospacedDigit())
                    .foregroundColor(K.ink2)
                    .frame(width: 52, alignment: .trailing)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.line, lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(sk.title), Trefferquote \(acc.map { "\($0) Prozent" } ?? "noch keine")")
        .accessibilityHint("Zum Üben antippen")
        .onAppear { fill() }
    }

    private func fill() {
        guard !filled else { return }
        if reduceMotion {
            // Ohne Füll-Animation (Meter animiert sonst selbst)
            var tr = Transaction()
            tr.disablesAnimations = true
            withTransaction(tr) { filled = true }
        } else {
            // Kurz nach dem Einblenden der Karten füllen sich die Balken
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { filled = true }
        }
    }
}
