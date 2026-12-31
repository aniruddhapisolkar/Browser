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
}
