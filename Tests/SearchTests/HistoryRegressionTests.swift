import AppKit
import XCTest
@testable import Search

@MainActor
final class HistoryRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testCopyAddress() throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }
        let tab = browser.newTab()
        tab.restore(url: try XCTUnwrap(URL(string: "https://user:private@example.org/a")), title: "Example")
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }

        browser.copyAddress(of: tab, to: board)
        XCTAssertEqual(board.string(forType: .string), "https://example.org/a")
        browser.extendTabSelection(to: tab, modifiers: .shift)
        browser.copySelectedTabLinks(to: board)
        XCTAssertEqual(browser.selectedTabLinks, ["https://example.org/a"])
    }

    func testMarkdownCredentials() throws {
        let url = try XCTUnwrap(URL(string: "https://name:secret@example.org/path"))
        XCTAssertEqual(Browser.markdownLink("A", url), "[A](https://example.org/path)")
    }

    func testMarkdownDestination() throws {
        let url = try XCTUnwrap(URL(string: "https://example.org/path)?q=(test"))
        XCTAssertEqual(Browser.markdownLink("A", url), "[A](<https://example.org/path)?q=(test>)")
    }

    func testMarkdownMultiline() throws {
        let url = try XCTUnwrap(URL(string: "https://example.org/"))
        XCTAssertEqual(Browser.markdownLink("A\r\n\r\nB", url), "[A B](https://example.org/)")
    }

    func testNewestVisit() throws {
        let history = History(file: "regression-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()
        let url = try XCTUnwrap(URL(string: "https://example.org/a"))
        let time = Date()

        let new = try XCTUnwrap(URL(string: "https://example.org/a#chapter"))
        history.take(url, title: "Old", count: 4, last: time)
        history.take(new, title: "New", count: 1, last: time.addingTimeInterval(15))
        history.take(url, title: "Old", count: 3, last: time)
        XCTAssertEqual(history.everything().first?.url, new)
        XCTAssertEqual(history.everything().first?.title, "New")
        XCTAssertEqual(history.everything().first?.count, 4)
    }

    func testLateVisit() throws {
        let history = History(file: "regression-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()
        let url = try XCTUnwrap(URL(string: "https://example.org/a"))
        let time = Date()

        history.record(url, title: "Now", at: time)
        history.record(url, title: "Before", at: time.addingTimeInterval(-5))
        XCTAssertEqual(history.everything().first?.last, time)
        XCTAssertEqual(history.everything().first?.title, "Now")
        XCTAssertEqual(history.everything().first?.count, 2)
    }

    func testRetiredHistory() throws {
        let history = History(file: "regression-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()
        let url = try XCTUnwrap(URL(string: "https://example.org/a"))
        let time = Date()

        history.retire()
        history.record(url, title: "Late")
        history.take(url, title: "Later", count: 2, last: time)
        XCTAssertTrue(history.everything().isEmpty)
    }

    func testMissingHost() throws {
        let history = History(file: "regression-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()
        let url = try XCTUnwrap(URL(string: "https:/missing"))
        let time = Date()

        history.record(url, title: "Broken")
        history.take(url, title: "Broken", count: 1, last: time)
        XCTAssertTrue(history.everything().isEmpty)
    }

    func testOldHistory() throws {
        let rows = Data(#"[{"url":"file:///tmp/private","key":"local","title":"File","last":0,"count":1},{"url":"https://ok.example/a","key":"valid","title":"OK","last":0,"count":1}]"#.utf8)
        let history = History(file: "regression-\(UUID()).json", read: { _ in rows })
        defer { history.retire() }
        history.settleLoad()
        XCTAssertEqual(history.everything().map(\.title), ["OK"])
    }

    func testExportTitle() throws {
        let history = History(file: "regression-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()
        let url = try XCTUnwrap(URL(string: "https://example.org/a"))
        let time = Date()

        let second = History(file: "other-\(UUID()).json", read: { _ in nil })
        defer { second.retire() }
        history.record(url, title: "", at: time)
        second.record(url, title: "Known", at: time.addingTimeInterval(-10))
        XCTAssertEqual(HistoryExport.entries([history, second]).first?.title, "Known")
    }

    func testExportTie() throws {
        let history = History(file: "regression-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()
        let url = try XCTUnwrap(URL(string: "https://example.org/a"))
        let time = Date()

        for n in 10...39 {
            history.record(url.appendingPathComponent(String(n)), title: "Page", at: time)
        }
        let addresses = HistoryExport.entries([history]).map(\.url)
        XCTAssertEqual(addresses, addresses.sorted())
    }

    func testHistoryTie() throws {
        let history = History(file: "regression-\(UUID()).json", read: { _ in nil })
        defer { history.retire() }
        history.settleLoad()
        let url = try XCTUnwrap(URL(string: "https://example.org/a"))
        let time = Date()

        for n in 10...39 {
            history.record(url.appendingPathComponent(String(n)), title: "Page", at: time)
        }
        let keys = history.everything().map(\.key)
        XCTAssertEqual(keys, keys.sorted())
        XCTAssertEqual(history.recent().map(\.key), Array(keys.sorted().prefix(8)))
    }
}
