import KopfkapitalCore
import SwiftUI

// Tagesaufgaben: Leiste unter der Kopfzeile des Lernpfads und das Blatt mit den drei Aufgaben des Tages.

extension AppState {
    /// Text der Aufgabe, passend zum Stand des Lernpfads
    func text(_ q: Quest) -> String { q.text(finished: currentNode >= Curriculum.nodes.count) }
}

/// Stand der Tagesaufgaben, montags darunter der Hinweis auf den Wochenrückblick. Die Leiste bleibt beim Scrollen stehen,
/// denn der Pfad öffnet sich bei der aktuellen Lektion – oben in der Liste sähe man sie nie.
struct QuestBar: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Stand, den der Lernpfad gerade zeigt: Nach einer Lektion füllen sich die Balken vor den Augen
    let state: AppState
    let onQuests: () -> Void
    let onWeek: (String) -> Void

    var body: some View {
        let list = state.quests()
        let done = list.filter(\.done).count
        // Eins nach dem anderen: Wartet eine unterbrochene Lektion, kommt der Rückblick danach
        let week = store.unfinished == nil ? store.freshWeek : nil
        VStack(spacing: 0) {
            Button {
                Haptics.tap()
                onQuests()
            } label: {
                HStack(spacing: 10) {
                    Text(done == 3 ? tr("Tagesaufgaben geschafft") : tr("Tagesaufgaben")).fixedSize()
                    HStack(spacing: 5) {
                        ForEach(list.indices, id: \.self) { i in
                            Meter(value: list[i].part, color: list[i].done ? K.gold : K.pri, height: 8)
                        }
                    }
                    Text("\(done)/3").monospacedDigit().fixedSize()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundColor(K.ink3)
                }
                .font(rounded(14))
                .foregroundColor(K.ink2)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(tr("Tagesaufgaben: \(done) von 3 geschafft"))
            if let week {
                hint(week)
                    .transition(.opacity)
            }
        }
        .background(K.bg)
        .overlay(alignment: .bottom) { K.line.frame(height: 1) }
    }

    /// Geöffnet oder weggetippt: Der Hinweis hat seinen Zweck erfüllt, in der Statistik bleibt der Rückblick
    private func hint(_ from: String) -> some View {
        HStack(spacing: 0) {
            Button {
                Haptics.tap()
                hide(from)
                onWeek(from)
            } label: {
                Label(tr("Dein Wochenrückblick ist da"), systemImage: "calendar")
                    .font(rounded(15))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.leading, 12)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            Button {
                Haptics.tap()
                hide(from)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(tr("Wochenrückblick ausblenden"))
        }
        .buttonStyle(PressableStyle())
        .foregroundColor(K.pri)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.priSoft))
        .padding(.horizontal, 8)
        .padding(.bottom, 7)
    }

    /// Der Pfad rückt dabei weich nach oben
    private func hide(_ from: String) {
        withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { store.seenWeek = from }
    }
}

private extension Quest {
    /// Erledigter Anteil, 0 bis 1
    var part: Double { min(1, Double(value) / Double(goal)) }

    var icon: String {
        switch kind {
        case .xp: return "star.fill"
        case .lessons: return "book.closed.fill"
        case .correct: return "checklist"
        case .minutes: return "clock.fill"
        case .path: return "map.fill"
        case .training: return "dumbbell.fill"
        }
    }
}

// MARK: Blatt

struct QuestSheet: View {
    let state: AppState

    var body: some View {
        let list = state.quests()
        let days = state.questDays
        let hint: String = list.allSatisfy(\.done)
            ? tr("Alle geschafft! Morgen warten drei neue auf dich.")
            : tr("Jede Lektion zählt mit. Morgen warten drei neue auf dich.")
        let before: String = days > 0 ? " " + tr("Bisher hast du an \(plural(days, "Tag", "Tagen")) alle drei geschafft.") : ""
        FittedSheet(height: 330) {
            SheetTitle(text: tr("Tagesaufgaben"))
            VStack(spacing: 0) {
                ForEach(list) { q in
                    if q.kind != list[0].kind { Divider() }
                    QuestRow(q: q, text: state.text(q))
                }
            }
            Text(hint + before)
                .font(.system(size: 14))
                .foregroundColor(K.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct QuestRow: View {
    let q: Quest
    let text: String

    var body: some View {
        let value = min(q.value, q.goal)
        let status: String = q.done ? tr("geschafft") : tr("\(value) von \(q.goal)")
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(q.done ? K.okSoft : K.priSoft)
                if q.kind == .xp && !q.done {
                    Coin(size: 20)
                } else {
                    Image(systemName: q.done ? "checkmark" : q.icon)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(q.done ? K.ok : K.pri)
                }
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 7) {
                Text(text).font(rounded(15, .semibold)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
                Meter(value: q.part, color: q.done ? K.ok : K.pri, height: 8)
            }
            Text("\(value)/\(q.goal)")
                .font(rounded(14).monospacedDigit())
                .foregroundColor(q.done ? K.okInk : K.ink2)
                .frame(minWidth: 40, alignment: .trailing)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(text): \(status)")
    }
}

/// Titelzeile eines Blatts mit „Fertig“
struct SheetTitle: View {
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack {
            Text(text).font(rounded(22)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
            Spacer()
            Button { dismiss() } label: {
                Text(tr("Fertig")).font(rounded(17, .semibold)).foregroundColor(K.pri).frame(minWidth: 44, minHeight: 44, alignment: .trailing).contentShape(Rectangle())
            }
        }
    }
}
