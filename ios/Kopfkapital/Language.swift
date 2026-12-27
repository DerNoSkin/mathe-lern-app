import Foundation
import KopfkapitalCore

/// Sprache der App. Sie steht dort, wo auch iOS sie ablegt („AppleLanguages“): So zeigen das Profil und die Einstellungen
/// des iPhones (Apps → Kopfkapital → Sprache) immer dieselbe, und Fragen von iOS erscheinen ab dem nächsten Start passend.
enum Language {
    /// Merkt, dass die Sprache schon einmal festgelegt wurde
    private static let key = "kopfkapital.sprache"

    /// Beim Start, sobald der Lernstand geladen ist. `german`: Auf diesem iPhone wird schon auf Deutsch gelernt.
    static func start(german: Bool) -> Lang {
        let s = Lang.start(shown: Bundle.main.preferredLocalizations.first, spoken: Locale.preferredLanguages,
                           known: UserDefaults.standard.string(forKey: key) != nil, german: german)
        if s.fix { keep(s.lang) } else { UserDefaults.standard.set(s.lang.rawValue, forKey: key) }
        return s.lang
    }

    static func keep(_ l: Lang) {
        let others = Locale.preferredLanguages.filter { !$0.hasPrefix(l.rawValue) }
        UserDefaults.standard.set([l.rawValue] + others, forKey: "AppleLanguages")
        UserDefaults.standard.set(l.rawValue, forKey: key)
    }
}
