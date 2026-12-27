import Foundation

/// Fertige Aufgabe für die Oberfläche.
public struct Question: Codable, Identifiable, Equatable {
    public enum Kind: String, Codable { case input, choice, tf }

    public var id: Int
    public var skill: String
    public var level: Int
    /// Sachtext (leer bei reinen Rechenausdrücken)
    public var story: String
    /// Frage bzw. Rechenausdruck
    public var prompt: String
    /// Einheit der Antwort ("€", "%", "Tage" …)
    public var unit: String
    /// true: Rechenausdruck groß anzeigen
    public var expr: Bool
    public var steps: [String]
    public var type: Kind
    public var label: String
    public var options: [String]?
    public var correctIndex: Int?
    public var correctBool: Bool?
    /// Richtiger Zahlenwert (nur bei Eingabe-Aufgaben)
    public var answer: Double?
    public var answerText: String
    /// Behauptung bei „Stimmt das?“ zu Sachaufgaben
    public var claim: String?
}

/// Aufgaben-Engine (Port von engine.js): Rohaufgaben → Eingabe / Auswahl / Stimmt-das, Lektionen bauen, prüfen.
public enum Engine {
    static var qid = 0

    /// Antwort des Nutzers.
    public enum Response {
        case text(String)
        case index(Int)
        case bool(Bool)
    }

    public struct PoolItem: Equatable, Codable {
        public var id: String
        public var lv: Int
        public var w: Double
        public init(id: String, lv: Int, w: Double) {
            self.id = id
            self.lv = lv
            self.w = w
        }
    }

    /// Plausible falsche Antworten ergänzen (nie 0: Das verrät sich sofort).
    public static func makeWrong(_ a: Double, _ given: [Double], _ n: Int = 3, _ maxDec: Int = 2) -> [Double] {
        func ok(_ x: Double) -> Bool { x.isFinite && x > 0 && abs(x - a) > 1e-9 && hasMaxDec(x, maxDec) }
        var out: [Double] = []
        func add(_ x0: Double) {
            let x = clean(x0)
            if ok(x), !out.contains(where: { abs($0 - x) < 1e-9 }) { out.append(x) }
        }
        shuffle(given).forEach(add)
        let mag: Double = abs(a) < 10 ? 1 : abs(a) < 100 ? pick([1, 2, 10]) : abs(a) < 1000 ? pick([10, 20, 50]) : pick([100, 50, 1000])
        let generic = [a + mag, a - mag, a * 10, a / 10, a + 2 * mag, a - 2 * mag, a * 2, a / 2, a + 1, a + 0.5]
        for g in generic {
            if out.count >= n { break }
            add(g)
        }
        return Array(out.prefix(n))
    }

    /// Rohaufgabe → fertige Aufgabe.
    public static func finalize(_ raw: Raw, _ skill: Skill, _ level: Int, forceInput: Bool = false) -> Question {
        var q = assemble(raw, skill, level, forceInput: forceInput)
        // Einzahl nach „1“ in allem, was man liest (Abweichung von der Web-Version, die „1 Monate“ schreibt)
        q.story = singular(q.story)
        q.prompt = singular(q.prompt)
        q.steps = q.steps.map { singular($0) }
        q.options = q.options?.map { singular($0) }
        q.claim = q.claim.map { singular($0) }
        q.answerText = singular(q.answerText)
        return q
    }

    private static func assemble(_ raw: Raw, _ skill: Skill, _ level: Int, forceInput: Bool) -> Question {
        let tidy = { (t: String) in t.replacingOccurrences(of: "..", with: ".") }
        qid += 1
        var q = Question(id: qid, skill: skill.id, level: level, story: tidy(raw.story ?? ""), prompt: tidy(raw.q),
                         unit: raw.unit ?? "", expr: raw.expr, steps: raw.steps.map(tidy), type: .input, label: "",
                         options: nil, correctIndex: nil, correctBool: nil, answer: nil, answerText: "", claim: nil)
        if let options = raw.options {
            q.type = .choice
            q.label = nonEmpty(raw.label) ?? "Wähle die richtige Antwort"
            q.options = options
            q.correctIndex = raw.correct ?? 0
            q.answerText = options[raw.correct ?? 0]
            return q
        }
        if let tf = raw.tf {
            q.type = .tf
            q.label = nonEmpty(raw.label) ?? "Stimmt das?"
            q.correctBool = tf
            q.answerText = tf ? "Stimmt" : "Stimmt nicht"
            return q
        }
        let a = clean(raw.a ?? 0)
        q.answer = a
        q.answerText = withUnit(a, q.unit)
        var kind = "input"
        if !forceInput {
            let r = rnd()
            let pc = level == 1 ? 0.12 : 0.15
            let pt = level == 1 ? 0.1 : 0.13
            if r < pc, !raw.noMC { kind = "choice" }
            else if r < pc + pt, !raw.noTF { kind = "tf" }
        }
        let dec = (raw.dec ?? 0) != 0 ? raw.dec! : 2
        if kind == "choice" {
            let wrong = makeWrong(a, raw.wrong ?? [], 3, dec)
            if wrong.count == 3 {
                let vals = shuffle([a] + wrong)
                q.type = .choice
                q.label = raw.expr ? "Wähle das richtige Ergebnis" : (nonEmpty(raw.label) ?? "Wähle die richtige Antwort")
                q.options = vals.map { withUnit($0, q.unit) }
                q.correctIndex = vals.firstIndex(of: a)
                q.answerText = q.options![q.correctIndex!]
                q.answer = nil
                return q
            }
        }
        if kind == "tf" {
            let wrong = makeWrong(a, raw.wrong ?? [], 1, dec)
            if !wrong.isEmpty {
                let truth = rnd() < 0.5
                let shown = truth ? a : wrong[0]
                q.type = .tf
                q.label = "Stimmt das?"
                if raw.expr {
                    q.prompt = "\(raw.q) = \(withUnit(shown, q.unit))"
                } else {
                    q.claim = "Antwort: \(withUnit(shown, q.unit))"
                    if let l = nonEmpty(raw.label), q.story.isEmpty { q.story = l }
                }
                q.correctBool = truth
                q.answerText = truth ? "Stimmt" : "Stimmt nicht – richtig ist \(withUnit(a, q.unit))"
                q.answer = nil
                return q
            }
        }
        q.type = .input
        q.label = nonEmpty(raw.label) ?? (raw.expr ? "Rechne im Kopf" : "Löse im Kopf")
        return q
    }

    public static func makeQuestion(_ skillId: String, _ level: Int, forceInput: Bool = false) -> Question {
        let skill = Curriculum.skill(skillId)
        return finalize(skill.generate(level), skill, level, forceInput: forceInput)
    }

    /// Prüft eine Antwort.
    public static func check(_ q: Question, _ resp: Response) -> Bool {
        switch (q.type, resp) {
        case let (.input, .text(s)):
            let v = parseInput(s)
            return v.isFinite && abs(v - (q.answer ?? .nan)) < 1e-6
        case let (.choice, .index(i)):
            return i == q.correctIndex
        case let (.tf, .bool(b)):
            return b == q.correctBool
        default:
            return false
        }
    }

    /// Woran sich zwei gleiche Aufgaben erkennen lassen
    private static func key(_ q: Question) -> String { q.prompt + "|" + q.story + "|" + (q.claim ?? "") }

    static func uniqueList(_ count: Int, _ makeOne: (Int) -> Question) -> [Question] {
        var list: [Question] = []
        var seen = Set<String>()
        var guardN = 0
        while list.count < count, guardN < count * 25 {
            guardN += 1
            let q = makeOne(list.count)
            if seen.insert(key(q)).inserted { list.append(q) }
        }
        return list
    }

    /// Neue Aufgabe dieser Art, die in `used` noch nicht vorkommt (nil: In 25 Versuchen war keine dabei)
    static func newQuestion(_ skillId: String, _ level: Int, besides used: [Question]) -> Question? {
        let seen = Set(used.map { key($0) })
        for _ in 0 ..< 25 {
            let q = makeQuestion(skillId, level)
            if !seen.contains(key(q)) { return q }
        }
        return nil
    }

    /// Lektion für eine Fertigkeit auf Stufe lv: langsam steigend (erst leichter, dann Zielstufe).
    public static func skillLesson(_ skillId: String, _ lv: Int, _ count: Int = 8) -> [Question] {
        let warm = lv > 1 ? Int(jsRound(Double(count) * 0.3)) : 0
        return uniqueList(count) { i in makeQuestion(skillId, i < warm ? lv - 1 : lv, forceInput: i == 0) }
    }

    /// Wiederholung (Tresor) einer Einheit: alle Fertigkeiten gemischt, Stufe 2–3, plus etwas aus früheren Einheiten.
    public static func reviewLesson(_ unitIdx: Int, _ count: Int = 10, _ earlierSkills: [String] = []) -> [Question] {
        let own = Curriculum.units[unitIdx].skills.map(\.id)
        return uniqueList(count) { i in
            let fromEarlier = !earlierSkills.isEmpty && i >= count - 2
            let sid = fromEarlier ? pick(earlierSkills) : own[i % own.count]
            let lv = fromEarlier ? 2 : (i < 3 ? 2 : Int(ri(2, Double(Curriculum.levels))))
            return makeQuestion(sid, lv, forceInput: i == 0)
        }
    }

    /// Gemischtes Training aus gewichteten Fertigkeiten.
    public static func mixedLesson(_ pool: [PoolItem], _ count: Int = 10, forceInput: Bool = false) -> [Question] {
        guard !pool.isEmpty else { return [] }
        return uniqueList(count) { _ in
            let total = pool.reduce(0.0) { $0 + $1.w }
            var r = rnd() * total
            var p = pool[0]
            for v in pool {
                r -= v.w
                if r <= 0 {
                    p = v
                    break
                }
            }
            return makeQuestion(p.id, max(1, min(Curriculum.levels, p.lv)), forceInput: forceInput)
        }
    }

    /// Fehler-Training: der Reihe nach zu jeder Art (auch mehrfach) eine neue Aufgabe, höchstens `count`, am Ende gemischt.
    public static func mistakeLesson(_ kinds: [MistakeKind], _ count: Int = 10) -> [Question] {
        var list: [Question] = []
        for k in kinds where list.count < count {
            // Gibt eine Art nichts Neues mehr her, fehlt nur diese Aufgabe – mit `uniqueList` fehlte auch der ganze Rest
            if let q = newQuestion(k.skill, k.lv, besides: list) { list.append(q) }
        }
        return shuffle(list)
    }

    /// Einstufungstest bis Einheit target (exklusiv): Fragen aus allen übersprungenen Einheiten.
    public static func jumpLesson(_ fromUnit: Int, _ target: Int, _ count: Int = 12) -> [Question] {
        guard fromUnit < target else { return [] }
        var ids: [String] = []
        for u in fromUnit ..< target { ids += Curriculum.units[u].skills.map(\.id) }
        let order = shuffle(ids)
        return uniqueList(min(count, max(6, ids.count))) { i in makeQuestion(order[i % order.count], 2, forceInput: true) }
    }

    /// Probeprüfung: der Reihe nach aus allen Themen, bunt gemischt und immer mit selbst gerechneter Antwort.
    public static func examLesson(_ pool: [PoolItem], _ count: Int = 20) -> [Question] {
        guard !pool.isEmpty else { return [] }
        let order = shuffle(pool)
        return uniqueList(count) { i in makeQuestion(order[i % order.count].id, order[i % order.count].lv, forceInput: true) }
    }

    /// Eigenes Training: Themen reihum, jedes gleich oft. Gibt eines nichts Neues mehr her, springen die anderen ein.
    public static func customLesson(_ pool: [PoolItem], _ count: Int) -> [Question] {
        var queue = shuffle(pool)
        var list: [Question] = []
        while !queue.isEmpty, list.count < count {
            let p = queue.removeFirst()
            guard let q = newQuestion(p.id, p.lv, besides: list) else { continue }
            list.append(q)
            queue.append(p)
        }
        return list
    }
}
