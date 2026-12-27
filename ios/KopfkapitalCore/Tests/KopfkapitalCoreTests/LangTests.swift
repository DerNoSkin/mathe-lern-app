import Foundation
import XCTest
@testable import KopfkapitalCore

// Sprachen: dieselben Texte wie in der Web-App, gleich übersetzt. Vergleichsdaten: `node tools/ios-fixtures.mjs`.

private struct Fixture: Decodable {
    struct Search: Decodable { let q: String; let hits: [String] }
    struct Card: Decodable {
        let missing: [String]
        let dates: [[String]]
        let numbers: [String]
        let counts: [String]
        let times: [String]
        let typing: [String]
        let spoken: [String]
        let search: [Search]
        let formulas: [[String]]
    }
    /// Deutsch, Englisch, Polnisch
    let samples: [[String]]
    let days: [String]
    let cards: [String: Card]
}

final class LangTests: XCTestCase {
    private static let fx: Fixture = {
        let url = Bundle.module.url(forResource: "lang", withExtension: "json", subdirectory: "Fixtures")!
        // swiftlint:disable:next force_try
        return try! JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }()

    override func tearDown() { I18n.use(.de) }

    func testSameTranslations() {
        for (k, l) in [Lang.en, .pl].enumerated() {
            I18n.use(l)
            XCTAssertEqual(I18n.lang, l)
            for s in Self.fx.samples { XCTAssertEqual(tr(s[0]), s[k + 1], "\(l): \(s[0])") }
            XCTAssertEqual(I18n.missing, Set(Self.fx.cards[l.rawValue]!.missing))
        }
        I18n.use(.de)
        for s in Self.fx.samples { XCTAssertEqual(tr(s[0]), s[0]) }
    }

    func testSameDatesNumbersAndTimes() {
        for l in Lang.allCases {
            I18n.use(l)
            let c = Self.fx.cards[l.rawValue]!
            XCTAssertEqual(Self.fx.days.map { [Day.short($0), Day.shortYear($0), Day.long($0), Day.month($0), Day.name($0), Day.initials($0),
                                               Day.monthName(Int($0.dropFirst(5).prefix(2))!)] }, c.dates)
            XCTAssertEqual([0, 5, 1234, 1_234_567, 0.5, 1234.25].map { num($0) }, c.numbers)
            XCTAssertEqual([0, 1, 2, 5, 12, 22, 1000].map { counted($0, "Aufgabe", "Aufgaben") }, c.counts)
            XCTAssertEqual([0, 45000, 60000, 3_600_000, 3_900_000, 7_500_000].map { duration($0) } + [0, 6400, 12345].map { seconds($0) }, c.times)
            XCTAssertEqual(["", "0,", "1250", "1250,5", "1234567,891"].map { typing($0) }, c.typing)
            XCTAssertEqual(["**Zinsen** · 100 : 12", "K × p ÷ 100", "a − b ≈ c → d", "qⁿ", "K₁ · K₂"].map { spoken($0) }, c.spoken)
        }
    }

    func testSameSearchAndFormulas() {
        func show(_ p: [SearchHit.Piece]) -> String { p.map { $0.hit ? "⟦\($0.text)⟧" : $0.text }.joined() }
        for l in Lang.allCases {
            I18n.use(l)
            let c = Self.fx.cards[l.rawValue]!
            for s in c.search {
                XCTAssertEqual(CardSearch.find(s.q).map { "\($0.id) \($0.kind.rawValue) \(show($0.title)) | \(show($0.text))" }, s.hits, "\(l): „\(s.q)“")
            }
            XCTAssertEqual(FormulaGroup.all.flatMap { g in g.topics.map { [String(g.unit), $0.id] + $0.formulas } }, c.formulas)
        }
    }

    /// Kein Text der App ohne Übersetzung: Jede Aufgabe, jede Karte und jeder Tipp ist in beiden Sprachen da.
    func testEverythingIsTranslated() {
        for l in [Lang.en, .pl] {
            I18n.use(l)
            for u in Curriculum.units {
                _ = [u.title, u.desc].map { tr($0) }
                for s in u.skills {
                    _ = [s.title, s.desc].map { tr($0) }
                    for b in s.card {
                        switch b {
                        case let .p(t), let .f(t), let .tip(t): _ = tr(t)
                        case let .ex(q, steps): _ = ([q] + steps).map { tr($0) }
                        case let .table(rows): _ = rows.joined().map { tr($0) }
                        }
                    }
                    for lv in 1 ... 3 {
                        for seed in 0 ..< 60 {
                            Rand.setSeed(seed * 31 + lv)
                            let q = Engine.makeQuestion(s.id, lv)
                            _ = ([q.story, q.prompt, q.label, q.claim ?? "", q.unit, q.answerText] + (q.options ?? []) + q.steps + q.hints).map { tr($0) }
                        }
                    }
                }
            }
            Rand.setSeed(nil)
            for a in Achievement.all { _ = a.title + a.desc }
            for r in News.releases { for n in r.items { _ = n.title + n.text } }
            for p in SyncProblem.allCases { _ = p.text }
            for a in QuickAction.allCases { _ = a.title + a.unavailable }
            for t in ReminderPlan.titles + ReminderPlan.texts { _ = tr(t) }
            XCTAssertEqual(I18n.missing.sorted(), [], "\(l)")
        }
    }

    /// Mitteilungen und Installationshinweis in allen Lebenslagen: übersetzt, ohne Reste und ohne „Uhr“
    func testRemindersAndInstallation() {
        let now = Day.calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 15))!
        for l in [Lang.en, .pl] {
            I18n.use(l)
            var said: [String] = [Day.clock(7, 5)]
            for streak in [0, 1, 2, 5, 22] {
                for xp in [0, 5, 40] {
                    var s = AppState(today: "2026-11-01")
                    s.settings.reminder = true
                    for back in stride(from: streak, to: 0, by: -1) { s.addDay(xp: 20, n: 2, today: Day.add("2026-12-27", -back)) }
                    if xp > 0 { s.addDay(xp: xp, n: 1, today: "2026-12-27") }
                    for days in 0 ..< 8 {
                        let end = now.addingTimeInterval(Double(days) * 86400 + 3600)
                        said += ReminderPlan.entries(s, now: now, expires: end).flatMap { [$0.title, $0.body] }
                        if let i = InstallationTerm.info(expires: end, now: now) { said += [i.title, i.until] }
                    }
                }
            }
            said += [InstallationTerm.info(expires: now.addingTimeInterval(-60), now: now)?.title ?? "–"]
            XCTAssertGreaterThan(Set(said).count, 20)
            XCTAssertEqual(I18n.missing.sorted(), [], "\(l)")
            XCTAssertEqual(said.filter { $0.contains("Uhr") || $0.contains("%a") || $0.contains("{") }, [])
        }
    }

    func testWordsAreFilledInOnce() {
        XCTAssertEqual(tr("Heute: %a", "12 % %b"), "Heute: 12 % %b")
        XCTAssertEqual(tr("%a von %b", "3", "%a"), "3 von %a")
        XCTAssertEqual(tr("100 % sicher %", "x"), "100 % sicher %")
    }

    func testStartLanguage() {
        func start(_ shown: String?, _ spoken: [String], known: Bool = false, kept: Lang? = nil) -> String {
            let s = Lang.start(shown: shown, spoken: spoken, known: known, kept: kept)
            return s.lang.rawValue + (s.fix ? "!" : "")
        }
        // Neu auf dem iPhone: die Sprache des iPhones, sonst Englisch
        XCTAssertEqual(start("de", ["de-DE"]), "de")
        XCTAssertEqual(start("pl", ["pl-PL", "de-DE"]), "pl")
        XCTAssertEqual(start("en", ["en-GB"]), "en")
        XCTAssertEqual(start("de", ["fr-FR"]), "en!")
        XCTAssertEqual(start("en", ["fr-FR"]), "en")
        // Wer hier schon lernt, behält seine Sprache (Stand vor 2.3: Deutsch; neu aufgespielt: die aus dem Schlüsselbund)
        XCTAssertEqual(start("en", ["en-US"], kept: .de), "de!")
        XCTAssertEqual(start("de", ["de-AT"], kept: .de), "de")
        XCTAssertEqual(start("de", ["de-DE"], kept: .pl), "pl!")
        XCTAssertEqual(start("en", ["fr-FR"], kept: .en), "en")
        // Schon festgelegt: Es gilt, was iOS zeigt (auch nach einer Änderung in den Einstellungen)
        XCTAssertEqual(start("pl", ["fr-FR"], known: true, kept: .de), "pl")
        XCTAssertEqual(start(nil, [], known: true), "de")
    }

    func testGermanStaysWithoutDictionary() {
        I18n.set(.en, I18n.Dictionary())
        XCTAssertEqual(tr("Weiterlernen"), "Weiterlernen")
        XCTAssertEqual(tr("1.250,50 €"), "€1,250.50")
        XCTAssertEqual(I18n.missing, ["Weiterlernen"])
    }
}
