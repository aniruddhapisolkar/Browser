import AppKit
import Combine
import Foundation
import XCTest
@testable import Search

/// History clearing removes visits and archived tabs at or after the
/// cutoff while keeping older visits intact (#1835).
@MainActor
final class ClearHistorySpanTests: XCTestCase {
    private var browsers: [Browser] = []

    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testRangeDeletionPublishesOnceAndKeepsOlderPagesOnTheSameHost() throws {
        let history = History(file: "history-range-\(UUID()).json")
        defer { history.retire() }
        history.settleLoad()
        let cutoff = Date()
        let old = try XCTUnwrap(URL(string: "https://kept.example/old"))
        history.take(old, title: "Old", count: 1, last: cutoff.addingTimeInterval(-1))
        for host in ["kept", "other", "third"] {
            let url = try XCTUnwrap(URL(string: "https://\(host).example/new"))
            history.take(url, title: "New", count: 1, last: cutoff)
        }
        _ = history.recent()
        var updates = 0
        let subscription = history.objectWillChange.sink { updates += 1 }
        defer { subscription.cancel() }
        history.forget(since: cutoff)
        XCTAssertEqual(updates, 1)
        XCTAssertEqual(history.everything().map(\.url), [old])
        XCTAssertEqual(history.recent().map(\.url), [old])
        history.forget(since: cutoff)
        XCTAssertEqual(updates, 1)
    }

    override func tearDown() async throws {
        for browser in browsers {
            browser.clearHistory()
            browser.closeAll()
            Session.write(now: true, space: browser.spaceID, Session.Shape(tabs: [], active: -1))
        }
        browsers.removeAll()
        try await super.tearDown()
    }

    func testClearHistoryWipesAllVisitsArchivedTabsAndBackups() throws {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        browsers.append(browser)
        browser.clearHistory()

        let now = Date()
        let old = now.addingTimeInterval(-3 * 86_400)
        let recentURL = URL(string: "https://recent.example/")!
        let olderURL = URL(string: "https://older.example/")!

        browser.history.record(olderURL, title: "Older", at: old)
        browser.history.record(recentURL, title: "Recent", at: now)
        browser.archive.add(olderURL, title: "Older", at: old)
        browser.archive.add(recentURL, title: "Recent", at: now)

        let today = Backups.folder.appendingPathComponent(Backups.day(of: now), isDirectory: true)
        let oldDay = Backups.folder.appendingPathComponent("2001-01-01", isDirectory: true)
        for dir in [today, oldDay] { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) }

        browser.clearHistory()

        XCTAssertTrue(browser.history.everything().isEmpty)
        XCTAssertTrue(browser.archive.listed(now: now).isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: today.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: oldDay.path))
    }

    /// A partial clear takes the Backups day folders from the cutoff's day
    /// on, and latest/ and shrunk/, which may hold rows from any time since;
    /// older days stay.
    func testPartialClearTakesBackupsFromTheCutoffsDayOn() throws {
        let files = FileManager.default
        try? files.removeItem(at: Backups.folder)
        defer { try? files.removeItem(at: Backups.folder) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 15)))
        for sub in ["2026-11-27", "2026-11-28", "2026-11-29", "2026-11-30", "latest", "shrunk", "deleted"] {
            let dir = Backups.folder.appendingPathComponent(sub, isDirectory: true)
            try files.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data("[]".utf8).write(to: dir.appendingPathComponent("windows.json"))
        }
        let cutoff = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 0)))
        Backups.wipe(since: cutoff, calendar: calendar)
        let left = try files.contentsOfDirectory(atPath: Backups.folder.path).sorted()
        XCTAssertEqual(left, ["2026-11-27", "2026-11-28", "deleted"])

        Backups.wipe(since: now.addingTimeInterval(-3600), calendar: calendar)
        XCTAssertEqual(try files.contentsOfDirectory(atPath: Backups.folder.path).sorted(), ["2026-11-27", "2026-11-28", "deleted"])
    }

    /// A partial clear forgets where the files fetched since the cutoff came
    /// from; older downloads keep their address. All history forgets every one.
    func testPartialClearForgetsOnlyRecentDownloadAddresses() throws {
        let loot = Loot.of(Profile.personalID)
        loot.forgetAll()
        defer { loot.forgetAll() }
        let now = Date()
        loot.add(Keep(name: "old.zip", from: "old.example", path: "/tmp/span-old.zip",
                      date: now.addingTimeInterval(-3 * 3600), address: "https://old.example/old.zip"))
        loot.add(Keep(name: "new.zip", from: "new.example", path: "/tmp/span-new.zip",
                      date: now.addingTimeInterval(-600), address: "https://new.example/new.zip"))
        loot.forgetAddresses(since: now.addingTimeInterval(-3600))
        let by = Dictionary(uniqueKeysWithValues: loot.kept.map { ($0.name, $0.address) })
        XCTAssertEqual(by["old.zip"] ?? nil, "https://old.example/old.zip")
        XCTAssertNil(by["new.zip"] ?? nil)
        loot.forgetAddresses()
        XCTAssertTrue(loot.kept.allSatisfy { $0.address == nil })
    }
}
