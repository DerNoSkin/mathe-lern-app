import KopfkapitalCore
import SwiftUI

// Bildschirme nach einer Lektion: Ergebnis, Lernserie, Tagesziel, neuer Erfolg.

struct ResultFlowView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Group {
            switch store.flow.first {
            case let .result(r)?: ResultScreen(r: r)
            case .streak?: StreakScreen()
            case .goal?: GoalScreen()
            case let .achievement(a)?: AchievementScreen(a: a)
            case nil: K.bg
            }
        }
        .id(store.flowStep)
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
        .animation(.easeInOut(duration: 0.25), value: store.flowStep)
    }
}

/// Gemeinsamer Rahmen: Inhalt mittig, Knopf unten
private struct ResultFrame<Content: View>: View {
    var button = "Weiter"
    var gold = false
    let onNext: () -> Void
    @ViewBuilder var content: Content
    @State private var shown = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 14) { content }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.top, 40)
                    .scaleEffect(shown ? 1 : 0.92)
                    .opacity(shown ? 1 : 0)
            }
            Button(button, action: onNext)
                .buttonStyle(gold ? ChunkyButtonStyle(color: K.gold, edge: K.gold2, fg: Color(hex: "#3d2a00")) : ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .background(K.bg.ignoresSafeArea())
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { shown = true }
        }
    }
}

struct ResultScreen: View {
    @EnvironmentObject var store: Store
    let r: LessonSession.Result
    @State private var pop = false

    var body: some View {
        let t = texts
        ResultFrame(onNext: { store.nextFlow() }) {
            Taler(mood: t.mood, size: 150)
                .scaleEffect(pop ? 1 : 0.6)
                .rotationEffect(.degrees(pop ? 0 : -8))
            Text(t.title)
                .font(rounded(30))
                .foregroundColor(K.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(t.sub)
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if r.perfect {
                Label("Fehlerfrei: +5 Bonus-XP", systemImage: "star.fill")
                    .font(rounded(14))
                    .foregroundColor(K.goldInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(K.goldSoft))
            }
            HStack(spacing: 10) {
                ResultTile(label: "XP", gold: true) {
                    HStack(spacing: 4) {
                        Coin(size: 20)
                        Text("+\(r.xp)")
                    }
                }
                if r.kind == .blitz {
                    ResultTile(label: "Punkte") { Text("\(r.score)") }
                } else {
                    ResultTile(label: "Treffer") { Text("\(r.accuracy)\u{00A0}%") }
                }
                ResultTile(label: "Zeit") { Text(mmss(Double(r.ms))) }
            }
            .padding(.top, 10)
        }
        .onAppear {
            let failed = r.kind == .jump && r.failed
            SoundPlayer.shared.play(failed ? .tap : .done)
            if failed { Haptics.bump() } else { Haptics.success() }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.55).delay(0.05)) { pop = true }
        }
    }

    private var texts: (title: String, sub: String, mood: Taler.Mood) {
        let sk = r.skill.map { Curriculum.skill($0) }
        let L = Curriculum.levels
        switch r.kind {
        case .skill:
            let name = sk?.title ?? ""
            return ("Lektion geschafft!",
                    r.lv >= L ? "„\(name)“ ist gemeistert – die nächste Lektion ist frei." : "„\(name)“: Stufe \(r.lv) von \(L) geschafft.", .cheer)
        case .review:
            let u = r.unit ?? 0
            return ("Tresor geknackt!",
                    u < Curriculum.units.count - 1
                        ? "Einheit \(u + 1) ist abgeschlossen. Weiter geht’s mit „\(Curriculum.units[u + 1].title)“."
                        : "Du hast den letzten Tresor geknackt!", .cheer)
        case .train:
            return ("Training beendet!", "Regelmäßiges Wiederholen hält dein Kopfkapital frisch.", .cheer)
        case .practice:
            return ("Gut geübt!", "„\(sk?.title ?? "")“ sitzt immer besser.", .cheer)
        case .blitz:
            let p = plural(r.score, "Punkt", "Punkte")
            return ("Zeit um!", r.record ? "Neuer Rekord: \(p)!" : "\(p) – dein Rekord liegt bei \(r.blitzBest).", r.score > 0 ? .cheer : .happy)
        case .jump:
            if r.failed {
                return ("Knapp daneben",
                        "Mehr als 2 Fehler – kein Problem. Arbeite dich Schritt für Schritt vor oder versuch den Test später noch einmal.", .think)
            }
            return ("Test bestanden!", "Alles vor „\(Curriculum.units[r.target ?? 0].title)“ ist jetzt freigeschaltet.", .cheer)
        }
    }
}

private struct ResultTile<V: View>: View {
    let label: String
    var gold = false
    @ViewBuilder var value: V

    var body: some View {
        VStack(spacing: 6) {
            Text(label.uppercased())
                .font(rounded(12, .heavy))
                .foregroundColor(gold ? K.gold2 : K.ink3)
            value
                .font(rounded(22, .heavy))
                .foregroundColor(gold ? K.goldInk : K.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(gold ? K.goldSoft : K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(gold ? K.gold : K.line, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

struct StreakScreen: View {
    @EnvironmentObject var store: Store
    @State private var lit = false

    var body: some View {
        let s = store.state
        let st = s.streak()
        let t = Day.str()
        let wd = (Day.weekday(t) + 6) % 7 // Montag = 0
        let days = (0 ..< 7).map { Day.add(t, $0 - wd) }
        ResultFrame(onNext: { store.nextFlow() }) {
            VStack(spacing: -22) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 110))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: "#ffb340"), K.flame], startPoint: .top, endPoint: .bottom))
                    .scaleEffect(lit ? 1 : 0.4)
                Text("\(st)")
                    .font(rounded(30, .heavy))
                    .foregroundColor(K.flame)
                    .padding(.horizontal, 16)
                    .frame(minWidth: 58, minHeight: 50)
                    .background(Capsule().fill(K.bg))
                    .overlay(Capsule().stroke(K.flame, lineWidth: 4))
                    .scaleEffect(lit ? 1 : 0.2)
                    .opacity(lit ? 1 : 0)
            }
            .frame(height: 170)
            .accessibilityHidden(true)
            Text(st == 1 ? "Serie gestartet!" : "\(st) Tage in Folge!")
                .font(rounded(30))
                .foregroundColor(K.ink)
                .accessibilityAddTraits(.isHeader)
            Text(st == 1 ? "Lerne morgen wieder, damit deine Serie wächst." : "Stark! Komm morgen wieder, um deine Serie zu verlängern.")
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
            HStack(spacing: 6) {
                ForEach(days, id: \.self) { d in
                    let on = (s.days[d]?.xp ?? 0) > 0
                    VStack(spacing: 6) {
                        Text(Day.weekdays[Day.weekday(d)])
                            .font(rounded(13, d == t ? .heavy : .semibold))
                            .foregroundColor(d == t ? K.flame : K.ink3)
                        ZStack {
                            Circle().fill(on ? K.flame : K.bg3)
                            if on { Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundColor(.white) }
                        }
                        .frame(width: 34, height: 34)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Day.weekdays[Day.weekday(d)]): \(on ? "gelernt" : "nicht gelernt")")
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
            .padding(.top, 10)
        }
        .onAppear {
            SoundPlayer.shared.play(.combo)
            Haptics.success()
            withAnimation(.spring(response: 0.6, dampingFraction: 0.5)) { lit = true }
        }
    }
}

struct GoalScreen: View {
    @EnvironmentObject var store: Store
    @State private var fill = 0.0

    var body: some View {
        let g = store.state.settings.goal
        let x = store.state.todayXP()
        ResultFrame(gold: true, onNext: { store.nextFlow() }) {
            Taler(mood: .cheer, size: 150)
            Text("Tagesziel erreicht!")
                .font(rounded(30))
                .foregroundColor(K.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Du hast heute \(x) XP gesammelt. So wächst dein Kopfkapital Tag für Tag.")
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
            VStack(spacing: 8) {
                Meter(value: fill, color: K.gold, height: 16)
                HStack(spacing: 6) {
                    Coin(size: 20)
                    Text("\(x) / \(g) XP").font(rounded(17)).foregroundColor(K.goldInk)
                }
            }
            .padding(.top, 10)
        }
        .onAppear {
            SoundPlayer.shared.play(.goal)
            Haptics.success()
            withAnimation(.easeOut(duration: 0.8).delay(0.15)) { fill = 1 }
        }
    }
}

struct AchievementScreen: View {
    @EnvironmentObject var store: Store
    let a: Achievement
    @State private var spin = false

    var body: some View {
        ResultFrame(button: "Super", gold: true, onNext: { store.nextFlow() }) {
            ZStack {
                Circle().fill(K.goldSoft)
                Circle().strokeBorder(K.gold, lineWidth: 6)
                Image(systemName: sf(a.icon))
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(K.gold2)
            }
            .frame(width: 150, height: 150)
            .rotation3DEffect(.degrees(spin ? 0 : 180), axis: (x: 0, y: 1, z: 0))
            .accessibilityHidden(true)
            Text("Neuer Erfolg!")
                .font(rounded(30))
                .foregroundColor(K.ink)
                .accessibilityAddTraits(.isHeader)
            (Text(a.title).bold() + Text(" – \(a.desc)"))
                .font(.system(size: 17))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
        }
        .onAppear {
            SoundPlayer.shared.play(.combo)
            Haptics.success()
            withAnimation(.spring(response: 0.8, dampingFraction: 0.6)) { spin = true }
        }
    }
}
