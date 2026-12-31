import AppKit
import XCTest
@testable import Search

@MainActor
final class SearchRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testTemplateWhitespace() throws {
        let template = "  https://search.example/?q=%s  "
        XCTAssertTrue(Keyword.accepts(template))
        XCTAssertEqual(Engine.url(for: "apple", template: template)?.absoluteString, "https://search.example/?q=apple")
    }

    func testLiteralTemplateToken() throws {
        let template = "https://example.org/SEARCHWORDSGOHERE?q=%s"
        XCTAssertEqual(Engine.url(for: "a&b", template: template)?.absoluteString,
                       "https://example.org/SEARCHWORDSGOHERE?q=a%26b")
    }
}
