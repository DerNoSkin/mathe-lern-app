import Foundation
import KopfkapitalCore
import Security

/// Sicherheitskopie des Lernstands im Schlüsselbund. Der bleibt auf dem iPhone, auch wenn die App gelöscht wird –
/// nach dem Neuaufspielen ist der Fortschritt so wieder da. Wann geschrieben wird, steht in `VaultPlan`.
/// Geht etwas schief (Schlüsselbund gesperrt oder im Simulator nicht erlaubt), läuft die App ohne Kopie weiter;
/// beim nächsten Sichern wird es neu versucht.
final class Vault {
    private let queue = DispatchQueue(label: "kopfkapital.vault", qos: .utility)
    /// Zuletzt gesicherter Stand mit Sprache – nil nach jedem Start, damit die Kopie dann einmal sicher geschrieben wird
    private var kept: (state: AppState, lang: Lang)?

    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "kopfkapital.progress",
        kSecAttrAccount: "progress",
    ]

    /// Stand und Sprache im Hintergrund sichern, falls sich etwas geändert hat
    func keep(_ s: AppState, _ lang: Lang) {
        queue.async { [self] in
            if let kept, kept.lang == lang, kept.state == s { return }
            let done: Bool
            switch VaultPlan.action(for: s) {
            case .write: done = Vault.write(s.json(), lang)
            case .delete: done = Vault.delete()
            case .keep: done = true
            }
            if done { kept = (s, lang) }
        }
    }

    /// Warten, bis alles gesichert ist (im Hintergrund hält iOS die App kurz danach an)
    func finish() { queue.sync {} }

    static func read() -> VaultPlan.Stored<AppState> {
        var query = item
        query[kSecReturnData] = true
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecInteractionNotAllowed { return .locked }
        guard status == errSecSuccess, let data = found as? Data else { return .missing }
        let json = try? (data as NSData).decompressed(using: .zlib) as Data
        guard let s = AppState.from(json: json ?? data) else { return .missing }
        return .found(s)
    }

    /// Sprache, in der zuletzt gelernt wurde. Sie hängt als Merkmal am Eintrag (nil: Kopie von vor 2.3).
    static func lang() -> Lang? {
        var query = item
        query[kSecReturnAttributes] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
              let mark = (found as? NSDictionary)?[kSecAttrGeneric] as? Data else { return nil }
        return Lang(rawValue: String(decoding: mark, as: UTF8.self))
    }

    /// Fortschrittsdatei lesen: Was da ist, sich aber nicht lesen lässt, gilt als gesperrt
    static func readFile(_ url: URL) -> VaultPlan.Stored<Data> {
        if let data = try? Data(contentsOf: url) { return .found(data) }
        return FileManager.default.fileExists(atPath: url.path) ? .locked : .missing
    }

    private static func write(_ json: Data, _ lang: Lang) -> Bool {
        let small = try? (json as NSData).compressed(using: .zlib) as Data
        // „AfterFirstUnlock“: zieht mit einem verschlüsselten Backup auch auf ein neues iPhone um
        let value: [CFString: Any] = [
            kSecValueData: small ?? json,
            kSecAttrGeneric: Data(lang.rawValue.utf8),
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let status = SecItemUpdate(item as CFDictionary, value as CFDictionary)
        guard status == errSecItemNotFound else { return status == errSecSuccess }
        return SecItemAdd(item.merging(value) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    private static func delete() -> Bool {
        let status = SecItemDelete(item as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
