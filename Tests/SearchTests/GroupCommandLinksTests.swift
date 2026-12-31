import AppKit
import XCTest
@testable import Search

@MainActor
final class GroupCommandLinksTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    private func withPage(_ check: (Browser, Tab) throws -> Void) throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let prefs = Shared.prefs
        let saved = (prefs.groupsCommandLinks, prefs.usesTabGroups, prefs.lazyTabs, prefs.privateTabsInSeparateWindow)
        prefs.groupsCommandLinks = true
        prefs.usesTabGroups = true
        prefs.lazyTabs = true
        prefs.privateTabsInSeparateWindow = false
        // Group changes save the session immediately. Don't restore a
        // previous test's group or leave ours for the next window.
        Session.write(now: true, space: Space.firstID, Session.Shape(tabs: [], active: 0))
        let browser = Browser(record: WindowRecord(space: Space.firstID))
        browser.welcoming = false
        defer {
            browser.closeAll()
            Session.write(now: true, space: browser.spaceID, Session.Shape(tabs: [], active: 0))
            (prefs.groupsCommandLinks, prefs.usesTabGroups, prefs.lazyTabs, prefs.privateTabsInSeparateWindow) = saved
        }
        let page = try XCTUnwrap(browser.tabs.last)
        page.restore(url: URL(string: "https://www.example.org/start")!, title: "Start")
        try check(browser, page)
    }

    func testRetiredSwitchIsAbsentAndCannotEnableAutomaticGrouping() {
        let key = "tabs.groupCommandLinks"
        let saved = Store.settings.object(forKey: key)
        defer { Store.settings.set(saved, forKey: key) }
        Store.settings.removeObject(forKey: key)
        let prefs = Preferences()
        XCTAssertFalse(prefs.groupsCommandLinks)
        XCTAssertFalse(SettingsIndex.find("command click").contains { $0.id == key && $0.within == "tabs.newPlace" })
        prefs.groupsCommandLinks = true
        XCTAssertFalse(Preferences().groupsCommandLinks)
    }

    func testCommandClicksKeepClickOrderWithoutCreatingGroups() throws {
        try withPage { browser, page in
            let source = try XCTUnwrap(page.address)
            let first = URL(string: "https://example.net/1")!
            let second = URL(string: "https://example.net/2")!
            page.onLinkClick?(page, first, .command)
            XCTAssertNil(page.groupID)
            page.onLinkClick?(page, second, .command)
            XCTAssertTrue(browser.tabGroups.isEmpty)
            XCTAssertEqual(browser.tabs.compactMap(\.address), [source, first, second])
            XCTAssertEqual(browser.activeID, page.id)
            XCTAssertNil(browser.editingGroupID)
        }
    }

    func testOtherClicksAndEarlierTabsStayLoose() throws {
        try withPage { browser, page in
            let url = URL(string: "https://example.net/")!
            browser.prefs.groupsCommandLinks = false
            page.onLinkClick?(page, url, .command)
            browser.prefs.groupsCommandLinks = true
            page.onLinkClick?(page, url, .middle)
            XCTAssertTrue(browser.tabGroups.isEmpty)
            let earlier = browser.tabs.filter { $0 !== page }
            XCTAssertEqual(earlier.count, 2)
            page.onLinkClick?(page, url, .command)
            XCTAssertNil(page.groupID)
            XCTAssertEqual(browser.tabs.count, 4)
            XCTAssertTrue(earlier.allSatisfy { $0.groupID == nil })
        }
    }

    func testASplitStaysTogetherAndShiftStillBringsTheLinkForward() throws {
        try withPage { browser, page in
            let saved = browser.prefs.splitView
            defer { browser.prefs.splitView = saved }
            browser.prefs.splitView = true
            page.restore(url: URL(string: "about:blank#one")!, title: "One")
            let partner = browser.newTab()
            partner.restore(url: URL(string: "about:blank#two")!, title: "Two")
            browser.pair(partner, with: page, onLeft: false)
            partner.onLinkClick?(partner, URL(string: "about:blank#three")!, .shiftCommand)
            XCTAssertNil(page.groupID)
            let link = try XCTUnwrap(browser.active)
            XCTAssertTrue(browser.split(for: page)?.contains(partner.id) == true)
            XCTAssertEqual(browser.tabs.map(\.id), [page.id, partner.id, link.id])
            XCTAssertNotEqual(link.id, partner.id)
        }
    }

    func testPinsAndPrivateTabsNeverStartGroups() throws {
        try withPage { browser, page in
            let url = URL(string: "https://example.net/")!
            browser.pin(page)
            defer { browser.unpin(page) }
            XCTAssertNotNil(page.pin)
            page.onLinkClick?(page, url, .command)
            let privateBrowser = Browser(record: WindowRecord(), privateWindow: true)
            defer { privateBrowser.closeAll() }
            let shy = privateBrowser.newShyTab()
            shy.restore(url: url, title: "Private")
            shy.onLinkClick?(shy, url, .command)
            XCTAssertTrue(browser.tabGroups.isEmpty)
            XCTAssertTrue(privateBrowser.tabGroups.isEmpty)
            XCTAssertEqual(privateBrowser.tabs.filter(\.shy).count, 2)
            XCTAssertFalse(browser.tabs.contains(where: \.shy))
        }
    }
}
