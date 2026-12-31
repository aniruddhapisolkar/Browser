import AppKit
import Foundation
import XCTest
@testable import Search

/// History and Clear Browsing Data stay inside the single Settings tab
/// (Privacy / History) with no separate History browser tab.
@available(macOS 15.4, *)
@MainActor
final class ClearBrowsingDataTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    private func fresh() -> Browser {
        _ = NSApplication.shared
        return Browser(record: WindowRecord())
    }

    func testClearBrowsingDataOpensPrivacyInSettingsWithoutHistoryTab() {
        let browser = fresh()
        XCTAssertFalse(browser.recalling)

        browser.clearBrowsingData()

        XCTAssertEqual(browser.tabs.filter { $0.page?.kind == .settings }.count, 1)
        XCTAssertEqual(browser.tabs.filter { $0.page?.kind == .history }.count, 0)
        XCTAssertEqual(browser.active?.page, InternalPage(.settings, "privacy"))
        XCTAssertFalse(browser.recalling)
    }

    func testShowHistoryOpensHistoryInsideSameSettingsTab() {
        let browser = fresh()
        browser.clearBrowsingData()

        browser.recalling = true

        XCTAssertTrue(browser.recalling)
        XCTAssertEqual(browser.tabs.filter { $0.page?.kind == .settings }.count, 1)
        XCTAssertEqual(browser.tabs.filter { $0.page?.kind == .history }.count, 0)
        XCTAssertEqual(browser.active?.page, InternalPage(.settings, "history"))
    }

    func testSwitchingBackAndForthKeepsOneSettingsTab() {
        let browser = fresh()
        browser.recalling = true
        browser.clearBrowsingData()
        browser.recalling = true
        browser.recalling = false

        XCTAssertEqual(browser.tabs.filter { $0.page?.kind == .settings }.count, 1)
        XCTAssertEqual(browser.tabs.filter { $0.page?.kind == .history }.count, 0)
        XCTAssertEqual(browser.active?.page, InternalPage(.settings, "privacy"))
        XCTAssertFalse(browser.recalling)
    }

    func testSpacesAutomaticallyIsolateHistoryAndStoreAndClearSeparately() {
        let browser = fresh()
        let hadSpaces = browser.prefs.usesSpaces
        browser.prefs.usesSpaces = true
        let first = browser.spaceID
        browser.addSpace(named: "Work")
        let work = browser.spaces.last(where: { $0.id != first })!.id
        defer {
            browser.switchSpace(to: first)
            browser.deleteSpace(work)
            browser.prefs.usesSpaces = hadSpaces
        }

        XCTAssertNotEqual(first, work)
        XCTAssertTrue(Spaces.ownsStore(work))
        XCTAssertFalse(Spaces.store(for: work) === Spaces.store(for: first))

        let personalURL = URL(string: "https://personal.example/")!
        let workURL = URL(string: "https://work.example/")!
        Spaces.history(for: first).forget()
        Spaces.history(for: work).forget()
        Spaces.history(for: first).record(personalURL, title: "Personal")
        Spaces.history(for: work).record(workURL, title: "Work")

        browser.clearHistory(in: work)

        XCTAssertTrue(Spaces.history(for: work).everything().isEmpty)
        XCTAssertEqual(Spaces.history(for: first).everything().map(\.url), [personalURL])
        Spaces.history(for: first).forget()
    }
}
