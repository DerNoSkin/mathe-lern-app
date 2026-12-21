import KopfkapitalCore
import SwiftUI

@main
struct KopfkapitalApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onChange(of: phase) { p in
                    if p == .active {
                        // Neuer Tag? Kopfzeile, Serie und Erinnerungen auffrischen.
                        store.objectWillChange.send()
                        store.applySettings()
                    } else if p == .background {
                        store.save()
                    }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        TabView(selection: $store.tab) {
            LearnView()
                .tabItem { Label("Lernen", systemImage: "map.fill") }
                .tag(Tab.learn)
            TrainView()
                .tabItem { Label("Training", systemImage: "dumbbell.fill") }
                .tag(Tab.train)
            KnowView()
                .tabItem { Label("Wissen", systemImage: "book.fill") }
                .tag(Tab.know)
            ProfileView()
                .tabItem { Label("Profil", systemImage: "person.fill") }
                .tag(Tab.profile)
        }
        .tint(K.pri)
        .onChange(of: store.tab) { _ in Haptics.tap() }
        .fullScreenCover(isPresented: Binding(get: { store.screen != nil }, set: { if !$0 { store.screen = nil } })) {
            OverlayHost().environmentObject(store)
        }
        .overlay(alignment: .bottom) { ToastView() }
    }
}

/// Inhalt des Vollbilds: Lernkarte, Lektion, Ergebnis oder Einstieg.
struct OverlayHost: View {
    @EnvironmentObject var store: Store
    /// Zuletzt gezeigter Inhalt – bleibt beim Ausblenden stehen, statt leer zu werden.
    @State private var last: Screen?

    var body: some View {
        ZStack {
            K.bg.ignoresSafeArea()
            switch store.screen ?? last {
            case let .card(id, intro)?:
                CardView(skill: Curriculum.skill(id), intro: intro)
                    .transition(.opacity)
            case .lesson?:
                LessonView()
                    .transition(.opacity)
            case .results?:
                ResultFlowView()
                    .transition(.opacity)
            case .onboarding?:
                OnboardingView()
                    .transition(.opacity)
            case nil:
                EmptyView()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.screen)
        .onAppear { last = store.screen }
        .onChange(of: store.screen) { s in if let s { last = s } }
        .overlay(alignment: .bottom) { ToastView() }
    }
}

/// Kopfzeile mit Titel, Lernserie und Tagesziel (wie in der Web-Version).
struct TopBar: View {
    @EnvironmentObject var store: Store
    var title: String

    var body: some View {
        let s = store.state
        let st = s.streak()
        let tx = s.todayXP()
        let goal = s.settings.goal
        HStack(spacing: 10) {
            Taler(mood: .happy, size: 32, mini: true)
            Text(title)
                .font(rounded(19))
                .foregroundColor(K.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Button { store.tab = .profile } label: {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundColor(tx > 0 ? K.flame : K.lockInk)
                    Text("\(st)").font(rounded(16, .heavy)).foregroundColor(tx > 0 ? K.flame : K.ink2)
                }
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(Capsule().fill(tx > 0 ? K.flame.opacity(0.13) : K.bg2))
            }
            .accessibilityLabel("Lernserie: \(st) \(st == 1 ? "Tag" : "Tage")")
            Button { store.tab = .profile } label: {
                HStack(spacing: 5) {
                    GoalRing(value: Double(tx) / Double(max(1, goal)))
                    Text("\(tx)").font(rounded(16, .heavy)).foregroundColor(K.ink)
                    Text("/\(goal) XP").font(rounded(12, .semibold)).foregroundColor(K.ink3)
                }
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(Capsule().fill(K.bg2))
            }
            .accessibilityLabel("Heute \(tx) von \(goal) XP")
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(K.bg.opacity(0.97).ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { K.line.frame(height: 1) }
    }
}

/// Kleiner Ring für das Tagesziel mit Goldmünze in der Mitte
struct GoalRing: View {
    var value: Double
    var size: CGFloat = 22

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
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: value)
        .accessibilityHidden(true)
    }
}

struct ToastView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        if let t = store.toast {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").foregroundColor(K.ok)
                Text(t).font(rounded(15, .semibold)).foregroundColor(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color(hex: "#0e1330").opacity(0.94)))
            .padding(.bottom, 96)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityAddTraits(.updatesFrequently)
            .onAppear { UIAccessibility.post(notification: .announcement, argument: t) }
        }
    }
}

/// Text mit **fett** (Lernkarten)
func rich(_ s: String) -> AttributedString {
    (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
}

/// „1 Tag“ / „3 Tage“
func plural(_ n: Int, _ one: String, _ many: String) -> String { "\(fmt(Double(n))) \(n == 1 ? one : many)" }

/// Antwortmöglichkeiten für das Tagesziel
let GOALS: [(xp: Int, title: String, desc: String)] = [
    (10, "Locker", "etwa 3 Minuten am Tag"),
    (20, "Normal", "etwa 5 Minuten am Tag"),
    (30, "Ernsthaft", "etwa 10 Minuten am Tag"),
    (50, "Intensiv", "etwa 15 Minuten am Tag"),
]
