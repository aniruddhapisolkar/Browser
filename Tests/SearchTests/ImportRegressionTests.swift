import AppKit
import XCTest
@testable import Search

@MainActor
final class ImportRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testHostlessBookmark() throws {
        let input = #"<DL><DT><A href="https:/missing">Broken</A></DL>"#
        XCTAssertTrue(BookmarksFile.parse(input).isEmpty)
    }

    func testAttributeName() throws {
        let input = #"<DL><DT><A data-href="https://wrong.example/" title=" href=elsewhere " HREF="https://ok.example/">Test</A></DL>"#
        XCTAssertEqual(BookmarksFile.parse(input).first?.url, "https://ok.example/")
    }

    func testQuotedDelimiter() throws {
        let input = #"<DL><DT><A title="A > B" href="https://ok.example/">Title</A></DL>"#
        XCTAssertEqual(BookmarksFile.parse(input).first?.title, "Title")
    }
}
