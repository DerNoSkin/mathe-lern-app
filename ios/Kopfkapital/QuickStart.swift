import AppIntents
import KopfkapitalCore
import UIKit

// Schnellstart: Lektionen vom App-Symbol (langes Drücken), über Siri, Spotlight, Kurzbefehle und die Aktionstaste.
// Alle Wege merken nur den Wunsch vor; gestartet wird, sobald die App dafür bereit ist (`QuickAction.decide`).

@MainActor
enum QuickStart {
    /// Neuer Wunsch, während die App vielleicht schon offen ist
    nonisolated static let requested = Notification.Name("kk.quickStart")
    private static var wish: QuickAction?

    static func request(_ a: QuickAction) {
        wish = a
        NotificationCenter.default.post(name: requested, object: nil)
    }

    static func request(_ item: UIApplicationShortcutItem?) {
        if let a = item.flatMap({ QuickAction(rawValue: $0.type) }) { request(a) }
    }

    /// Wer die App verlässt, will es später nicht mehr
    static func cancel() { wish = nil }

    /// Wunsch ausführen, falls es einen gibt und nichts im Weg ist – jeden genau einmal
    static func run(on store: Store, active: Bool) {
        guard let a = wish else { return }
        let sheet = store.screen == nil && sheetOpen
        switch QuickAction.decide(active: active, onboarded: store.state.onboarded, busy: store.screen == .lesson || sheet,
                                  covered: store.screen != nil) {
        case .run:
            wish = nil
            store.start(a)
        case .wait: break
        case .drop: wish = nil
        }
    }

    /// Ein Blatt oder ein Dialog ist offen: Das Vollbild könnte nicht erscheinen
    static var sheetOpen: Bool {
        UIApplication.shared.connectedScenes.contains { scene in
            (scene as? UIWindowScene)?.windows.contains { $0.rootViewController?.presentedViewController != nil } ?? false
        }
    }

    /// Menü am App-Symbol auf den neuesten Stand bringen
    static func updateMenu(_ s: AppState) {
        guard Demo.scene == nil else { return }
        let items = QuickAction.available(s).map { a in
            UIApplicationShortcutItem(type: a.rawValue, localizedTitle: a.title,
                                      localizedSubtitle: a == .mistakes ? tr("\(s.openMistakes) offen") : nil,
                                      icon: UIApplicationShortcutIcon(systemImageName: symbol(a)))
        }
        let old = UIApplication.shared.shortcutItems ?? []
        guard items.map(text) != old.map(text) else { return }
        UIApplication.shared.shortcutItems = items
    }

    private static func text(_ i: UIApplicationShortcutItem) -> [String] { [i.type, i.localizedTitle, i.localizedSubtitle ?? ""] }

    private static func symbol(_ a: QuickAction) -> String {
        switch a {
        case .next: return "play.fill"
        case .daily: return "target"
        case .blitz: return "bolt.fill"
        case .mistakes: return "arrow.counterclockwise"
        }
    }
}

// MARK: App-Symbol

/// Nur nötig, um den Szenen-Delegate einzusetzen – alles andere übernimmt SwiftUI.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration
    {
        let c = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        if connectingSceneSession.role == .windowApplication { c.delegateClass = SceneDelegate.self }
        return c
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// App war beendet: Die Schnellaktion kommt mit dem Start
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        QuickStart.request(connectionOptions.shortcutItem)
    }

    /// App war noch im Hintergrund
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void)
    {
        QuickStart.request(shortcutItem)
        completionHandler(true)
    }
}

// MARK: Siri, Spotlight, Kurzbefehle, Aktionstaste
// iOS übersetzt diese Texte selbst: Localizable.strings und AppShortcuts.strings in en.lproj und pl.lproj

struct NextLessonIntent: AppIntent {
    static let title: LocalizedStringResource = "Weiterlernen"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickStart.request(.next)
        return .result()
    }
}

struct DailyTrainingIntent: AppIntent {
    static let title: LocalizedStringResource = "Tagestraining starten"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickStart.request(.daily)
        return .result()
    }
}

struct BlitzIntent: AppIntent {
    static let title: LocalizedStringResource = "Blitzrunde starten"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickStart.request(.blitz)
        return .result()
    }
}

struct MistakesIntent: AppIntent {
    static let title: LocalizedStringResource = "Fehler wiederholen"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickStart.request(.mistakes)
        return .result()
    }
}

/// Fertige Sätze für Siri – ohne Einrichten nutzbar
struct KopfkapitalShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NextLessonIntent(), phrases: [
            "Weiterlernen mit \(.applicationName)",
            "Mit \(.applicationName) weiterlernen",
            "Nächste Lektion in \(.applicationName)",
        ])
        AppShortcut(intent: DailyTrainingIntent(), phrases: [
            "Tagestraining in \(.applicationName)",
            "Starte das Tagestraining in \(.applicationName)",
        ])
        AppShortcut(intent: BlitzIntent(), phrases: [
            "Blitzrunde in \(.applicationName)",
            "Starte eine Blitzrunde in \(.applicationName)",
        ])
        AppShortcut(intent: MistakesIntent(), phrases: [
            "Fehler wiederholen in \(.applicationName)",
            "Fehler üben mit \(.applicationName)",
        ])
    }
}
