import Foundation
import XCTest
@testable import KopfkapitalCore

// Abgleich gegen ein nachgebautes GitHub – dieselben Fälle wie tests/sync.test.mjs. Dass eine Runde auf denselben Stand
// und dieselbe Datei kommt wie in der Web-App, prüft WebParityTests.

private let token = "ghp_" + String(repeating: "a", count: 36)

@MainActor
private final class GitHub {
    struct Gist {
        let id: String, created: String
        var files: [String: String]
    }

    var gists: [Gist] = []
    var online = true
    var loseReply = false
    var scope = true
    var token = "ghp_" + String(repeating: "a", count: 36)
    var log: [String] = []
    var before: (() async -> Void)?

    private func json(_ g: Gist) -> [String: Any] {
        ["id": g.id, "created_at": g.created, "files": g.files.mapValues { ["content": $0, "truncated": false] }]
    }

    private func reply(_ status: Int, _ body: Any = [String: Any]()) -> SyncReply {
        SyncReply(status: status, data: try! JSONSerialization.data(withJSONObject: body))
    }

    func send(_ r: SyncRequest) async throws -> SyncReply {
        guard online else { throw URLError(.notConnectedToInternet) }
        log.append(r.method + " " + (r.path.split(separator: "?", omittingEmptySubsequences: false).first.map(String.init) ?? ""))
        guard r.token == token else { return reply(401) }
        if r.method == "GET" {
            if r.path.hasPrefix("?") { return reply(200, scope && r.path.hasSuffix("page=1") ? gists.map(json) : []) }
            return gists.first { "/" + $0.id == r.path }.map { reply(200, json($0)) } ?? reply(404)
        }
        guard scope else { return reply(404) }
        await before?()
        let body = try JSONSerialization.jsonObject(with: r.body!) as! [String: Any]
        let files = (body["files"] as! [String: [String: String]]).mapValues { $0["content"]! }
        let k: Int
        if r.method == "POST" {
            XCTAssertEqual(body["public"] as? Bool, false)
            gists.append(Gist(id: "g\(gists.count + 1)", created: "2026-12-22T0\(gists.count)", files: files))
            k = gists.count - 1
        } else {
            guard let i = gists.firstIndex(where: { "/" + $0.id == r.path }) else { return reply(404) }
            gists[i].files = files
            k = i
        }
        if loseReply {
            loseReply = false
            throw URLError(.networkConnectionLost)
        }
        return reply(200, json(gists[k]))
    }
}

@MainActor
private final class Device {
    static var clock = 1000
    let hub: GitHub
    var state = AppState(today: "2026-12-01")
    var disk: (token: String?, record: Data?) = (nil, nil)
    var sync: SyncEngine!

    init(_ hub: GitHub) {
        self.hub = hub
        restart()
    }

    func restart() {
        sync = SyncEngine(token: disk.token, record: disk.record.flatMap { try? JSONDecoder().decode(SyncRecord.self, from: $0) },
                          get: { [unowned self] in state }, apply: { [unowned self] in state = $0 },
                          keep: { [unowned self] in disk = ($0, try! JSONEncoder().encode($1)) }, send: { [hub] in try await hub.send($0) })
    }

    func learn(_ xp: Int, day: String = "2026-12-22", skill: String = "add") {
        var d = state.days[day] ?? DayStat()
        d.xp += xp
        d.n += 1
        d.c += 7
        d.t += 8
        d.ms += 60000
        d.rt += 8000
        d.rn += 8
        d.p += 1
        state.days[day] = d
        for k in 0 ..< 8 { state.recordAnswer(skill, k > 0, ms: 1000, today: day) }
        Self.clock += 1
        state.updatedAt = Self.clock
    }
}

@MainActor
final class SyncTests: XCTestCase {
    private func pair(learned: Int = 10) async -> (GitHub, Device, Device) {
        let g = GitHub()
        let a = Device(g), b = Device(g)
        a.learn(learned)
        await a.sync.connect(token)
        await b.sync.connect(token)
        XCTAssertEqual(a.sync.status, .ok)
        XCTAssertEqual(b.sync.status, .ok)
        XCTAssertEqual(g.gists.count, 1, "keine zweite Datei")
        XCTAssertEqual(a.state, b.state)
        return (g, a, b)
    }

    func testToken() {
        XCTAssertTrue(SyncPlan.isToken(token) && SyncPlan.isToken("github_pat_" + String(repeating: "x", count: 40)))
        for t in ["KK1:abc", "", "ghp_kurz", token + " x"] { XCTAssertFalse(SyncPlan.isToken(t), t) }
    }

    func testBothDirections() async {
        let (_, a, b) = await pair(learned: 15)
        b.learn(10)
        await b.sync.run()
        await a.sync.run()
        XCTAssertEqual(a.state.totalXP, 25)
        XCTAssertEqual(a.state, b.state)
    }

    func testLearnedOfflineOnBoth() async {
        let (g, a, b) = await pair()
        g.online = false
        a.learn(15)
        b.learn(20)
        b.learn(5, skill: "sub")
        await a.sync.run()
        await b.sync.run()
        XCTAssertEqual(a.sync.status, .failed(.offline))
        g.online = true
        for d in [a, b, a, b, a] { await d.sync.run() }
        XCTAssertEqual(a.state.totalXP, 50)
        XCTAssertEqual(a.state.lessonsDone, 4)
        XCTAssertEqual(a.state.skills["add"]?.t, 24)
        XCTAssertEqual(a.state.days["2026-12-22"]?.rn, 32)
        XCTAssertEqual(a.state, b.state)
    }

    func testNothingNewOnlyReads() async {
        let (g, a, b) = await pair()
        await a.sync.run()
        await b.sync.run()
        g.log = []
        a.restart()
        await a.sync.run()
        XCTAssertEqual(g.log, ["GET /g1"])
        XCTAssertEqual(a.sync.status, .ok)
    }

    func testLostReplyIsNotCountedTwice() async {
        let (g, a, b) = await pair()
        a.learn(15)
        g.loseReply = true
        await a.sync.run()
        XCTAssertEqual(a.sync.status, .failed(.offline))
        b.learn(20)
        await b.sync.run()
        a.restart()
        await a.sync.run()
        XCTAssertEqual(a.state.totalXP, 45)
        await b.sync.run()
        XCTAssertEqual(a.state, b.state)
    }

    func testWritingAtTheSameMoment() async {
        let (g, a, b) = await pair()
        a.learn(15)
        b.learn(40)
        g.before = {
            g.before = nil
            await b.sync.run()
        }
        await a.sync.run()
        for d in [b, a, b] { await d.sync.run() }
        XCTAssertGreaterThanOrEqual(a.state.totalXP, 50)
        XCTAssertEqual(a.state, b.state)
    }

    func testLearnedMeanwhile() async {
        let (g, a, _) = await pair()
        a.learn(5)
        g.before = {
            g.before = nil
            a.learn(15)
            Task { await a.sync.run() }
            await Task.yield()
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        await a.sync.run()
        let file = try? JSONDecoder().decode(SyncFile.self, from: Data(g.gists[0].files[SyncPlan.file]!.utf8))
        XCTAssertEqual(file?.state.totalXP, 30)
        XCTAssertEqual(a.state.totalXP, 30)
    }

    func testResetReachesOtherDevice() async {
        let (_, a, b) = await pair()
        a.state = AppState(today: "2026-12-22")
        Device.clock += 1000
        a.state.resetAt = Device.clock
        a.state.updatedAt = Device.clock
        await a.sync.run()
        await b.sync.run()
        XCTAssertEqual(b.state.totalXP, 0)
        b.learn(10)
        await b.sync.run()
        await a.sync.run()
        XCTAssertEqual(a.state.totalXP, 10)
    }

    /// Nur das Tagesziel gilt überall; die Erinnerung auf dem iPhone darf die Web-App nicht ausschalten
    func testSettings() async {
        let g = GitHub()
        let phone = Device(g), web = Device(g)
        phone.state.settings.reminder = true
        phone.state.settings.reminderHour = 7
        phone.learn(10)
        await phone.sync.connect(token)
        web.state.settings.sound = false
        web.state.settings.goal = 50
        web.learn(5, day: "2026-12-20")
        await web.sync.connect(token)
        for d in [phone, web, phone] { await d.sync.run() }
        XCTAssertTrue(phone.state.settings.reminder && phone.state.settings.sound)
        XCTAssertEqual(phone.state.settings.reminderHour, 7)
        XCTAssertFalse(web.state.settings.reminder || web.state.settings.sound)
        XCTAssertEqual(phone.state.settings.goal, 50)
        XCTAssertEqual(phone.state.totalXP, 15)
        g.log = []
        for d in [phone, web, phone] { await d.sync.run() }
        XCTAssertTrue(g.log.allSatisfy { $0.hasPrefix("GET") }, "\(g.log)")
    }

    func testWrongKeyIsNotKept() async {
        let g = GitHub()
        let a = Device(g)
        let bad = await a.sync.connect("ghp_" + String(repeating: "b", count: 36))
        XCTAssertEqual(bad, .failed(.auth))
        XCTAssertFalse(a.sync.connected)
        XCTAssertNil(a.disk.token)
        g.scope = false
        let none = await a.sync.connect(token)
        XCTAssertEqual(none, .failed(.scope))
        XCTAssertFalse(a.sync.connected)
        // Ohne Verbindung bleibt der Schlüssel eingetragen
        g.scope = true
        g.online = false
        let off = await a.sync.connect(" \(token)\n")
        XCTAssertEqual(off, .failed(.offline))
        XCTAssertEqual(a.disk.token, token)
        g.online = true
        a.restart()
        await a.sync.run()
        XCTAssertEqual(a.sync.status, .ok)
    }

    func testRevokedKey() async {
        let (g, a, _) = await pair()
        g.token = "anders"
        a.learn(10)
        await a.sync.run()
        XCTAssertEqual(a.sync.status, .failed(.auth))
        XCTAssertTrue(a.sync.connected)
        XCTAssertEqual(a.state.totalXP, 20)
    }

    func testDeletedOrBrokenFile() async {
        let (g, a, _) = await pair()
        g.gists = []
        a.learn(10)
        await a.sync.run()
        XCTAssertEqual(a.sync.status, .ok)
        XCTAssertEqual(a.state.totalXP, 20)
        XCTAssertEqual(g.gists.count, 1)
        g.gists[0].files[SyncPlan.file] = "{\"app\":\"kopf"
        await a.sync.run()
        XCTAssertEqual(a.sync.status, .failed(.broken))
        XCTAssertEqual(g.gists[0].files[SyncPlan.file], "{\"app\":\"kopf")
    }

    func testNotLoadedYet() async {
        let g = GitHub()
        let a = Device(g)
        a.sync.get = { nil }
        await a.sync.connect(token)
        XCTAssertTrue(g.gists.isEmpty, "Ein noch nicht geladener Stand wird nicht hochgeladen")
    }

    func testDisconnect() async {
        let (g, a, _) = await pair()
        a.sync.disconnect()
        XCTAssertNil(a.disk.token)
        XCTAssertEqual(a.sync.status, .idle)
        g.log = []
        await a.sync.run()
        XCTAssertTrue(g.log.isEmpty)
        XCTAssertEqual(a.state.totalXP, 10)
    }

    /// Der Schlüssel darf nie in Lernstand, Merkzettel oder Datei landen
    func testKeyStaysOut() async {
        let (g, a, _) = await pair()
        for text in [String(decoding: a.disk.record!, as: UTF8.self), String(decoding: a.state.json(), as: UTF8.self), g.gists[0].files[SyncPlan.file]!] {
            XCTAssertFalse(text.contains("ghp_"))
        }
    }
}
