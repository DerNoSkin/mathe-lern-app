import KopfkapitalCore
import SwiftUI

// Training: Tagestraining, Blitzrunde, Schwächen und gezieltes Üben einzelner Fertigkeiten.

/// Alles, was der Tab zeigt, fertig gerechnet
private struct TrainData {
    /// Fertigkeit mit der Trefferquote der letzten Antworten in Prozent (nil: noch keine Antwort)
    struct Row: Identifiable {
        let id: String
        let acc: Int?
    }

    struct Section: Identifiable {
        /// Nummer der Einheit
        let id: Int
        let rows: [Row]
    }

    let blitzBest: Int
    /// Bestes Ergebnis der Probeprüfung (nil: noch zu wenige Themen begonnen)
    let examBest: Int?
    let openMistakes: Int
    let weak: [Row]
    /// Einheiten mit mindestens einer begonnenen Fertigkeit
    let sections: [Section]

    init(_ s: AppState) {
        blitzBest = s.blitzBest
        openMistakes = s.openMistakes
        let row = { (id: String) -> Row in Row(id: id, acc: s.skills[id]?.currentAcc.map { wholePercent($0) }) }
        // Dieselben Themen wie unter „Schwächen“ in der Statistik (nach den letzten Antworten)
        weak = s.weaknesses(3).map { row($0.id) }
        let started = Set(s.startedSkills)
        examBest = started.count >= LessonSession.examTopics ? s.examBest : nil
        sections = Curriculum.units.indices.compactMap { i -> Section? in
            let ids = Curriculum.units[i].skills.map(\.id).filter { started.contains($0) }
            return ids.isEmpty ? nil : Section(id: i, rows: ids.map(row))
        }
    }
}

struct TrainView: View {
    @EnvironmentObject var store: Store
    @State private var memo = TabMemo<TrainData>()

    var body: some View {
        let d: TrainData? = memo.refresh(store, .train) { s, _ in TrainData(s) }
        TrainPage(rev: memo.rev, d: d, store: store)
            .equatable()
    }
}

/// Inhalt des Tabs: wird nur neu aufgebaut, wenn neu gerechnet wurde (nicht bei Hinweisen, Tab-Wechseln, Vollbild)
private struct TrainPage: View, Equatable {
    let rev: Int
    let d: TrainData?
    let store: Store
    /// Karten sind eingeblendet (nur beim ersten Erscheinen des Tabs)
    @State private var appeared = false

    nonisolated static func == (a: TrainPage, b: TrainPage) -> Bool { a.rev == b.rev }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Training").font(rounded(32)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                if let d {
                    if d.sections.isEmpty {
                        empty.entrance(appeared)
                    } else {
                        content(d)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(K.bg)
        .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
        .onAppear { appeared = true }
    }

    private var empty: some View {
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
    }

    @ViewBuilder
    private func content(_ d: TrainData) -> some View {
        Text("Wiederhole, was du gelernt hast – so bleibt dein Kopfkapital frisch.")
            .font(.system(size: 16))
            .foregroundColor(K.ink2)
        TrainCard(icon: "target", title: "Tagestraining", text: "10 gemischte Aufgaben. Was dir schwerfällt, kommt öfter dran.",
                  tag: "+10 XP", color: K.pri, edge: K.pri2) { start { store.startDaily() } }
            .entrance(appeared, index: 0)
        TrainCard(icon: "bolt.fill", title: "Blitzrunde", text: "60 Sekunden – so viele Aufgaben wie möglich.",
                  tag: d.blitzBest > 0 ? "Rekord \(d.blitzBest)" : "Neu", color: K.gold, edge: K.gold2, fg: Color(hex: "#3d2a00")) { start { store.startBlitz() } }
            .entrance(appeared, index: 1)
        if let best = d.examBest {
            TrainCard(icon: "graduationcap.fill", title: "Probeprüfung", text: "20 Aufgaben aus allem, was du gelernt hast. Die Note kommt am Ende.",
                      tag: best > 0 ? "Rekord \(best)" : "Neu", color: K.unit(1), edge: K.unitEdge(1)) { start { store.startExam() } }
                .entrance(appeared, index: 2)
        }
        // Offene Fehler ändern sich nur im Vollbild: Beim Zurückkehren ist die Kachel schon da oder schon weg,
        // ohne dass sichtbar etwas verrutscht. Violett wie Einheit 4 (weiße Schrift 7:1, im Abzeichen 4,6:1).
        if d.openMistakes > 0 {
            TrainCard(icon: "arrow.counterclockwise", title: "Fehler wiederholen", text: "Neue Aufgaben genau von der Art, die zuletzt falsch war.",
                      tag: "\(d.openMistakes) offen", color: K.unit(3), edge: K.unitEdge(3)) { start { store.startMistakes() } }
                .entrance(appeared, index: 3)
        }
        if !d.weak.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("Hier lohnt sich Übung", systemImage: "exclamationmark.triangle.fill")
                    .font(rounded(17))
                    .foregroundColor(K.badInk)
                rows(d.weak)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(K.badSoft))
            .entrance(appeared, index: 4)
        }
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Gezielt üben", trailing: "zuletzt richtig")
            ForEach(d.sections) { u in
                Text("Einheit \(u.id + 1) · \(Curriculum.units[u.id].title)")
                    .font(rounded(15, .semibold))
                    .foregroundColor(K.ink3)
                    .padding(.top, 6)
                    .accessibilityAddTraits(.isHeader)
                rows(u.rows)
            }
        }
        .entrance(appeared, index: 5)
    }

    private func rows(_ list: [TrainData.Row]) -> some View {
        ForEach(list) { r in
            SkillRow(id: r.id, acc: r.acc) { start { store.practice(r.id) } }
                .equatable()
        }
    }

    /// Nur starten, wenn gerade nichts anderes im Vollbild läuft (schneller Doppeltipp startet sonst zweimal)
    private func start(_ f: () -> Void) {
        guard store.screen == nil else { return }
        f()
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
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(tag)
                    .font(rounded(13, .heavy))
                    .lineLimit(1)
                    .fixedSize()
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
        let anim: Animation = p ? Motion.press : Motion.pick(Motion.release, reduceMotion)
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

/// Zeile einer Fertigkeit mit aktueller Trefferquote (zum Üben antippen)
private struct SkillRow: View, Equatable {
    let id: String
    /// Trefferquote der letzten Antworten in Prozent (nil: noch keine Antwort)
    let acc: Int?
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Balken füllt sich beim ersten Erscheinen
    @State private var filled = false

    nonisolated static func == (a: SkillRow, b: SkillRow) -> Bool { a.id == b.id && a.acc == b.acc }

    var body: some View {
        let sk = Curriculum.skill(id)
        let uc = K.unit(sk.unit)
        let accText: String = acc.map { "\($0)\u{00A0}%" } ?? "–"
        let rate: Double = filled || reduceMotion ? Double(acc ?? 0) / 100 : 0
        Button(action: action) {
            HStack(spacing: 12) {
                CoinBadge(skill: sk, size: 40, color: uc)
                VStack(alignment: .leading, spacing: 6) {
                    Text(sk.title).font(rounded(16)).foregroundColor(K.ink).lineLimit(2)
                    Meter(value: rate, color: K.unitInk(sk.unit), height: 8, animation: Motion.grow.delay(0.15))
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
        .accessibilityLabel("\(sk.title), \(acc.map { "zuletzt \($0) Prozent richtig" } ?? "noch keine Antworten")")
        .accessibilityHint("Zum Üben antippen")
        .onAppear { filled = true }
    }
}
