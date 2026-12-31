import AppKit
import XCTest
@testable import Search

@MainActor
final class NavigationRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testMultilineSearch() throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }

        let text = "https://example.org/orders\nhttps://example.org/private"
        XCTAssertNil(browser.destination(for: text))
        XCTAssertNil(browser.dropped(text))
        XCTAssertEqual(browser.dropped("two\nlines"), browser.searchURL(for: "two lines"))
    }

    func testFileTextDrop() throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }

        XCTAssertNil(browser.dropped("file:///tmp/test.html"))
        XCTAssertNil(browser.dropped("FILE:///tmp/a%20b"))
    }

    func testPathTextDrop() throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }

        XCTAssertNil(browser.dropped("/Users/demo/private notes.pdf"))
        XCTAssertNil(browser.dropped("~/Documents/notes.txt"))
        XCTAssertEqual(browser.dropped("a / b"), browser.searchURL(for: "a / b"))
    }

    func testActiveDocumentDrop() throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }

        for raw in ["data:text/html,hello", "blob:https://example.org/abc"] {
            XCTAssertFalse(Browser.opens(try XCTUnwrap(URL(string: raw))))
        }
        XCTAssertNil(browser.dropped("data:text/html,hello"))
    }

    func testOtherApplication() throws {
        for text in ["ssh://host/path\nsecond", "vnc://box/a\tb"] {
            XCTAssertNil(Address.otherApp(from: text) { _ in XCTFail("Invalid link"); return nil })
        }
    }

    func testEmptyAuthority() throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }

        for text in ["https:///private", "http://?q=private", "https://"] {
            XCTAssertNil(Address.url(from: text))
            XCTAssertNil(browser.destination(for: text))
        }
        XCTAssertNotNil(Address.url(from: "file:///tmp/file"))
    }

    func testPortRange() throws {
        for text in ["https://example.org:70000/", "example.org:65536", "[::1]:65536/"] {
            XCTAssertNil(Address.url(from: text))
        }
        XCTAssertNotNil(Address.url(from: "example.org:65535"))
        XCTAssertFalse(Engine.accepts("https://example.org:70000/?q=%s"))
    }

    func testBodyOnGET() throws {
        var request = URLRequest(url: try XCTUnwrap(URL(string: "https://youtube.com/path")))
        request.httpMethod = "GET"
        request.httpBody = Data("value".utf8)
        XCTAssertNil(Address.rewriteForGET(request))
        request.httpBody = nil
        request.httpBodyStream = InputStream(data: Data("value".utf8))
        XCTAssertNil(Address.rewriteForGET(request))
    }

    func testRewriteCredentials() throws {
        XCTAssertNil(Address.canonical(try XCTUnwrap(URL(string: "https://user:pass@youtube.com/a"))))
        XCTAssertNil(Address.reachable(try XCTUnwrap(URL(string: "http://user:pass@0.0.0.0:8080/"))))
    }

    func testMappedIPv6() throws {
        for host in ["[::ffff:127.0.0.1]", "[::ffff:c0a8:1]"] {
            XCTAssertEqual(Address.url(from: host)?.scheme, "http")
        }
        XCTAssertEqual(Address.url(from: "[::ffff:8.8.8.8]")?.scheme, "https")
    }

    func testRootQuery() throws {
        let history = History(file: "more-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()

        let page = try XCTUnwrap(URL(string: "https://example.org/?q=term"))
        history.record(page, title: "")
        XCTAssertEqual(history.everything().first?.url, page)
    }

    func testCompletionCase() throws {
        let url = try XCTUnwrap(URL(string: "https://example.org/Name?q=X"))
        let option = Suggestion(key: "example.org/Name?q=X", title: "", url: url, kind: .visited)
        XCTAssertNil(History.finishedPlace("example.org/name?q=x", among: [option]))
        XCTAssertEqual(History.finishedPlace("EXAMPLE.org/Name?q=X", among: [option]), url)
    }

    func testHistoryFilter() throws {
        let history = History(file: "more-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()

        history.record(try XCTUnwrap(URL(string: "https://example.org/a")), title: "Example")
        XCTAssertEqual(history.everything(matching: "\nExample\n").count, 1)
    }

    func testHistoryControl() throws {
        let site = SearchSite(name: "Shop", host: "shop.example", template: "https://shop.example/?q=%s")
        let url = try XCTUnwrap(URL(string: "https://shop.example/?q=ab%00cd"))
        XCTAssertNil(SiteSearch.words(in: url, searchedOn: site))
        let row = History.Trace(key: "k", address: "", title: "", url: url, last: Date(), count: 1)
        XCTAssertEqual(SiteSearch.pastSearches(on: site, in: [row]), [])
    }
}
