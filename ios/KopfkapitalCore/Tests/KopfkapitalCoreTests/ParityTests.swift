import Foundation
import XCTest
@testable import KopfkapitalCore

// Vergleicht die Swift-Generatoren mit der JavaScript-Version: gleicher Seed → gleiche Aufgabe.
// Die Vergleichsdaten erzeugt `node tools/ios-fixtures.mjs`. Mit KK_FIXTURES=/pfad.json lässt sich
// eine größere Datei prüfen.

struct FixRaw: Decodable {
    let q: String
    let story: String?
    let label: String?
    let a: Double?
    let unit: String?
    let expr: Bool?
    let steps: [String]?
    let wrong: [Double?]?
    let options: [String]?
    let correct: Int?
    let tf: Bool?
    let dec: Int?
    let noMC: Bool?
    let noTF: Bool?
}

struct FixQuestion: Decodable {
    let skill: String
    let level: Int
    let story: String
    let prompt: String
    let unit: String
    let expr: Bool
    let steps: [String]
    let type: String
    let label: String
    let options: [String]?
    let correctIndex: Int?
    let correctBool: Bool?
    let answer: Double?
    let answerText: String
    let claim: String?

    enum K: String, CodingKey { case skill, level, story, prompt, unit, expr, steps, type, label, options, correct, answer, answerText, claim }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        skill = try c.decode(String.self, forKey: .skill)
        level = try c.decode(Int.self, forKey: .level)
        story = try c.decode(String.self, forKey: .story)
        prompt = try c.decode(String.self, forKey: .prompt)
        unit = try c.decode(String.self, forKey: .unit)
        expr = try c.decode(Bool.self, forKey: .expr)
        steps = try c.decode([String].self, forKey: .steps)
        type = try c.decode(String.self, forKey: .type)
        label = try c.decode(String.self, forKey: .label)
        options = try c.decodeIfPresent([String].self, forKey: .options)
        correctIndex = try? c.decodeIfPresent(Int.self, forKey: .correct)
        correctBool = try? c.decodeIfPresent(Bool.self, forKey: .correct)
        answer = try c.decodeIfPresent(Double.self, forKey: .answer)
        answerText = try c.decode(String.self, forKey: .answerText)
        claim = try c.decodeIfPresent(String.self, forKey: .claim)
    }
}

struct Fixtures: Decodable {
    struct RawEntry: Decodable { let skill: String; let lv: Int; let seed: Int; let r: FixRaw }
    struct QEntry: Decodable { let skill: String; let lv: Int; let seed: Int; let q: FixQuestion; let hints: [String]? }
    struct PoolItem: Decodable { let id: String; let lv: Int; let w: Double }
    struct LessonEntry: Decodable {
        let kind: String
        let seed: Int
        let skill: String?
        let lv: Int?
        let unit: Int?
        let earlier: [String]?
        let pool: [PoolItem]?
        let count: Int?
        let from: Int?
        let target: Int?
        let qs: [FixQuestion]
    }
    struct CardJSON: Decodable {
        let p: String?, f: String?, ex: String?, steps: [String]?, tip: String?, table: [[String]]?
    }
    struct SkillMeta: Decodable { let id: String; let title: String; let sym: String?; let icon: String?; let desc: String; let card: [CardJSON] }
    struct UnitMeta: Decodable { let id: String; let title: String; let desc: String; let color: String; let skills: [SkillMeta] }

    let raw: [RawEntry]
    let questions: [QEntry]
    let lessons: [LessonEntry]
    let meta: [UnitMeta]?

    static func load() throws -> Fixtures {
        let url: URL
        if let p = ProcessInfo.processInfo.environment["KK_FIXTURES"] {
            url = URL(fileURLWithPath: p)
        } else {
            url = Bundle.module.url(forResource: "parity", withExtension: "json", subdirectory: "Fixtures")!
        }
        return try JSONDecoder().decode(Fixtures.self, from: Data(contentsOf: url))
    }
}

func same(_ a: Double?, _ b: Double?) -> Bool {
    switch (a, b) {
    case (nil, nil): return true
    case let (x?, y?): return x == y || (x.isNaN && y.isNaN)
    default: return false
    }
}

func diffRaw(_ s: Raw, _ j: FixRaw) -> [String] {
    var d: [String] = []
    func chk(_ name: String, _ ok: Bool, _ sv: Any?, _ jv: Any?) {
        if !ok { d.append("\(name): swift=\(String(describing: sv)) js=\(String(describing: jv))") }
    }
    chk("q", s.q == j.q, s.q, j.q)
    chk("story", nonEmpty(s.story) == nonEmpty(j.story), s.story, j.story)
    chk("label", nonEmpty(s.label) == nonEmpty(j.label), s.label, j.label)
    let sa: Double? = s.a.map { $0.isFinite ? $0 : .nan }
    chk("a", same(sa.flatMap { $0.isNaN ? nil : $0 }, j.a), s.a, j.a)
    chk("unit", nonEmpty(s.unit) == nonEmpty(j.unit), s.unit, j.unit)
    chk("expr", s.expr == (j.expr ?? false), s.expr, j.expr)
    chk("steps", s.steps == (j.steps ?? []), s.steps, j.steps)
    let sw = s.wrong?.map { $0.isFinite ? Optional($0) : nil }
    let jw = j.wrong
    chk("wrong", (sw == nil && jw == nil) || (sw != nil && jw != nil && sw!.count == jw!.count && zip(sw!, jw!).allSatisfy { same($0, $1) }), sw, jw)
    chk("options", s.options == j.options, s.options, j.options)
    chk("correct", s.correct == j.correct, s.correct, j.correct)
    chk("tf", s.tf == j.tf, s.tf, j.tf)
    chk("dec", s.dec == j.dec, s.dec, j.dec)
    chk("noMC", s.noMC == (j.noMC ?? false), s.noMC, j.noMC)
    chk("noTF", s.noTF == (j.noTF ?? false), s.noTF, j.noTF)
    return d
}

func diffQuestion(_ s: Question, _ j: FixQuestion) -> [String] {
    var d: [String] = []
    func chk(_ name: String, _ ok: Bool, _ sv: Any?, _ jv: Any?) {
        if !ok { d.append("\(name): swift=\(String(describing: sv)) js=\(String(describing: jv))") }
    }
    chk("skill", s.skill == j.skill, s.skill, j.skill)
    chk("level", s.level == j.level, s.level, j.level)
    chk("story", s.story == singular(j.story), s.story, j.story)
    chk("prompt", s.prompt == singular(j.prompt), s.prompt, j.prompt)
    chk("unit", s.unit == j.unit, s.unit, j.unit)
    chk("expr", s.expr == j.expr, s.expr, j.expr)
    chk("steps", s.steps == j.steps.map { singular($0) }, s.steps, j.steps)
    chk("type", s.type.rawValue == j.type, s.type, j.type)
    chk("label", s.label == j.label, s.label, j.label)
    chk("options", s.options == j.options?.map { singular($0) }, s.options, j.options)
    chk("correctIndex", s.correctIndex == j.correctIndex, s.correctIndex, j.correctIndex)
    chk("correctBool", s.correctBool == j.correctBool, s.correctBool, j.correctBool)
    chk("answer", same(s.answer, j.answer), s.answer, j.answer)
    chk("answerText", s.answerText == singular(j.answerText), s.answerText, j.answerText)
    chk("claim", s.claim == j.claim.map { singular($0) }, s.claim, j.claim)
    return d
}

/// Bewusste Abweichungen: Hier rechnet die Web-Version falsch, die Swift-Version richtig (siehe RobustnessTests).
/// Erkannt wird die fehlerhafte JS-Aufgabe an ihren eigenen Zahlen; nur die betroffenen Felder bleiben
/// ungeprüft. Beide Korrekturen ziehen keine zusätzlichen Zufallszahlen – dass alle folgenden Aufgaben
/// gleich bleiben, zeigt der Lektionsvergleich.
enum KnownFix {
    static func skipped(_ skill: String, story: String?, steps: [String]?) -> Set<String> {
        // Kreditkosten: 6.000/12.000/24.000 € in 36 Raten ergaben eine krumme, gerundet angezeigte Rate.
        if skill == "rate", let s = story, s.contains(" wird mit 36 Monatsraten zu je "),
           ["6.000", "12.000", "24.000"].contains(where: { s.hasPrefix("Ein Kredit über \($0)\u{A0}€") }) {
            return ["story", "steps", "wrong", "options", "claim"]
        }
        // Aktienkurs: „1 % = 3 € : 8 = 0,38 €“ – mal 100 ergibt nicht den Kurs im nächsten Schritt.
        if skill == "akt", let st = steps, st.count == 3, st[1].hasPrefix("1 % = "), st[2].hasPrefix("100 % = "),
           abs(number(after: " = ", in: st[1], last: true) * 100 - number(after: "100 % = ", in: st[2])) > 1e-6 {
            return ["steps"]
        }
        return []
    }

    static func filter(_ d: [String], _ skip: Set<String>) -> [String] {
        skip.isEmpty ? d : d.filter { line in !skip.contains { line.hasPrefix($0 + ":") } }
    }
}

final class ParityTests: XCTestCase {
    override func tearDown() { Rand.setSeed(nil) }

    func testGeneratorsMatchJavaScript() throws {
        let fx = try Fixtures.load()
        var checked = 0
        var failures: [String] = []
        for e in fx.raw {
            guard let skill = Curriculum.skills[e.skill] else { continue }
            Rand.setSeed(e.seed)
            let r = skill.generate(e.lv)
            let d = KnownFix.filter(diffRaw(r, e.r), KnownFix.skipped(e.skill, story: e.r.story, steps: e.r.steps))
            checked += 1
            if !d.isEmpty { failures.append("\(e.skill) Stufe \(e.lv) Seed \(e.seed):\n  " + d.joined(separator: "\n  ")) }
        }
        XCTAssertGreaterThan(checked, 0)
        print("Parität geprüft für:", Set(fx.raw.map(\.skill).filter { Curriculum.skills[$0] != nil }).sorted().joined(separator: " "), "(\(checked) Rohaufgaben)")
        XCTAssert(failures.isEmpty, "\(failures.count) von \(checked) Rohaufgaben weichen ab:\n" + failures.prefix(15).joined(separator: "\n"))
    }

    func testQuestionsMatchJavaScript() throws {
        let fx = try Fixtures.load()
        var checked = 0
        var failures: [String] = []
        for e in fx.questions {
            guard Curriculum.skills[e.skill] != nil else { continue }
            Rand.setSeed(e.seed)
            let q = Engine.makeQuestion(e.skill, e.lv)
            let d = KnownFix.filter(diffQuestion(q, e.q), KnownFix.skipped(e.skill, story: e.q.story, steps: e.q.steps))
            checked += 1
            if !d.isEmpty { failures.append("\(e.skill) Stufe \(e.lv) Seed \(e.seed):\n  " + d.joined(separator: "\n  ")) }
        }
        XCTAssertGreaterThan(checked, 0)
        XCTAssert(failures.isEmpty, "\(failures.count) von \(checked) Aufgaben weichen ab:\n" + failures.prefix(15).joined(separator: "\n"))
    }

    func testLessonsMatchJavaScript() throws {
        let fx = try Fixtures.load()
        var failures: [String] = []
        var checked = 0
        for l in fx.lessons {
            let needed: [String]
            switch l.kind {
            case "skill": needed = [l.skill!]
            case "review": needed = Curriculum.units.indices.contains(l.unit!) ? Curriculum.units[l.unit!].skills.map(\.id) + l.earlier! : ["?"]
            case "mixed", "exam", "custom": needed = l.pool!.map(\.id)
            default: needed = (l.from! ..< l.target!).flatMap { Curriculum.units.indices.contains($0) ? Curriculum.units[$0].skills.map(\.id) : ["?"] }
            }
            guard needed.allSatisfy({ Curriculum.skills[$0] != nil }) else { continue }
            Rand.setSeed(l.seed)
            let qs: [Question]
            switch l.kind {
            case "skill": qs = Engine.skillLesson(l.skill!, l.lv!)
            case "review": qs = Engine.reviewLesson(l.unit!, 10, l.earlier!)
            case "mixed": qs = Engine.mixedLesson(l.pool!.map { Engine.PoolItem(id: $0.id, lv: $0.lv, w: $0.w) }, 10)
            case "exam": qs = Engine.examLesson(l.pool!.map { Engine.PoolItem(id: $0.id, lv: $0.lv, w: $0.w) })
            case "custom": qs = Engine.customLesson(l.pool!.map { Engine.PoolItem(id: $0.id, lv: $0.lv, w: $0.w) }, l.count!)
            default: qs = Engine.jumpLesson(l.from!, l.target!)
            }
            checked += 1
            if qs.count != l.qs.count {
                failures.append("\(l.kind) Seed \(l.seed): \(qs.count) statt \(l.qs.count) Aufgaben")
                continue
            }
            for (i, (s, j)) in zip(qs, l.qs).enumerated() {
                let d = KnownFix.filter(diffQuestion(s, j), KnownFix.skipped(j.skill, story: j.story, steps: j.steps))
                if !d.isEmpty {
                    failures.append("\(l.kind) Seed \(l.seed) Aufgabe \(i):\n  " + d.joined(separator: "\n  "))
                    break
                }
            }
        }
        XCTAssert(failures.isEmpty, "\(failures.count) von \(checked) Lektionen weichen ab:\n" + failures.prefix(10).joined(separator: "\n"))
    }

    func testCurriculumTextsMatchJavaScript() throws {
        let fx = try Fixtures.load()
        guard let meta = fx.meta else { throw XCTSkip("Vergleichsdaten ohne Lehrplan-Texte") }
        XCTAssertEqual(meta.map(\.id), Curriculum.units.map(\.id))
        var diffs: [String] = []
        for (mu, u) in zip(meta, Curriculum.units) {
            if mu.title != u.title || mu.desc != u.desc || mu.color != u.color { diffs.append("Einheit \(u.id)") }
            if mu.skills.map(\.id) != u.skills.map(\.id) { diffs.append("Einheit \(u.id): Themen"); continue }
            for (ms, s) in zip(mu.skills, u.skills) {
                if ms.title != s.title { diffs.append("\(s.id) Titel: \(s.title) ≠ \(ms.title)") }
                if ms.desc != s.desc { diffs.append("\(s.id) Beschreibung") }
                if ms.sym != s.sym || ms.icon != s.icon { diffs.append("\(s.id) Symbol") }
                let jc: [CardBlock] = ms.card.map { c in
                    if let p = c.p { return .p(p) }
                    if let f = c.f { return .f(f) }
                    if let ex = c.ex { return .ex(ex, c.steps ?? []) }
                    if let t = c.tip { return .tip(t) }
                    return .table(c.table ?? [])
                }
                if jc != s.card {
                    for (i, (a, b)) in zip(jc, s.card).enumerated() where a != b { diffs.append("\(s.id) Karte \(i): \(b) ≠ \(a)") }
                    if jc.count != s.card.count { diffs.append("\(s.id) Karte: \(s.card.count) statt \(jc.count) Bausteine") }
                }
            }
        }
        XCTAssert(diffs.isEmpty, diffs.joined(separator: "\n"))
    }
}
