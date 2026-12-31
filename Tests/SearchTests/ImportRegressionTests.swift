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
}
