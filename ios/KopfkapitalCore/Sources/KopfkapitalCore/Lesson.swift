import Foundation

// Ablauf einer Lektion (Port der Lektionslogik aus app.js): Eingabe, Prüfen, Wiederholen falscher Aufgaben,
// Combo, Blitzrunde, Abschluss mit XP, Serie, Tagesziel und Erfolgen.

public enum LessonKind: String, Codable {
    case skill, review, practice, train, blitz, jump, mistakes, exam, custom
}

/// Note nach dem 100-Punkte-Schlüssel der IHK
public struct ExamGrade: Equatable {
    public let n: Int
    public let text: String
    public var passed: Bool { n <= 4 }

    public init(points: Int) {
        n = ([92, 81, 67, 50, 30].firstIndex { points >= $0 } ?? 5) + 1
        text = [tr("sehr gut"), tr("gut"), tr("befriedigend"), tr("ausreichend"), tr("mangelhaft"), tr("ungenügend")][n - 1]
    }
}

public struct LessonSession: Codable {
    public struct Item: Identifiable, Codable {
        public let id = UUID()
        public var q: Question
        public var slot: Int

        private enum CodingKeys: String, CodingKey { case q, slot }
    }

    /// `over`: nur Probeprüfung, alles beantwortet
    public enum Phase: String, Codable { case ask, feedback, over }

    public enum Pick: Equatable, Codable {
        case index(Int)
        case bool(Bool)
    }

    /// Eine beantwortete Aufgabe mit Antwortzeit
    public struct Answer: Equatable, Codable {
        public let skill: String
        public let lv: Int
        public let ok: Bool
        /// Zeit vom Erscheinen der Aufgabe bis zum Prüfen in ms (höchstens `answerCapMs`)
        public let ms: Int
        /// Wiederholung am Ende der Lektion (siehe `isRetry`)
        public let retry: Bool
        /// Mit Tipp gelöst (siehe `hint`)
        public let hint: Bool
    }

    /// Eine falsch gelöste Aufgabe zum Nachlesen am Ende
    public struct Missed: Identifiable, Codable {
        public let id = UUID()
        public let q: Question
        /// Die gegebene Antwort, wie sie auf dem Bildschirm stand
        public let given: String

        private enum CodingKeys: String, CodingKey { case q, given }
    }

    /// Auf Deutsch, so steht das Lob auch in unterbrochenen Lektionen
    static let praise = [de("Richtig!"), de("Stark!"), de("Genau!"), de("Sauber gerechnet!"), de("Perfekt!"), de("Klasse!"), de("Treffer!")]
    public static let blitzSeconds: TimeInterval = 60
    /// Längste gezählte Antwortzeit: Wer zwischendurch die App verlässt, verfälscht die Statistik nicht.
    public static let answerCapMs = 60_000
    /// Längste gezählte Lesezeit auf einer Rückmeldung (Lösungsweg)
    public static let dwellCapMs = 30_000
    /// Ab so vielen Aufgaben gibt es volle XP und den Bonus für fehlerfreie Lektionen (nur das Fehler-Training kann kürzer sein)
    public static let fullLength = 5
    /// Probeprüfung: Aufgaben, und ab so vielen begonnenen Themen gibt es sie
    public static let examLength = 20
    public static let examTopics = 4

    public let kind: LessonKind
    public let skill: String?
    public let lv: Int
    public let unit: Int?
    public let target: Int?
    public let pool: [Engine.PoolItem]?

    public private(set) var items: [Item]
    public let slots: Int
    public private(set) var i = 0
    public private(set) var done = 0
    public private(set) var right = 0
    public private(set) var wrong = 0
    public private(set) var retries = 0
    public private(set) var combo = 0
    public private(set) var best = 0
    public private(set) var log: [Answer] = []
    public private(set) var missed: [Missed] = []
    public private(set) var phase: Phase = .ask
    public var input = ""
    public private(set) var pick: Pick?
    public private(set) var ok: Bool?
    public private(set) var praiseText = ""
    /// So viele Schritte des Lösungswegs sind als Tipp aufgedeckt
    public private(set) var hints = 0
    public let start: Date
    public let maxErr: Int
    public private(set) var failed = false
    public let blitzEnd: Date?
    public private(set) var score = 0
    /// Seit wann die aktuelle Aufgabe zu sehen ist
    public private(set) var askedAt: Date
    /// Zeitpunkt der letzten Antwort (für die Lesezeit auf der Rückmeldung)
    private var answeredAt: Date?
    /// Aktive Lernzeit bisher: Antworten und Rückmeldungen, jeweils gekappt
    public private(set) var activeMs = 0

    public init(kind: LessonKind, questions: [Question], skill: String? = nil, lv: Int = 0, unit: Int? = nil, target: Int? = nil,
                pool: [Engine.PoolItem]? = nil, seconds: TimeInterval = LessonSession.blitzSeconds, now: Date = Date())
    {
        self.kind = kind
        self.skill = skill
        self.lv = lv
        self.unit = unit
        self.target = target
        self.pool = pool
        items = questions.enumerated().map { Item(q: $1, slot: $0) }
        slots = questions.count
        start = now
        askedAt = now
        maxErr = kind == .jump ? 2 : 0
        blitzEnd = kind == .blitz ? now.addingTimeInterval(seconds) : nil
    }

    // MARK: Lektionen bauen

    public static func skillLesson(_ id: String, state: AppState, now: Date = Date()) -> LessonSession {
        let sk = Curriculum.skill(id)
        let lv = min(state.skillLv(id) + 1, Curriculum.levels)
        return LessonSession(kind: .skill, questions: Engine.skillLesson(id, lv, 8), skill: id, lv: lv, unit: sk.unit, now: now)
    }

    public static func review(_ u: Int, now: Date = Date()) -> LessonSession {
        let earlier = Curriculum.units.prefix(u).flatMap { $0.skills.map(\.id) }
        return LessonSession(kind: .review, questions: Engine.reviewLesson(u, 10, Array(earlier)), unit: u, now: now)
    }

    public static func practice(_ id: String, state: AppState, now: Date = Date()) -> LessonSession {
        let lv = max(1, min(state.skillLv(id), Curriculum.levels))
        return LessonSession(kind: .practice, questions: Engine.skillLesson(id, lv, 8), skill: id, unit: Curriculum.skill(id).unit, now: now)
    }

    public static func jump(to target: Int, from: Int, now: Date = Date()) -> LessonSession {
        LessonSession(kind: .jump, questions: Engine.jumpLesson(min(from, target - 1), target, 12), target: target, now: now)
    }

    public static func daily(state: AppState, today: String = Day.str(), now: Date = Date()) -> LessonSession? {
        let pool = trainPool(state, today: today)
        guard !pool.isEmpty else { return nil }
        return LessonSession(kind: .train, questions: Engine.mixedLesson(pool, 10), now: now)
    }

    /// Fehler-Training: je offenem Fehler eine neue Aufgabe derselben Art, höchstens 10, häufige Fehler zuerst
    /// (nil, wenn nichts offen ist)
    public static func mistakes(state: AppState, now: Date = Date()) -> LessonSession? {
        let qs = Engine.mistakeLesson(state.mistakeKinds, 10)
        return qs.isEmpty ? nil : LessonSession(kind: .mistakes, questions: qs, now: now)
    }

    /// Probeprüfung über alle begonnenen Themen auf der Stufe, die geschafft ist (nil: noch zu wenig gelernt)
    public static func exam(state: AppState, now: Date = Date()) -> LessonSession? {
        let ids = state.startedSkills
        guard ids.count >= examTopics else { return nil }
        let pool = ids.map { Engine.PoolItem(id: $0, lv: min(Curriculum.levels, state.skillLv($0)), w: 1) }
        return LessonSession(kind: .exam, questions: Engine.examLesson(pool, examLength), now: now)
    }

    /// Eigenes Training mit der gewählten Mischung (nil: nichts davon ist begonnen)
    public static func custom(_ choice: TrainingChoice, state: AppState, now: Date = Date()) -> LessonSession? {
        guard let c = choice.checked(state) else { return nil }
        return LessonSession(kind: .custom, questions: Engine.customLesson(c.pool(state), c.count), now: now)
    }

    public static func blitz(state: AppState, today: String = Day.str(), seconds: TimeInterval = blitzSeconds, now: Date = Date()) -> LessonSession? {
        let pool = trainPool(state, cap: 2, today: today)
        guard !pool.isEmpty else { return nil }
        return LessonSession(kind: .blitz, questions: Engine.mixedLesson(pool, 30, forceInput: true), pool: pool, seconds: seconds, now: now)
    }

    /// Gewichteter Pool fürs Training: Schwächen und lange nicht Geübtes kommen öfter dran.
    /// Was als Schwäche zählt, entscheiden die letzten Antworten – wer sich verbessert, übt bald anderes.
    public static func trainPool(_ s: AppState, cap: Int = Curriculum.levels, today: String = Day.str()) -> [Engine.PoolItem] {
        let t = Day.parse(today)
        return s.startedSkills.map { id in
            let k = s.skills[id] ?? SkillProgress()
            let acc = k.currentAcc ?? 0.6
            let days = k.last.isEmpty ? 7 : min(14, max(0, jsRound(t.timeIntervalSince(Day.parse(k.last)) / 86400)))
            return Engine.PoolItem(id: id, lv: max(1, min(cap, k.lv)), w: 1 + 3 * (1 - acc) + days / 7)
        }
    }

    // MARK: Zustand

    public var current: Item { items[min(i, items.count - 1)] }
    public var question: Question { current.q }
    /// Wiederholung einer vorher falsch beantworteten Aufgabe?
    public var isRetry: Bool { kind != .blitz && i >= slots }
    public var progress: Double { slots > 0 ? Double(done) / Double(slots) : 0 }
    public var canSubmit: Bool {
        guard phase == .ask else { return false }
        return question.type == .input ? !input.isEmpty : pick != nil
    }

    public func timeLeft(_ now: Date = Date()) -> TimeInterval { max(0, (blitzEnd ?? now).timeIntervalSince(now)) }

    // MARK: Eingabe

    /// Ziffernblock: "0"…"9", "," oder "del".
    public mutating func key(_ k: String) {
        guard phase == .ask, question.type == .input else { return }
        var s = input
        if k == "del" { if !s.isEmpty { s.removeLast() } }
        else if k == "," {
            if !s.contains(",") { s = (s.isEmpty ? "0" : s) + "," }
        } else {
            if s.replacingOccurrences(of: ",", with: "").count >= 10 { return }
            if let comma = s.firstIndex(of: ","), s[s.index(after: comma)...].count >= 4 { return }
            s = s == "0" ? k : s + k
        }
        input = s
    }

    public mutating func choose(_ p: Pick) {
        guard phase == .ask else { return }
        pick = p
    }

    /// Gibt es in dieser Lektion Tipps? In Blitzrunde, Probeprüfung und Einstufungstest zählt, was man allein kann.
    public var hasHints: Bool { kind != .blitz && kind != .exam && kind != .jump }
    /// Schritte, die es zu dieser Aufgabe als Tipp gibt
    private var hintSteps: [String] { hasHints ? question.hints : [] }
    public var shownHints: [String] { hints > 0 ? Array(hintSteps.prefix(hints)) : [] }
    public var canHint: Bool { phase == .ask && hintSteps.count > hints }

    /// Nächsten Schritt als Tipp zeigen (nil: kein weiterer). Mit Tipp gibt es keinen Bonus für Fehlerfreiheit, die Aufgabe
    /// zählt nicht für „richtig in Folge“, erledigt keinen offenen Fehler und geht nicht in Tempo und Verlauf ein.
    public mutating func hint() -> String? {
        guard canHint else { return nil }
        hints += 1
        return shownHints.last
    }

    public enum SubmitOutcome: Equatable {
        /// Normale Lektion: Rückmeldung anzeigen
        case feedback(ok: Bool)
        /// Blitzrunde: sofort nächste Aufgabe, kurzer Hinweis
        case blitz(ok: Bool, flash: String)
        /// Probeprüfung: sofort nächste Aufgabe, ohne zu verraten, ob es richtig war (`end`: es war die letzte)
        case exam(ok: Bool, end: Bool)
    }

    /// Millisekunden zwischen zwei Zeitpunkten, begrenzt auf 0…cap
    static func span(_ from: Date, _ to: Date, cap: Int) -> Int {
        let v = to.timeIntervalSince(from) * 1000
        guard v.isFinite else { return 0 }
        return Int(min(Double(cap), max(0, v)).rounded())
    }

    public mutating func submit(now: Date = Date()) -> SubmitOutcome? {
        guard phase == .ask else { return nil }
        let q = question
        let resp: Engine.Response
        switch (q.type, pick) {
        case (.input, _):
            guard !input.isEmpty else { return nil }
            resp = .text(input)
        case let (_, .index(v)?): resp = .index(v)
        case let (_, .bool(v)?): resp = .bool(v)
        default: return nil
        }
        let good = Engine.check(q, resp)
        let ms = Self.span(askedAt, now, cap: Self.answerCapMs)
        activeMs += ms
        log.append(Answer(skill: q.skill, lv: q.level, ok: good, ms: ms, retry: isRetry, hint: hints > 0))
        answeredAt = now
        if !good { missed.append(Missed(q: q, given: givenText)) }
        if kind == .exam { return examAnswer(good, now) }
        if kind == .blitz {
            // Blitzrunde: Die nächste Aufgabe erscheint sofort
            askedAt = now
            return blitzAnswer(q, good)
        }
        ok = good
        phase = .feedback
        if good {
            right += 1
            done += 1
            if hints == 0 { combo += 1 }
            best = max(best, combo)
            praiseText = KopfkapitalCore.pick(Self.praise)
        } else {
            wrong += 1
            combo = 0
            if kind == .jump {
                done += 1
                if wrong > maxErr { failed = true }
            } else if retries < slots {
                retries += 1
                // Wirklich eine neue Aufgabe: Manche Themen haben auf Stufe 1 nur etwa zehn verschiedene
                let again = Engine.newQuestion(q.skill, q.level, besides: items.map(\.q)) ?? Engine.makeQuestion(q.skill, q.level)
                items.append(Item(q: again, slot: current.slot))
            } else {
                done += 1
            }
        }
        return .feedback(ok: good)
    }

    private var givenText: String {
        let q = question
        switch (q.type, pick) {
        case let (.tf, .bool(v)?): return v ? "Stimmt" : "Stimmt nicht"
        case let (_, .index(v)?): return q.options.flatMap { $0.indices.contains(v) ? $0[v] : nil } ?? ""
        default: return fmtTyping(input) + (q.unit.isEmpty ? "" : "\u{00A0}\(q.unit)")
        }
    }

    /// Wie in der echten Prüfung: weiter ohne Rückmeldung
    private mutating func examAnswer(_ good: Bool, _ now: Date) -> SubmitOutcome {
        if good { right += 1 } else { wrong += 1 }
        done += 1
        let end = i + 1 >= items.count
        if end {
            phase = .over
        } else {
            i += 1
            input = ""
            pick = nil
            askedAt = now
        }
        return .exam(ok: good, end: end)
    }

    private mutating func blitzAnswer(_ q: Question, _ good: Bool) -> SubmitOutcome {
        if good {
            score += 1
            right += 1
        } else {
            wrong += 1
        }
        i += 1
        input = ""
        pick = nil
        if i >= items.count - 2, let pool {
            items += Engine.mixedLesson(pool, 20, forceInput: true).map { Item(q: $0, slot: 0) }
        }
        return .blitz(ok: good, flash: good ? "+1" : q.type == .tf ? q.answerText : "= \(q.answerText)")
    }

    /// Weiter nach der Rückmeldung. true = Lektion ist zu Ende.
    /// Am Ende bleibt die Rückmeldung stehen (auch bei einem zweiten Tipp): Die Ansicht soll beim Ausblenden
    /// nicht noch einmal die letzte Aufgabe mit Ziffernblock zeigen, und Eingaben zählen nicht mehr.
    public mutating func next(now: Date = Date()) -> Bool {
        guard phase == .feedback else { return false }
        if failed || i + 1 >= items.count { return true }
        if let a = answeredAt { activeMs += Self.span(a, now, cap: Self.dwellCapMs) }
        answeredAt = nil
        i += 1
        phase = .ask
        input = ""
        pick = nil
        ok = nil
        hints = 0
        askedAt = now
        return false
    }

    /// Eine Pause herausrechnen (App im Hintergrund, Lektion später fortgesetzt). Die Blitzrunde läuft weiter.
    public mutating func skip(_ pause: TimeInterval) {
        guard kind != .blitz else { return }
        askedAt += pause
        answeredAt = answeredAt.map { $0 + pause }
    }

    /// Aktive Lernzeit der Lektion bis `now`. Blitzrunde: die gespielte Zeit (höchstens 60 s).
    public func activeTime(_ now: Date = Date()) -> Int {
        if let end = blitzEnd { return Self.span(start, now, cap: Int(end.timeIntervalSince(start) * 1000)) }
        let reading = phase == .feedback ? answeredAt.map { Self.span($0, now, cap: Self.dwellCapMs) } ?? 0 : 0
        return activeMs + reading
    }

    /// Lernpfad-Lektion (zählt für die Prognose „Wann bin ich durch?“)
    public var isPathLesson: Bool { kind == .skill || kind == .review }

    /// Text unter „Nicht ganz“ bzw. bei einer Combo (in der gewählten Sprache)
    public var feedbackSub: String {
        let q = question
        var sub = ""
        if q.type == .tf { sub = (ok == true && q.correctBool == true) ? "" : tr(q.answerText) }
        else if ok != true { sub = tr("Richtig ist: %a", tr(q.answerText)) }
        if ok == true && hints == 0 && combo >= 3 { sub = tr("\(combo) richtig in Folge!") + (sub.isEmpty ? "" : " " + sub) }
        return sub
    }

    // MARK: Abschluss

    public struct Result {
        public let kind: LessonKind
        public let xp: Int
        public let perfect: Bool
        public let right: Int
        public let answered: Int
        public let ms: Int
        public let lv: Int
        public let skill: String?
        public let unit: Int?
        public let target: Int?
        public let failed: Bool
        public let score: Int
        public let record: Bool
        public let blitzBest: Int
        /// Bestes Ergebnis der Probeprüfung in Punkten
        public let examBest: Int
        /// Aufgaben ohne Wiederholungen
        public let slots: Int
        /// Verschiedene Themen
        public let topics: Int
        /// Erste Lektion des Tages → Serien-Bildschirm
        public let streakStarted: Bool
        /// Tagesziel gerade erreicht
        public let goalReached: Bool
        /// So viele offene Fehler sind mit dieser Lektion erledigt (Fehler-Training, Tagestraining, Tresor)
        public let fixed: Int
        public let achievements: [Achievement]
        public let missed: [Missed]
        /// Alles richtig, aber so viele Aufgaben mit Tipp: Das hat den Bonus gekostet
        public let tips: Int
        /// Tagesaufgaben, die in dieser Lektion geschafft wurden, und ob damit alle drei fertig sind
        public let quests: [Quest]
        public let questsDone: Bool

        public var accuracy: Int { answered > 0 ? Int(jsRound(100 * Double(right) / Double(answered))) : 0 }
    }

    /// Offene Fehler nachführen; liefert, wie viele erledigt sind. Es zählt immer nur der erste Versuch einer Aufgabe.
    private func updateMistakes(_ S: inout AppState) -> Int {
        // Unter Zeitdruck und im Einstufungstest sind Fehler normal
        guard kind != .blitz, kind != .jump else { return 0 }
        let first = log.filter { !$0.retry }
        var fixed = 0
        // Erst erledigen, dann neue zählen: Was in dieser Lektion falsch war, bleibt offen. In Lektionen zu einem einzigen
        // Thema wird nichts erledigt – dort sind alle Aufgaben von derselben Art, der Fehler wäre gleich wieder vergessen.
        let mixed = kind == .custom && first.contains { $0.skill != first[0].skill }
        if mixed || kind == .mistakes || kind == .train || kind == .review || kind == .exam {
            for a in first where a.ok && !a.hint && S.fixMistake(MistakeKind(skill: a.skill, lv: a.lv)) { fixed += 1 }
        }
        // Im Fehler-Training ist ein falsch gelöster Fehler schon gezählt
        if kind != .mistakes {
            for a in first where !a.ok { S.addMistake(MistakeKind(skill: a.skill, lv: a.lv)) }
        }
        return fixed
    }

    /// Ergebnis in den Fortschritt übernehmen.
    public func finish(into S: inout AppState, now: Date = Date(), today: String = Day.str()) -> Result {
        let ms = activeTime(now)
        let answered = log.count
        let rightN = log.filter(\.ok).count
        let timed = log.filter { !$0.hint }
        let clean = wrong == 0 && slots >= Self.fullLength && kind != .blitz && kind != .jump
        let perfect = clean && timed.count == answered
        for e in log { S.recordAnswer(e.skill, e.ok, ms: e.hint ? nil : e.ms, today: today) }
        let fixed = updateMistakes(&S)
        let before = S.todayXP(today)
        let goal = S.settings.goal
        let questsBefore = S.quests(today)
        var xp = 0
        var record = false
        switch kind {
        case .skill:
            if let skill {
                S.setSkillLevel(skill, lv)
                S.skills[skill]?.seen = true
            }
            xp = 10
        case .review:
            if let unit { S.reviews[Curriculum.units[unit].id] = today }
            xp = 15
        case .train, .practice:
            xp = 10
        case .mistakes:
            xp = slots < Self.fullLength ? 2 * slots : 10
        case .custom:
            xp = TrainingChoice.xp(S, items.map { MistakeKind(skill: $0.q.skill, lv: $0.q.level) }, slots)
        case .blitz:
            xp = min(20, score)
            record = score > S.blitzBest
            S.blitzBest = max(S.blitzBest, score)
        case .exam:
            let points = answered > 0 ? Int(jsRound(100 * Double(rightN) / Double(answered))) : 0
            xp = ExamGrade(points: points).passed ? 20 : 10
            record = points > S.examBest
            S.examBest = max(S.examBest, points)
        case .jump:
            if !failed, let target {
                S.completeUnitsBefore(target, today: today)
                xp = 20
            } else {
                xp = 5
            }
        }
        if perfect {
            xp += 5
            S.perfect += 1
        }
        S.addDay(xp: xp, n: 1, c: rightN, t: answered, ms: ms, rt: timed.reduce(0) { $0 + $1.ms }, rn: timed.count,
                 p: isPathLesson ? 1 : 0, today: today)
        S.comboBest = max(S.comboBest, best)
        S.countHour(of: now)
        let after = S.todayXP(today)
        let questsNow = S.quests(today)
        let questsNew = zip(questsNow, questsBefore).filter { $0.done && !$1.done }.map(\.0)
        let ach = S.newAchievements(today: today)
        S.updatedAt = Int(now.timeIntervalSince1970 * 1000)
        return Result(kind: kind, xp: xp, perfect: perfect, right: rightN, answered: answered, ms: ms, lv: lv, skill: skill, unit: unit,
                      target: target, failed: failed, score: score, record: record, blitzBest: S.blitzBest, examBest: S.examBest,
                      slots: slots, topics: Set(log.map(\.skill)).count,
                      streakStarted: before == 0 && after > 0, goalReached: before < goal && after >= goal, fixed: fixed, achievements: ach,
                      missed: missed, tips: clean ? answered - timed.count : 0, quests: questsNew,
                      questsDone: !questsNew.isEmpty && questsNow.allSatisfy(\.done))
    }
}
