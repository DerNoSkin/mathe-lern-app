import KopfkapitalCore
import Security
import SwiftUI
import UIKit

// Abgleich mit der Web-App: Verbindung zu GitHub, Schlüssel im Schlüsselbund und der Abschnitt im Profil.
// Die Regeln stehen im Kern (Sync.swift).

/// Hält den Abgleich am Laufen: beim Öffnen der App, kurz nach jeder Änderung und vor dem Wechsel in den Hintergrund.
@MainActor
final class SyncService: ObservableObject {
    @Published private(set) var status = SyncEngine.Status.idle
    @Published private(set) var connected = false
    @Published private(set) var at: Date?
    private weak var store: Store?
    private var engine: SyncEngine?
    private var pending: Task<Void, Never>?
    private var lastOpened = Date.distantPast

    /// Einmal beim Start: an den Lernstand anschließen
    func attach(_ store: Store) {
        guard self.store == nil else { return }
        self.store = store
        if Demo.scene == "sync-on" { (connected, at, status) = (true, Date(), .ok) }
        store.onSave = { [weak self] in
            Task { @MainActor in self?.soon() }
        }
        opened()
    }

    /// App geöffnet. Beim Start melden sich Fenster und App kurz nacheinander: einmal genügt.
    func opened() {
        guard Date().timeIntervalSince(lastOpened) > 3 else { return }
        if start() != nil { lastOpened = Date() }
        run()
    }

    /// Erst wenn der Lernstand geladen ist – vor dem ersten Entsperren ist auch der Schlüssel nicht lesbar
    private func start() -> SyncEngine? {
        if let engine { return engine }
        guard let store, store.loaded else { return nil }
        let e = SyncEngine(
            token: SyncStorage.token(), record: SyncStorage.record(),
            get: { [weak store] in store.flatMap { $0.loaded ? $0.state : nil } },
            apply: { [weak store] in store?.absorb($0) },
            keep: { SyncStorage.keep(token: $0, record: $1) },
            send: SyncService.send
        )
        e.changed = { [weak self, weak e] in
            guard let self, let e else { return }
            self.show(e)
        }
        engine = e
        show(e)
        return e
    }

    private func show(_ e: SyncEngine) {
        if status != e.status { status = e.status }
        if connected != e.connected { connected = e.connected }
        if at != e.record.at { at = e.record.at }
    }

    /// Nach einer Änderung: kurz warten, ob noch etwas kommt
    private func soon() {
        guard let e = start(), e.connected else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.run()
        }
    }

    func run() {
        pending?.cancel()
        pending = nil
        guard let e = start(), e.connected else { return }
        let time = BackgroundTime()
        Task {
            await e.run()
            time.end()
        }
    }

    /// Die App geht in den Hintergrund: nicht mehr warten. Reiht sich hinter `onSave` ein, falls dabei noch gespeichert wurde.
    func flush() {
        Task { if pending != nil { run() } }
    }

    /// nil: verbunden (oder ohne Netz vorgemerkt), sonst der Grund
    func connect(_ token: String) async -> SyncProblem? {
        guard let e = start() else { return .error }
        if case let .failed(p) = await e.connect(token), p != .offline { return p }
        return nil
    }

    func disconnect() {
        pending?.cancel()
        pending = nil
        engine?.disconnect()
    }

    var token: String? { engine?.token }

    // MARK: Netz

    private static let session: URLSession = {
        // Nichts zwischenspeichern: GitHub erlaubt sonst eine Minute alte Antworten
        let c = URLSessionConfiguration.ephemeral
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.timeoutIntervalForRequest = 20
        return URLSession(configuration: c)
    }()

    private static func send(_ r: SyncRequest) async throws -> SyncReply {
        guard let url = URL(string: "https://api.github.com/gists" + r.path) else { throw URLError(.badURL) }
        var q = URLRequest(url: url)
        q.httpMethod = r.method
        q.httpBody = r.body
        q.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        q.setValue("Bearer \(r.token)", forHTTPHeaderField: "Authorization")
        let (data, answer) = try await session.data(for: q)
        guard let h = answer as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        let exhausted = h.value(forHTTPHeaderField: "X-RateLimit-Remaining") == "0" || h.value(forHTTPHeaderField: "Retry-After") != nil
        return SyncReply(status: h.statusCode, data: data, exhausted: exhausted)
    }
}

/// Etwas Zeit im Hintergrund, damit ein laufender Abgleich noch fertig wird
@MainActor
private final class BackgroundTime {
    private var id = UIBackgroundTaskIdentifier.invalid

    init() {
        id = UIApplication.shared.beginBackgroundTask(withName: "Abgleich") { [weak self] in
            Task { @MainActor in self?.end() }
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

/// Schlüssel im Schlüsselbund (nur auf diesem iPhone), der Merkzettel als Datei neben dem Lernstand
private enum SyncStorage {
    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "kopfkapital.sync",
        kSecAttrAccount: "github",
    ]

    private static var url: URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("kopfkapital-abgleich.json")
    }

    static func token() -> String? {
        var query = item
        query[kSecReturnData] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let d = found as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func record() -> SyncRecord? {
        url.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(SyncRecord.self, from: $0) }
    }

    static func keep(token: String?, record: SyncRecord) {
        guard let token else {
            SecItemDelete(item as CFDictionary)
            if let url { try? FileManager.default.removeItem(at: url) }
            return
        }
        if token != self.token() {
            let value: [CFString: Any] = [kSecValueData: Data(token.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
            if SecItemUpdate(item as CFDictionary, value as CFDictionary) == errSecItemNotFound {
                SecItemAdd(item.merging(value) { $1 } as CFDictionary, nil)
            }
        }
        if let url, let d = try? JSONEncoder().encode(record) {
            try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }
}

// MARK: Abschnitt im Profil

struct SyncSection: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var sync: SyncService
    @State private var setup = false
    @State private var confirmOff = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if sync.connected { active } else { intro }
        }
        .onAppear { if Demo.scene == "sync-setup" { setup = true } }
        .sheet(isPresented: $setup) { SyncSheet().environmentObject(store).environmentObject(sync) }
        .alert(tr("Abgleich trennen?"), isPresented: $confirmOff) {
            Button(tr("Trennen"), role: .destructive) { sync.disconnect() }
            Button(tr("Abbrechen"), role: .cancel) {}
        } message: {
            Text(tr("Dein Fortschritt bleibt auf diesem iPhone. Er wird nur nicht mehr mit der Web-App abgeglichen."))
        }
    }

    @ViewBuilder
    private var intro: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(K.pri)
                .frame(width: 34, height: 34)
                .background(Circle().fill(K.bg))
                .accessibilityHidden(true)
            Text(tr("Lerne hier und in der Web-App mit demselben Lernstand. Einmal einrichten, danach läuft es von selbst."))
                .font(.system(size: 15))
                .foregroundColor(K.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.priSoft))
        Button { setup = true } label: { Label(tr("Abgleich einrichten"), systemImage: "key.fill") }
            .buttonStyle(GhostButtonStyle())
    }

    @ViewBuilder
    private var active: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: state.icon).foregroundColor(state.color).accessibilityHidden(true)
                Text(state.text)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(K.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(tr("Dein Lernstand gleicht sich nach jeder Lektion und beim Öffnen der App ab."))
                .font(.system(size: 13))
                .foregroundColor(K.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(K.bg2))
        .overlay(shape.strokeBorder(K.line, lineWidth: 1))
        HStack(spacing: 10) {
            Button { sync.run() } label: { Label(tr("Jetzt abgleichen"), systemImage: "arrow.clockwise") }
                .buttonStyle(GhostButtonStyle())
                .disabled(sync.status == .busy)
            Button { copyKey() } label: { Label(tr("Schlüssel kopieren"), systemImage: "doc.on.doc") }
                .buttonStyle(GhostButtonStyle())
        }
        if sync.status == .failed(.auth) || sync.status == .failed(.scope) {
            Button { setup = true } label: { Label(tr("Neuen Schlüssel eintragen"), systemImage: "key.fill") }
                .buttonStyle(GhostButtonStyle())
        }
        Button(tr("Abgleich trennen"), role: .destructive) { confirmOff = true }
            .buttonStyle(GhostButtonStyle(fg: K.bad))
    }

    private var state: (icon: String, color: Color, text: String) {
        switch sync.status {
        case .busy: return ("arrow.triangle.2.circlepath", K.pri, tr("Wird abgeglichen …"))
        case let .failed(p): return ("exclamationmark.triangle.fill", K.goldInk, p.text)
        case .idle, .ok: return ("checkmark.circle.fill", K.ok, tr("Abgeglichen %a", when))
        }
    }

    private var when: String {
        guard let at = sync.at else { return tr("noch nie") }
        let c = Calendar.current.dateComponents([.hour, .minute], from: at)
        let time = String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
        let day = Day.str(at)
        return day == Day.str() ? tr("heute, %a Uhr", time) : tr("am %a, %b Uhr", Day.short(day), time)
    }

    private func copyKey() {
        guard let t = sync.token else { return }
        // Nur kurz in der Zwischenablage (auch für den Mac, falls die Web-App dort läuft)
        UIPasteboard.general.setItems([["public.utf8-plain-text": t]], options: [.expirationDate: Date().addingTimeInterval(300)])
        Haptics.success()
        store.showToast(tr("Schlüssel kopiert – füge ihn in der Web-App ein"))
    }
}

/// Schlüssel erstellen und eintragen
private struct SyncSheet: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var sync: SyncService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var key = ""
    @State private var problem: String?
    @State private var working = false

    private static let create = URL(string: "https://github.com/settings/tokens/new?scopes=gist&description=Kopfkapital")!

    var body: some View {
        NavigationStack {
            ScrollView { steps.padding(20) }
                .scrollDismissesKeyboard(.interactively)
                // Der Knopf bleibt über der Tastatur stehen, auch auf kleinen iPhones
                .safeAreaInset(edge: .bottom, spacing: 0) { confirm }
                .background(K.sheet.ignoresSafeArea())
                .navigationTitle(tr("Abgleich einrichten"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(tr("Abbrechen")) { dismiss() } }
                }
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(working)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 16) {
            text(tr("Dein Lernstand liegt dann in deinem eigenen GitHub-Konto. Beide Apps holen ihn sich dort."))
            step(1, tr("Hast du den Abgleich in der Web-App schon eingerichtet? Dann kopiere dort im Profil den Schlüssel. Sonst erstelle ihn bei GitHub: „gist“ ist schon angekreuzt. Wähle bei „Expiration“ „No expiration“ und tippe unten auf „Generate token“."))
            Button { openURL(Self.create) } label: { Label(tr("Schlüssel bei GitHub erstellen"), systemImage: "arrow.up.right.square") }
                .buttonStyle(GhostButtonStyle())
            step(2, tr("Kopiere den Schlüssel (er beginnt mit „ghp_“) und füge ihn hier ein."))
            HStack(spacing: 10) {
                TextField("ghp_…", text: $key)
                    .font(.system(size: 15, design: .monospaced))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(K.bg2))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(K.line, lineWidth: 1.5))
                    .accessibilityLabel(tr("Schlüssel von GitHub"))
                PasteButton(payloadType: String.self) { items in
                    // Kann außerhalb des Hauptthreads ankommen
                    guard let t = items.first else { return }
                    DispatchQueue.main.async { key = t.trimmingCharacters(in: .whitespacesAndNewlines) }
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.capsule)
                .tint(K.pri)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(K.badInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(tr("Der Schlüssel bleibt auf diesem iPhone. Der Lernstand liegt als nicht gelistete Datei bei GitHub: Man findet sie nicht über die Suche, aber wer den genauen Link hat, könnte sie lesen. Sie enthält nur deinen Lernfortschritt."))
                .font(.system(size: 13))
                .foregroundColor(K.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func text(_ s: String) -> some View {
        Text(s).font(.system(size: 16)).foregroundColor(K.ink2).fixedSize(horizontal: false, vertical: true)
    }

    private func step(_ n: Int, _ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(n).").font(rounded(16)).foregroundColor(K.pri)
            text(s)
        }
        .accessibilityElement(children: .combine)
    }

    private var confirm: some View {
        Button(working ? tr("Verbinde …") : tr("Verbinden")) { connect() }
            .buttonStyle(ChunkyButtonStyle())
            .disabled(working || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(K.sheet)
    }

    private func connect() {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SyncPlan.isToken(k) else {
            problem = tr("Das sieht nicht wie ein Schlüssel von GitHub aus. Er beginnt mit „ghp_“.")
            Haptics.error()
            return
        }
        problem = nil
        working = true
        Task { @MainActor in
            let p = await sync.connect(k)
            working = false
            if let p {
                problem = p.text
                Haptics.error()
            } else {
                Haptics.success()
                dismiss()
                store.showToast(sync.status == .ok ? tr("Abgleich ist eingerichtet") : tr("Gespeichert – abgeglichen wird, sobald du online bist"))
            }
        }
    }
}
