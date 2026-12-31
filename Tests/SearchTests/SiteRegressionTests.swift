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

    func testEncodedKey() throws {
        let site = SearchSite(name: "Shop", host: "shop.example", template: "https://shop.example/find?a%5Bq%5D=%s")

        let url = try XCTUnwrap(URL(string: "https://shop.example/find?a%5Bq%5D=C%2B%2B+course"))
        XCTAssertEqual(SiteSearch.words(in: url, searchedOn: site), "C++ course")
    }

    func testLiteralSlot() throws {
        let site = SearchSite(name: "Shop", host: "shop.example", template: "https://shop.example/find?ref=SEARCHWORDS&q=%s")

        let url = try XCTUnwrap(URL(string: "https://shop.example/find?ref=SEARCHWORDS&q=cat"))
        XCTAssertEqual(SiteSearch.words(in: url, searchedOn: site), "cat")
    }

    func testZeroLimit() throws {
        let site = SearchSite(name: "Shop", host: "shop.example", template: "https://shop.example/find?q=%s")

        let url = try XCTUnwrap(URL(string: "https://shop.example/find?q=test"))
        let row = History.Trace(key: "k", address: "", title: "", url: url, last: Date(), count: 1)
        XCTAssertEqual(SiteSearch.pastSearches(on: site, in: [row], most: 0), [])
    }

    func testFirstTemplate() throws {
        let data = Data(#"<OpenSearchDescription><Url type="text/html" template="https://shop.example/home"/><Url type="text/html" template="https://shop.example/?q={searchTerms}"/></OpenSearchDescription>"#.utf8)
        XCTAssertEqual(OpenSearch.parse(data)?.template, "https://shop.example/?q=%s")
    }

    func testOptionalTerms() throws {
        let data = Data(#"<OpenSearchDescription><Url type="text/html" template="https://shop.example/?q={searchTerms?}"/></OpenSearchDescription>"#.utf8)
        XCTAssertEqual(OpenSearch.parse(data)?.template, "https://shop.example/?q=%s")
    }

    func testHTMLType() throws {
        let data = Data(#"<OpenSearchDescription><Url type="Text/HTML; charset=UTF-8" template="https://shop.example/?q={searchTerms}"/></OpenSearchDescription>"#.utf8)
        XCTAssertEqual(OpenSearch.parse(data)?.template, "https://shop.example/?q=%s")
    }

    func testDowngrade() throws {
        defer { SiteSearch.forget() }
        SiteSearch.adopt(host: "unsafe.example", template: "http://unsafe.example/?q=%s")
        XCTAssertFalse(SiteSearch.learned.contains { $0.host == "unsafe.example" })
    }

    func testClearWhileSaving() throws {
        let gate = DispatchSemaphore(value: 0)
        Disk.write(Store.file("test-save-delay")) { _ = gate.wait(timeout: .now() + 3); return nil }
        SiteSearch.adopt(host: "forget.example", template: "https://forget.example/?q=%s")
        SiteSearch.forget()
        gate.signal()
        Disk.drain()
        XCTAssertFalse(FileManager.default.fileExists(atPath: Store.file("search-sites.json").path))
    }

    func testClearDuringDiscovery() {
        let generation = SiteSearch.discoveryGeneration
        SiteSearch.forget()
        SiteSearch.finishDiscovery(host: "late.example", template: "https://late.example/?q=%s", generation: generation)
        XCTAssertTrue(SiteSearch.learned.isEmpty)
    }

    func testOversizeDescription() throws {
        let padding = String(repeating: " ", count: 65536)
        let xml = #"<OpenSearchDescription><Url type="text/html" template="https://shop.example/?q={searchTerms}"/>"# + padding + "</OpenSearchDescription>"
        XCTAssertNil(OpenSearch.parse(Data(xml.utf8)))
    }
}
