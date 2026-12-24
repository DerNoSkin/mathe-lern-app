@testable import KopfkapitalCore
import XCTest

final class NewsTests: XCTestCase {
    func testShowsWhatIsNewSinceLastSeenVersion() {
        XCTAssertEqual(News.since(News.version), [])
        XCTAssertEqual(News.since(nil), [News.releases[0]])
        XCTAssertEqual(News.since("0.1"), [News.releases[0]])
        for (k, r) in News.releases.enumerated() { XCTAssertEqual(News.since(r.version), Array(News.releases.prefix(k))) }
    }
}
