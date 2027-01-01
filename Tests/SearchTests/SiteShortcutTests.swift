import AppKit
import XCTest
@testable import Search

/// A site shortcut typed on its own in the address field opens its site:
/// "gh", then Return, goes to GitHub. Words after it are a search as usual.
@MainActor
final class SiteShortcutTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testTypingTheShortcutAloneOpensTheSite() throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let browser = Browser(record: WindowRecord())
        let kept = browser.prefs.keywords
        let engine = browser.prefs.engine
        defer {
            browser.prefs.keywords = kept
            browser.prefs.engine = engine
            browser.closeAll()
        }
        browser.prefs.keywords = [Keyword(keyword: "gh", template: "https://github.com")]
        browser.prefs.engine = .custom
        browser.prefs.customEngine = "https://search.example/?q=%s"

        // Where the field sends what is typed in it.
        XCTAssertEqual(browser.destination(for: "gh")?.absoluteString, "https://github.com")
        XCTAssertEqual(browser.destination(for: " GH ")?.absoluteString, "https://github.com")
        XCTAssertEqual(browser.destination(for: "gh issues")?.absoluteString,
                       "https://search.example/?q=gh%20issues", "words after it are searched for as usual")

        // And the row the list offers for it, which Return takes.
        let tab = try XCTUnwrap(browser.tabs.first)
        tab.restore(url: try XCTUnwrap(URL(string: "https://example.com/")), title: "Page")
        browser.select(tab)
        browser.edit()
        browser.typed = "gh"
        let offered = try XCTUnwrap(browser.offers.first { $0.url.absoluteString == "https://github.com" },
                                    "the shortcut is offered while it is typed")
        XCTAssertEqual(offered.title, "github.com")
        XCTAssertEqual(offered.kind, .search)
    }
}
