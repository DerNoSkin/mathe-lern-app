import Foundation

// Abgleich mit der Web-App über ein privates Dokument („geheimer Gist“) im GitHub-Konto des Nutzers – Gegenstück zu
// js/sync.js. Beide Apps lesen und schreiben dieselbe Datei nach denselben Regeln.
//
// Jedes Gerät merkt sich den Stand nach seinem letzten Abgleich (base). Steht in `acks` noch die eigene letzte Nummer,
// ist base im fremden Stand enthalten, und nur das seitdem Gelernte wird dazugezählt (`AppState.mergeSync`). Sonst gilt
// der höhere Wert. Kommt nach dem Schreiben keine Antwort an, zeigt `acks` beim nächsten Mal, ob es geklappt hat.

/// Inhalt der gemeinsamen Datei
public struct SyncFile: Codable, Equatable {
    public var app = "kopfkapital"
    public var v = 1
    public var acks: [String: String]
    public var state: AppState

    public init(acks: [String: String], state: AppState) {
        self.acks = acks
        self.state = state
    }

    private enum CodingKeys: CodingKey { case app, v, acks, state }

    public init(from d: Decoder) throws {
        let k = try d.container(keyedBy: CodingKeys.self)
        app = try k.decode(String.self, forKey: .app)
        v = (try? k.decode(Int.self, forKey: .v)) ?? 1
        acks = (try? k.decode([String: String].self, forKey: .acks)) ?? [:]
        state = try k.decode(AppState.self, forKey: .state)
        guard app == "kopfkapital", state.v == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .app, in: k, debugDescription: "Kein Lernstand")
        }
    }
}

/// Was sich dieses Gerät über den Abgleich merkt (der Schlüssel liegt getrennt davon im Schlüsselbund)
public struct SyncRecord: Codable, Equatable {
    public struct Push: Codable, Equatable {
        public var id: String
        public var state: AppState
    }

    public var device: String
    public var gist: String?
    /// Nummer und Stand des letzten bestätigten Abgleichs
    public var ack: String?
    public var base: AppState?
    /// Geschrieben, aber noch nicht bestätigt
    public var push: Push?
    /// Letzter gelungener Abgleich
    public var at: Date?

    public init(device: String = SyncPlan.newId()) { self.device = device }
}

public enum SyncPlan {
    public static let file = "kopfkapital.json"

    public static func newId() -> String { String(UUID().uuidString.lowercased().filter { $0 != "-" }.prefix(16)) }

    /// Sieht der Text wie ein GitHub-Schlüssel aus?
    public static func isToken(_ t: String) -> Bool {
        t.range(of: "^(ghp_|github_pat_|gho_)[A-Za-z0-9_]{20,}$", options: .regularExpression) != nil
    }

    /// Gemeinsam sind Fortschritt und Tagesziel. Töne, Vibration und Erinnerung stellt jedes Gerät für sich ein.
    static func own(_ s: AppState, _ local: AppState) -> AppState {
        var out = s
        out.settings = local.settings
        out.settings.goal = s.settings.goal
        return out
    }

    /// Eine Runde: eigener Stand + fremde Datei → neuer Stand, neue Datei (nil: nichts zu schreiben)
    public static func plan(local: AppState, file: SyncFile?, rec old: SyncRecord, id: String) -> (state: AppState, file: SyncFile?, rec: SyncRecord) {
        var rec = old
        let seen = file?.acks[rec.device]
        if let p = rec.push, seen == p.id {
            rec.ack = p.id
            rec.base = p.state
        }
        let known = rec.ack != nil && seen == rec.ack
        let state = file.map { own(AppState.mergeSync(local: local, remote: $0.state, base: known ? rec.base : nil), local) } ?? local
        if let file, known, state == own(file.state, local) {
            rec.base = state
            rec.push = nil
            return (state, nil, rec)
        }
        rec.push = .init(id: id, state: state)
        return (state, SyncFile(acks: (file?.acks ?? [:]).merging([rec.device: id]) { $1 }, state: state), rec)
    }
}

/// Warum ein Abgleich nicht geklappt hat
public enum SyncProblem: String, Error, CaseIterable {
    case offline, auth, scope, busy, broken, error

    public var text: String {
        switch self {
        case .offline: return tr("Gerade keine Verbindung. Sobald du wieder online bist, geht es weiter.")
        case .auth: return tr("GitHub nimmt den Schlüssel nicht mehr an. Erstelle einen neuen und füge ihn hier ein.")
        case .scope: return tr("Dem Schlüssel fehlt das Recht „gist“. Erstelle ihn über den Knopf oben neu.")
        case .busy: return tr("GitHub macht gerade eine Pause. In ein paar Minuten geht es von selbst weiter.")
        case .broken: return tr("Die gemeinsame Datei ist beschädigt. Lösche sie auf gist.github.com, dann wird sie neu angelegt.")
        case .error: return tr("Der Abgleich hat nicht geklappt. Er wird später noch einmal versucht.")
        }
    }
}

/// Anfrage an https://api.github.com/gists
public struct SyncRequest {
    public var method = "GET"
    /// Hinter „/gists“, z. B. „/abc123“ oder „?per_page=100&page=1“
    public var path: String
    public var token: String
    public var body: Data?
}

public struct SyncReply {
    public var status: Int
    public var data: Data
    /// Keine Anfragen mehr übrig
    public var exhausted: Bool

    public init(status: Int, data: Data, exhausted: Bool = false) {
        self.status = status
        self.data = data
        self.exhausted = exhausted
    }
}

/// Spricht mit GitHub und führt die Runden aus. Netz, Speicher und Lernstand kommen von außen, damit sich alles testen lässt.
@MainActor
public final class SyncEngine {
    public enum Status: Equatable {
        case idle, busy, ok
        case failed(SyncProblem)
    }

    public private(set) var status = Status.idle
    public private(set) var token: String?
    public private(set) var record: SyncRecord

    /// Eigener Stand (nil: noch nicht geladen, dann passiert nichts)
    public var get: () -> AppState?
    /// Zusammengeführten Stand übernehmen
    public var apply: (AppState) -> Void
    public var changed: () -> Void = {}
    private let keep: (String?, SyncRecord) -> Void
    private let send: (SyncRequest) async throws -> SyncReply
    private var running: Task<Void, Never>?
    private var again = false

    /// keep: Schlüssel und Merkzettel ablegen (Schlüssel nil: getrennt) · send: wirft nur, wenn keine Antwort ankam
    public init(token: String?, record: SyncRecord?, get: @escaping () -> AppState?, apply: @escaping (AppState) -> Void,
                keep: @escaping (String?, SyncRecord) -> Void, send: @escaping (SyncRequest) async throws -> SyncReply) {
        self.token = token
        self.record = record ?? SyncRecord()
        self.get = get
        self.apply = apply
        self.keep = keep
        self.send = send
    }

    public var connected: Bool { token != nil }

    private func save(_ change: (inout SyncRecord) -> Void) {
        change(&record)
        keep(token, record)
    }

    private func set(_ s: Status) {
        status = s
        changed()
    }

    // MARK: GitHub

    private struct Gist: Decodable {
        struct File: Decodable {
            let content: String?
            let truncated: Bool?
        }
        let id: String
        let created_at: String?
        let files: [String: File?]?
        var progress: File? { files?[SyncPlan.file] ?? nil }
    }

    /// nil: nicht gefunden
    private func call(_ path: String, _ method: String = "GET", _ body: Data? = nil) async throws -> Data? {
        guard let token else { throw SyncProblem.error }
        let r: SyncReply
        do { r = try await send(SyncRequest(method: method, path: path, token: token, body: body)) } catch { throw SyncProblem.offline }
        switch r.status {
        case 200 ..< 300: return r.data
        case 404: return nil
        case 401: throw SyncProblem.auth
        case _ where r.status == 429 || r.exhausted: throw SyncProblem.busy
        case 403: throw SyncProblem.scope
        default: throw SyncProblem.error
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, _ d: Data) throws -> T {
        guard let x = try? JSONDecoder().decode(type, from: d) else { throw SyncProblem.error }
        return x
    }

    /// Gemeinsame Datei suchen; die älteste zählt, falls zwei Geräte gleichzeitig eine angelegt haben
    private func find() async throws -> String? {
        var hits: [Gist] = []
        for page in 1 ... 10 {
            let list = try await call("?per_page=100&page=\(page)").map { try decode([Gist].self, $0) } ?? []
            hits += list.filter { $0.progress != nil }
            if list.count < 100 { break }
        }
        return hits.min { ($0.created_at ?? "") < ($1.created_at ?? "") }?.id
    }

    private func read(_ id: String) async throws -> SyncFile? {
        guard let d = try await call("/" + id), let f = try decode(Gist.self, d).progress else { return nil }
        guard f.truncated != true, let text = f.content, let file = try? JSONDecoder().decode(SyncFile.self, from: Data(text.utf8)) else {
            throw SyncProblem.broken
        }
        return file
    }

    private func body(_ f: SyncFile, new: Bool) throws -> Data {
        struct Content: Encodable { let content: String }
        struct Body: Encodable {
            let description: String?
            let `public`: Bool?
            let files: [String: Content]
        }
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        let text = String(decoding: try e.encode(f), as: UTF8.self)
        return try e.encode(Body(description: new ? "Kopfkapital: Lernstand für den Abgleich" : nil, public: new ? false : nil,
                                 files: [SyncPlan.file: Content(content: text)]))
    }

    private func cycle() async throws {
        let mine = token
        var file: SyncFile?
        if let id = record.gist { file = try await read(id) }
        if file == nil {
            // Noch nie verbunden oder die Datei wurde gelöscht
            let id = try await find()
            if let id { file = try await read(id) }
            guard token == mine else { return }
            save { $0.gist = id }
        }
        // Inzwischen getrennt oder neu verbunden? Ab hier bis apply ohne Warten: Der Stand ändert sich nicht dazwischen
        guard token == mine, let local = get() else { return }
        let p = SyncPlan.plan(local: local, file: file, rec: record, id: SyncPlan.newId())
        // Erst merken, dann übernehmen: Bricht es dazwischen ab, wird beim nächsten Mal neu gerechnet statt doppelt gezählt
        save { $0 = p.rec }
        if p.state != local { apply(p.state) }
        if let out = p.file, let push = p.rec.push {
            let data: Data?
            if file != nil, let id = record.gist { data = try await call("/" + id, "PATCH", body(out, new: false)) }
            else { data = try await call("", "POST", body(out, new: true)) }
            // Ohne das Recht „gist“ antwortet GitHub mit „nicht gefunden“
            guard let data else { throw SyncProblem.scope }
            let id = try decode(Gist.self, data).id
            guard token == mine else { return }
            save {
                $0.gist = id
                $0.ack = push.id
                $0.base = push.state
                $0.push = nil
            }
        }
        guard token == mine else { return }
        save { $0.at = Date() }
    }

    // MARK: Bedienung

    /// Jetzt abgleichen. Läuft schon einer, folgt danach noch einer. Fehler stehen in `status`.
    public func run() async {
        guard connected else { return }
        if let running {
            again = true
            return await running.value
        }
        let mine = token
        set(.busy)
        let t = Task { @MainActor in
            var end = Status.ok
            do {
                repeat {
                    again = false
                    try await cycle()
                } while again && token == mine
            } catch { end = .failed(error as? SyncProblem ?? .error) }
            running = nil
            // Inzwischen getrennt? Dann gibt es nichts mehr anzuzeigen
            set(token == mine ? end : .idle)
        }
        running = t
        await t.value
    }

    /// Schlüssel eintragen und gleich abgleichen. Ohne Verbindung bleibt er eingetragen (Ergebnis `.failed(.offline)`),
    /// bei anderen Fehlern gilt wieder der vorige.
    @discardableResult
    public func connect(_ text: String) async -> Status {
        await running?.value
        let old = (token, record)
        token = text.trimmingCharacters(in: .whitespacesAndNewlines)
        save { $0 = SyncRecord(device: old.1.device) }
        await run()
        if status == .ok || status == .failed(.offline) { return status }
        let end = status
        (token, record) = old
        keep(token, record)
        set(token == nil ? .idle : end)
        return end
    }

    /// Dieses Gerät trennen (Fortschritt und gemeinsame Datei bleiben)
    public func disconnect() {
        token = nil
        record = SyncRecord()
        keep(nil, record)
        set(.idle)
    }
}
