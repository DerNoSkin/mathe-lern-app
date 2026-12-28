import Foundation
import XCTest
@testable import KopfkapitalCore

// Suche und Formelsammlung im Tab „Wissen“. Die Treffer müssen denen der Web-App gleichen
// (Vergleichsdaten: `node tools/ios-fixtures.mjs`).

final class SearchTests: XCTestCase {
    private struct Same: Decodable {
        struct Search: Decodable { let q: String; let hits: [String] }
        let words: [String: [String]]?
        let search: [Search]?
        let formulas: [[String]]?
    }

    private func ids(_ q: String) -> [String] { CardSearch.find(q).map(\.id) }

    private func show(_ p: [SearchHit.Piece]) -> String { p.map { $0.hit ? "⟦\($0.text)⟧" : $0.text }.joined() }

    func testSameSearch() throws {
        let url = Bundle.module.url(forResource: "parity", withExtension: "json", subdirectory: "Fixtures")!
        let fx = try JSONDecoder().decode(Same.self, from: Data(contentsOf: url))
        guard let search = fx.search else { throw XCTSkip("Vergleichsdaten ohne Suche: node tools/ios-fixtures.mjs") }
        XCTAssertEqual(CardSearch.words, fx.words)
        XCTAssertEqual(FormulaGroup.all.flatMap { g in g.topics.map { [String(g.unit), $0.id] + $0.formulas } }, fx.formulas)
        for s in search {
            XCTAssertEqual(CardSearch.find(s.q).map { "\($0.id) \($0.kind.rawValue) \(show($0.title)) | \(show($0.text))" }, s.hits, "Suche „\(s.q)“")
        }
    }

    func testEveryTopicIsFoundByItsTitle() {
        for s in Curriculum.allSkills {
            for q in [s.title, s.title.lowercased(), s.title.uppercased(), String(s.title.dropLast(2))] { XCTAssertEqual(ids(q).first, s.id, q) }
        }
    }

    func testWordsThatAreNotOnTheCard() {
        for (id, words) in CardSearch.words {
            XCTAssertNotNil(Curriculum.skills[id], id)
            for w in words { XCTAssert(ids(w).contains(id), "\(w) → \(id)") }
        }
        for (q, id) in ["MwSt": "bn", "umsatzsteuer": "bn", "Rabatt": "bn", "Dispo": "ztz", "Effektivzins": "zp", "36000": "ztz"] {
            XCTAssert(ids(q).prefix(3).contains(id), q)
        }
    }

    func testUmlautsSpacesAndNumbers() {
        for q in ["Währung", "waehrung", "WÄHRUNG", "Wa\u{0308}hrung"] { XCTAssertEqual(ids(q), ids("Währung"), q) }
        XCTAssert(Set(ids("Währung")).isSuperset(of: ["fx1", "fx2", "fx3"]))
        for q in ["19 %", "19%", "19\u{00A0}%", " 19  % "] {
            XCTAssertEqual(CardSearch.find(q).first { $0.id == "bn" }?.text.filter(\.hit).map(\.text), ["19\u{00A0}%"], q)
        }
        for q in ["5", "72", "1.200"] {
            for h in CardSearch.find(q) { for p in h.title + h.text where p.hit { XCTAssertEqual(p.text, q) } }
        }
    }

    func testEmptyAndNonsense() {
        for q in ["", "   ", "\u{00A0}", "Quantenphysik", "asdf", "😀", "**", "[", "\\", "<b>"] { XCTAssertEqual(CardSearch.find(q), [], q) }
        for q in ["%", "·", "*", "-", "?", ".", "ⁿ", "(", String(repeating: "a", count: 5000)] { _ = CardSearch.find(q) }
        XCTAssertEqual(ids("*"), ids("·"))
        XCTAssert(ids("%").contains("p10"))
    }

    /// Beim Tippen wird nach jedem Buchstaben gesucht: in jeder Sprache ein Ergebnis, und keines lässt auf sich warten
    func testLetterByLetter() {
        defer { I18n.use(.de) }
        for l in Lang.allCases {
            I18n.use(l)
            for word in ["odsetki", "w skali roku", "interest rate", "Zinsen 5 %", "1 250,50 €"] + Curriculum.units.map({ tr($0.title) }) {
                for n in 1 ... word.count {
                    let start = Date()
                    _ = CardSearch.find(String(word.prefix(n)))
                    XCTAssertLessThan(Date().timeIntervalSince(start), 2, "\(l): „\(word.prefix(n))“")
                }
            }
        }
    }

    func testPassagesStayShort() {
        for q in ["Zins", "Kapital", "Bank", "Prozent", "%", "e", "Notar"] {
            for h in CardSearch.find(q) {
                XCTAssertEqual(h.title.map(\.text).joined(), Curriculum.skill(h.id).title)
                XCTAssertLessThanOrEqual(h.text.map(\.text).joined().count, 94 + Curriculum.skill(h.id).desc.count)
                XCTAssert((h.title + h.text).contains(where: \.hit), "\(q): \(h.id) ohne Fundstelle")
            }
        }
    }

    func testSpokenFormulas() {
        XCTAssertEqual(spoken("Prozentwert = Grundwert · Prozentsatz : 100"), "Prozentwert = Grundwert mal Prozentsatz geteilt durch 100")
        XCTAssertEqual(spoken("· 5 = · 10 : 2"), "mal 5 = mal 10 geteilt durch 2")
    }
}
