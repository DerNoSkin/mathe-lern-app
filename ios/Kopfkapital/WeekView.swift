import KopfkapitalCore
import SwiftUI
import UIKit

// Wochenrückblick als Blatt: ein Satz, die sieben Tage, sechs Kennzahlen gegen die Woche davor und ein Thema.

extension Store {
    /// Montag der vergangenen Woche, solange ihr Rückblick noch nicht angesehen wurde. Im Vorführmodus nur in der Szene „week“.
    var freshWeek: String? {
        guard Demo.scene == nil || Demo.scene == "week", let from = state.lastWeek(), WeekReview.isFresh(from), from != seenWeek
        else { return nil }
        return from
    }
}

/// "14.12.–20.12."
private func weekSpan(_ from: String) -> String { "\(Day.short(from))–\(Day.short(Day.add(from, 6)))" }

struct WeekSheet: View {
    let state: AppState
    /// Montag
    let from: String

    var body: some View {
        let r = state.weekReview(from)
        FittedSheet(height: 640) {
            SheetTitle(text: tr("Deine Woche"))
            HStack(spacing: 14) {
                Taler(mood: r.now.xp < (r.before?.xp ?? 0) ? .happy : .cheer, size: 84)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(weekSpan(from)).font(rounded(13, .semibold)).foregroundColor(K.ink3)
                    Text(r.title).font(rounded(20)).foregroundColor(K.ink)
                    Text(r.text).font(.system(size: 15)).foregroundColor(K.ink2)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }
            days
            WeekTiles(n: r.now, b: r.before)
            if let t = r.topic { WeekTopic(topic: t) }
            if r.before != nil {
                Text(tr("Pfeile: Vergleich mit der Woche davor.")).font(.system(size: 13)).foregroundColor(K.ink3)
            }
        }
    }

    /// Montag bis Sonntag, wie auf dem Bildschirm zur Lernserie
    private var days: some View {
        HStack(spacing: 6) {
            ForEach(0 ..< 7, id: \.self) { i in
                let d = Day.add(from, i)
                let name = Day.name(d)
                let on = state.days[d].map { DayStat.active($0) } ?? false
                VStack(spacing: 6) {
                    Text(name).font(rounded(13, .semibold)).foregroundColor(K.ink3)
                    ZStack {
                        Circle().fill(on ? K.flame : K.bg3)
                        if on { Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundColor(.white) }
                    }
                    .frame(width: 34, height: 34)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(name): \(on ? tr("gelernt") : tr("nicht gelernt"))")
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
    }
}

/// Kennzahlen der Woche mit den Kacheln der Statistik
private struct WeekTiles: View {
    let n: PeriodStats
    /// nil, wenn in der Woche davor nicht gelernt wurde
    let b: PeriodStats?

    var body: some View {
        let days = max(1, n.activeDays)
        let xpPerDay: String = tr("Ø %a pro Lerntag", num((Double(n.xp) / Double(days)).rounded()))
        let timePerDay: String = tr("Ø %a pro Lerntag", duration(n.ms / days))
        let right: String = tr("\(fmt(Double(n.correct))) richtig")
        // In Sekunden verglichen wie in der Statistik
        let time: StatsDelta? = StatsDelta.amount(n.ms / 1000, b.map { $0.ms / 1000 }) { duration($0 * 1000) }
        let accText: String = n.accuracy.map { tr("\(wholePercent($0))\(NB)%") } ?? "–"
        let speedText: String = n.avgAnswerMs.map { seconds($0) } ?? "–"
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                StatsTile(label: tr("Lerntage"), icon: "calendar", tint: K.pri, value: tr("\(n.activeDays) von 7"),
                          delta: StatsDelta.amount(n.activeDays, b?.activeDays) { num($0) }, sub: tr("in dieser Woche"))
                StatsTile(label: "XP", icon: "star.fill", tint: K.gold, value: num(n.xp),
                          delta: StatsDelta.amount(n.xp, b?.xp) { num($0) }, sub: xpPerDay)
            }
            HStack(spacing: 10) {
                StatsTile(label: tr("Aufgaben"), icon: "checklist", tint: K.pri, value: num(n.answers),
                          delta: StatsDelta.amount(n.answers, b?.answers) { num($0) }, sub: right)
                StatsTile(label: tr("Lernzeit"), icon: "clock.fill", tint: K.pri, value: duration(n.ms),
                          delta: time, sub: timePerDay)
            }
            HStack(spacing: 10) {
                StatsTile(label: tr("Trefferquote"), icon: "target", tint: K.pri, value: accText,
                          delta: StatsDelta.accuracy(n.accuracy, b?.accuracy), sub: tr("aller Antworten"))
                StatsTile(label: tr("Ø Antwortzeit"), icon: "stopwatch.fill", tint: K.pri, value: speedText,
                          delta: StatsDelta.speed(n.avgAnswerMs, b?.avgAnswerMs), sub: tr("pro Aufgabe"))
            }
        }
    }
}

private struct WeekTopic: View {
    let topic: WeekReview.Topic

    var body: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                switch topic {
                case let .better(t):
                    Label(tr("Am meisten verbessert"), systemImage: "chart.line.uptrend.xyaxis").font(rounded(16)).foregroundColor(K.ink)
                    StatsTrendRow(t: t)
                case let .strong(s):
                    Label(tr("Deine Stärke"), systemImage: "star.fill").font(rounded(16)).foregroundColor(K.goldInk)
                    StatsSkillRow(s: s, action: nil)
                }
            }
        }
    }
}

// MARK: Statistik

/// Zeile in der Statistik: Der letzte Rückblick bleibt jederzeit abrufbar
struct WeekRow: View {
    let store: Store
    let from: String
    @State private var open = false

    var body: some View {
        Button {
            Haptics.tap()
            store.seenWeek = from
            open = true
        } label: {
            CardBox(padding: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "calendar").font(.system(size: 20, weight: .semibold)).foregroundColor(K.pri).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Wochenrückblick")).font(rounded(16)).foregroundColor(K.ink)
                        Text(weekSpan(from)).font(.system(size: 13)).foregroundColor(K.ink2)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundColor(K.ink3).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PressableStyle())
        .sheet(isPresented: $open) { WeekSheet(state: store.state, from: from) }
        // Ein offenes Blatt stünde dem Schnellstart im Weg (wie im Lernpfad)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { open = false }
        }
    }
}
