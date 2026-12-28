import KopfkapitalCore
import SwiftUI
import UIKit

@main
struct KopfkapitalApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = Store()
    @StateObject private var sync = SyncService()
    @Environment(\.scenePhase) private var phase
    /// Tag der letzten Aktivierung – nur an einem neuen Tag muss alles neu gezeichnet werden
    @State private var day = Day.str()
    /// Auf den nahen Ablauf der Installation wird je Start einmal hingewiesen
    @State private var warned = false

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(sync)
                .onAppear { sync.attach(store) }
                .onChange(of: phase) { p in
                    if p == .active {
                        let d = Day.str()
                        if d != day {
                            // Neuer Tag: Kopfzeile, Serie und Erinnerungen auffrischen
                            day = d
                            store.objectWillChange.send()
                        }
                        store.applySettings()
                        warnBeforeExpiry()
                        QuickStart.run(on: store, active: true)
                        sync.opened()
                    } else if p == .background {
                        store.saveForBackground()
                        sync.flush()
                        QuickStart.cancel()
                        QuickStart.updateMenu(store.state)
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: QuickStart.requested)) { _ in startWish() }
                .onChange(of: store.screen) { s in
                    // Das nächste Vollbild lässt sich erst öffnen, wenn das alte ganz ausgeblendet ist
                    if s == nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { startWish() } } else { startWish() }
                }
        }
    }

    private func startWish() { QuickStart.run(on: store, active: phase == .active) }

    /// Kostenlose Apple-ID: Läuft die Installation heute oder morgen ab, kurz darauf hinweisen (Näheres steht im Profil)
    private func warnBeforeExpiry() {
        guard !warned, let i = Installation.info, i.urgent else { return }
        warned = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard store.screen == nil else { return }
            store.showToast(i.days == 0 ? tr("Die App läuft heute ab – siehe Profil") : tr("Die App läuft morgen ab – siehe Profil"), warning: true)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        // Solange das Vollbild (Lektion, Lernkarte, Ergebnis) offen ist, bleibt der Inhalt darunter
        // für VoiceOver verborgen – sonst ließe er sich hinter dem Ziffernblock ertasten.
        let covered = store.screen != nil
        // Neue Sprache: Alle Tabs werden neu aufgebaut (`id`), sonst blieben unveränderte Teile in der alten stehen
        TabView(selection: $store.tab) {
            LearnView()
                .id(store.lang)
                .accessibilityHidden(covered)
                .tabItem { Label(tr("Lernen"), systemImage: "map.fill") }
                .tag(Tab.learn)
            TrainView()
                .id(store.lang)
                .accessibilityHidden(covered)
                .tabItem { Label(tr("Training"), systemImage: "dumbbell.fill") }
                .tag(Tab.train)
            KnowView()
                .id(store.lang)
                .accessibilityHidden(covered)
                .tabItem { Label(tr("Wissen"), systemImage: "book.fill") }
                .tag(Tab.know)
            StatsView()
                .id(store.lang)
                .accessibilityHidden(covered)
                .tabItem { Label(tr("Statistik"), systemImage: "chart.bar.fill") }
                .tag(Tab.stats)
            ProfileView()
                .id(store.lang)
                .accessibilityHidden(covered)
                .tabItem { Label(tr("Profil"), systemImage: "person.fill") }
                .tag(Tab.profile)
        }
        .tint(K.pri)
        .environment(\.locale, store.lang.locale)
        // Nur beim Antippen: Beim Zurücksetzen wechselt der Tab von selbst (dann ist das Vollbild schon da)
        .onChange(of: store.tab) { _ in if store.screen == nil { Haptics.tap() } }
        // Beim ersten Start steigt die Begrüßung von unten auf – solange blitzt darunter nicht der Lernpfad durch
        .overlay { if store.screen == .onboarding { K.bg.ignoresSafeArea() } }
        .fullScreenCover(isPresented: Binding(get: { store.screen != nil }, set: { if !$0 { store.screen = nil } })) {
            OverlayHost().environmentObject(store).environment(\.locale, store.lang.locale)
        }
        .overlay(alignment: .bottom) { ToastView() }
        .overlay(alignment: .topLeading) { if !covered { DemoProbe(); DemoGaps(); DemoSwitch() } }
        // Bleibt die App über Mitternacht offen: Kopfzeile (XP von heute, Serie) auffrischen
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            store.objectWillChange.send()
        }
    }
}

/// Inhalt des Vollbilds: Lernkarte, Lektion, Ergebnis, Einstieg oder Neuerungen.
/// Der nächste Inhalt schiebt sich von rechts herein; beim Ausblenden bleibt der letzte stehen.
struct OverlayHost: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Zuletzt gezeigter Inhalt – bleibt beim Ausblenden stehen, statt leer zu werden.
    @State private var last: Screen?

    var body: some View {
        ZStack {
            K.bg.ignoresSafeArea()
            switch store.screen ?? last {
            case let .card(id, intro)?:
                CardView(skill: Curriculum.skill(id), intro: intro)
                    .transition(page)
            case .lesson?:
                LessonView()
                    .transition(page)
            case .results?:
                ResultFlowView()
                    .transition(page)
            case .onboarding?:
                // Ohne `id(store.lang)`: Das gewählte Tagesziel bleibt bei einer neuen Sprache stehen
                OnboardingView()
                    .transition(page)
            case let .news(list)?:
                NewsView(releases: list)
                    .transition(page)
            case nil:
                EmptyView()
            }
        }
        .animation(pageAnimation, value: store.screen)
        .onAppear { last = store.screen }
        .onChange(of: store.screen) { s in if let s { last = s } }
        .overlay(alignment: .bottom) { ToastView(inCover: true) }
        .overlay(alignment: .topLeading) { DemoProbe(); DemoGaps() }
    }

    /// Wie ein Umblättern (bei „Bewegung reduzieren“ nur Überblendung)
    private var page: AnyTransition {
        reduceMotion ? AnyTransition.opacity : AnyTransition.push(from: .trailing)
    }

    private var pageAnimation: Animation {
        Motion.pick(Motion.smooth, reduceMotion)
    }
}

/// Kopfzeile mit Titel, Lernserie und Tagesziel (wie in der Web-Version).
/// Solange das Vollbild offen ist, bleiben die Zahlen stehen. Beim Zurückkehren zählen sie sichtbar hoch,
/// der Ring füllt sich und die Flamme hüpft, wenn die Serie gewachsen ist.
struct TopBar: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var title: String
    /// Festgehaltene Zahlen, solange das Vollbild offen ist
    @State private var held: TopBarNumbers? = nil
    /// Zähler für den Flammen-Hüpfer
    @State private var hop = 0

    init(title: String) {
        self.title = title
    }

    var body: some View {
        let live = TopBarNumbers(store.state)
        let n = held ?? live
        let lit = n.xp > 0
        HStack(spacing: 10) {
            Taler(mood: .happy, size: 32, mini: true)
            // Lange Titel (vor allem auf Polnisch) werden auf kleinen iPhones erst kleiner, dann zweizeilig statt abgeschnitten
            ViewThatFits(in: .horizontal) {
                Text(title).font(rounded(19)).lineLimit(1)
                Text(title).font(rounded(16)).lineLimit(1)
                Text(title).font(rounded(15)).lineLimit(2).minimumScaleFactor(0.75)
            }
            .foregroundColor(K.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { store.tab = .profile } label: {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .foregroundColor(lit ? K.flame : K.lockInk)
                        .modifier(TopBarHop(count: CGFloat(hop)))
                        .animation(Motion.keyframes(0.5), value: hop)
                    Text("\(n.streak)")
                        .font(rounded(16, .heavy))
                        .foregroundColor(lit ? K.flame : K.ink2)
                        .contentTransition(.numericText())
                }
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(Capsule().fill(lit ? K.flame.opacity(0.13) : K.bg2))
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(tr("Lernserie: \(plural(live.streak, "Tag", "Tage"))"))
            Button { store.tab = .profile } label: {
                HStack(spacing: 5) {
                    GoalRing(value: Double(n.xp) / Double(max(1, n.goal)))
                    Text("\(n.xp)")
                        .font(rounded(16, .heavy))
                        .foregroundColor(K.ink)
                        .contentTransition(.numericText())
                    Text("/\(n.goal) XP")
                        .font(rounded(12, .semibold))
                        .foregroundColor(K.ink3)
                        .contentTransition(.numericText())
                }
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(Capsule().fill(K.bg2))
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(tr("Heute \(live.xp) von \(live.goal) XP"))
        }
        .buttonStyle(PressableStyle())
        .animation(numbers, value: n)
        .padding(.horizontal, 16)
        // Die Knöpfe sind 44 Punkte hoch (gut zu treffen), sichtbar sind davon nur die mittleren 34
        .padding(.vertical, 3)
        // Deckend: Inhalt scheint beim Scrollen nicht durch die Kopfzeile
        .background(K.bg.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { K.line.frame(height: 1) }
        .onAppear { holdIfCovered() }
        .onChange(of: store.screen) { scr in
            if scr != nil {
                holdIfCovered()
            } else {
                // Erst wenn das Vollbild weggeglitten ist – sonst sieht man das Hochzählen nicht
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { release() }
            }
        }
    }

    private var numbers: Animation {
        Motion.pick(Motion.snappy, reduceMotion)
    }

    private func holdIfCovered() {
        if store.screen != nil && held == nil { held = TopBarNumbers(store.state) }
    }

    private func release() {
        guard store.screen == nil, let h = held else { return }
        held = nil
        if TopBarNumbers(store.state).streak > h.streak && !reduceMotion { hop += 1 }
    }
}

/// Zahlen der Kopfzeile
private struct TopBarNumbers: Equatable {
    let streak: Int
    let xp: Int
    let goal: Int

    init(_ s: AppState) {
        streak = s.streak()
        xp = s.todayXP()
        goal = s.settings.goal
    }
}

/// Kurzer Hüpfer der Flamme; jede Erhöhung von `count` spielt ihn einmal ab.
private struct TopBarHop: GeometryEffect {
    var count: CGFloat

    var animatableData: CGFloat {
        get { count }
        set { count = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let c = Double(count)
        let lift = sin((c - c.rounded(.down)) * Double.pi)
        let s = CGFloat(1 + 0.3 * lift)
        let dy = CGFloat(-7 * lift)
        let w: CGFloat = size.width / 2
        let h: CGFloat = size.height / 2
        let m = CGAffineTransform(translationX: w, y: h + dy)
            .scaledBy(x: s, y: s)
            .translatedBy(x: -w, y: -h)
        return ProjectionTransform(m)
    }
}

/// Kleiner Ring für das Tagesziel mit Goldmünze in der Mitte
struct GoalRing: View {
    var value: Double
    var size: CGFloat = 22
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(value: Double, size: CGFloat = 22) {
        self.value = value
        self.size = size
    }

    var body: some View {
        ZStack {
            Circle().stroke(K.bg3, lineWidth: 3.5)
            Circle()
                .trim(from: 0, to: min(1, max(0, value)))
                .stroke(K.gold, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle().fill(K.gold).frame(width: size * 0.42, height: size * 0.42)
        }
        .frame(width: size, height: size)
        .animation(Motion.pick(Motion.grow, reduceMotion), value: value)
        .accessibilityHidden(true)
    }
}

/// Kurzer Hinweis unten: gleitet herein, blendet ruhig aus und fängt keine Tipps ab.
struct ToastView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Im Vollbild: angesagt wird nur dort, wo der Hinweis sichtbar ist (sonst liest VoiceOver ihn doppelt)
    var inCover = false

    var body: some View {
        ZStack(alignment: .bottom) {
            if let t = store.toast {
                label(t)
                    // Ein neuer Text ist ein neuer Hinweis: Er kommt frisch herein und wird wieder angesagt
                    .id(t.text)
                    .transition(slide)
                    .onAppear {
                        if inCover == (store.screen != nil) { UIAccessibility.post(notification: .announcement, argument: t.text) }
                    }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 96)
        .animation(store.toast == nil ? Motion.fade : Motion.pick(Motion.snappy, reduceMotion), value: store.toast)
        .allowsHitTesting(false)
    }

    private func label(_ t: Toast) -> some View {
        HStack(spacing: 8) {
            Image(systemName: t.warning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundColor(t.warning ? K.gold : K.ok)
            Text(t.text).font(rounded(15, .semibold)).foregroundColor(.white)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Capsule().fill(K.toast))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var slide: AnyTransition {
        if reduceMotion { return AnyTransition.opacity }
        return AnyTransition.asymmetric(insertion: AnyTransition.offset(x: 0, y: 40).combined(with: .opacity), removal: .opacity)
    }
}

/// Text mit **fett** (Lernkarten). Die Texte sind fest, jeder wird nur einmal gelesen und nicht bei jedem Neuaufbau.
func rich(_ s: String) -> AttributedString {
    if let done = richTexts[s] { return done }
    let text = (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    richTexts[s] = text
    return text
}

private var richTexts: [String: AttributedString] = [:]

/// Antwortmöglichkeiten für das Tagesziel
var GOALS: [(xp: Int, title: String, desc: String)] {
    [
        (10, tr("Locker"), tr("etwa 3 Minuten am Tag")),
        (20, tr("Normal"), tr("etwa 5 Minuten am Tag")),
        (30, tr("Ernsthaft"), tr("etwa 10 Minuten am Tag")),
        (50, tr("Intensiv"), tr("etwa 15 Minuten am Tag")),
    ]
}
