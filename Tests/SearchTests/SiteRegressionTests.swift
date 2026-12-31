import AppKit
import XCTest
@testable import Search

@MainActor
final class SiteRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testWebOnly() throws {
        let site = SearchSite(name: "Shop", host: "shop.example", template: "https://shop.example/find?q=%s")

        XCTAssertNil(SiteSearch.words(in: try XCTUnwrap(URL(string: "ftp://shop.example/find?q=private")), searchedOn: site))
    }
}
