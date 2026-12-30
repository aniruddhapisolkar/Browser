import XCTest
import SwiftUI
@testable import Search

/// The calm card after an update and Settings › What's New: each release's
/// counts match its CHANGELOG section, its settings are real rows, the
/// sentence reads right, and the dot comes with an update and goes once
/// What's New is opened.
@MainActor
final class WhatsNewTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testSettingsAreRealRowsOnce() {
        for release in WhatsNew.releases {
            XCTAssertEqual(Set(release.settings).count, release.settings.count, release.version)
            for id in release.settings {
                XCTAssertNotNil(SettingsIndex.item(id), "\(release.version): \(id)")
            }
            XCTAssertEqual(WhatsNew.items(release).map(\.id), release.settings, release.version)
        }
        XCTAssertTrue(WhatsNew.releases.first { $0.version == "1.0.23" }?.settings.contains("sidebar.roomy") == true,
                      "Roomier tabs now enlarges pinned squares")
        XCTAssertEqual(WhatsNew.releases.first { $0.version == "1.0.22" }?.settings.first, "meet.pip")
    }

    /// The popup stays simple: a short title, two short lines, no list. The
    /// details live in Settings › What's New, which still has its highlights.
    func testCardTextStaysShort() {
        XCTAssertLessThanOrEqual(WhatsNewCard.title.count, 24)
        XCTAssertLessThanOrEqual(WhatsNewCard.lines.count, 2)
        for line in WhatsNewCard.lines {
            XCTAssertLessThanOrEqual(line.split(separator: " ").count, 8, line)
        }
        let all = ([WhatsNewCard.title] + WhatsNewCard.lines).joined(separator: " ").lowercased()
        XCTAssertFalse(all.contains("shorten"), "not in this build")
        XCTAssertFalse(all.contains("cookie") || all.contains("signed in"), "that fix is not on main")
        XCTAssertEqual(WhatsNewCard.lines.first, "A few small improvements and fixes.")
        // The details are in Settings › What's New.
        let release = WhatsNew.releases[0]
        XCTAssertTrue((4...6).contains(release.highlights.count))
        for item in release.highlights {
            XCTAssertNotNil(NSImage(systemSymbolName: item.symbol, accessibilityDescription: nil), item.symbol)
        }
    }

    /// The note after an update can be switched off, on the card or in
    /// Settings; on unless turned off, and then not shown even for a new
    /// version, while Settings › What's New keeps its dot.
    func testNoteAfterUpdatesCanBeTurnedOff() throws {
        let suite = "whatsnew-note-\(UUID().uuidString)"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let prefs = Shared.prefs
        let before = prefs.updateNote
        defer { prefs.updateNote = before }
        let release = WhatsNew.Release(version: "9.9.9")
        // Default: on, with nothing stored.
        prefs.updateNote = true
        XCTAssertTrue(WhatsNew.due(prefs: prefs, welcoming: false, store: store, release: release, testing: false))
        XCTAssertFalse(WhatsNew.due(prefs: prefs, welcoming: false, store: store, release: release, testing: false), "once per version")
        // Off: a newer version still shows nothing, and the dot is there.
        prefs.updateNote = false
        let newer = WhatsNew.Release(version: "9.9.10")
        XCTAssertFalse(WhatsNew.due(prefs: prefs, welcoming: false, store: store, release: newer, testing: false))
        XCTAssertEqual(store.string(forKey: WhatsNew.dotKey), "9.9.10")
        // Back on: the next version shows again.
        prefs.updateNote = true
        XCTAssertTrue(WhatsNew.due(prefs: prefs, welcoming: false, store: store, release: .init(version: "9.9.11"), testing: false))
    }

    func testNoteDefaultIsOn() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "whatsnew-default-\(UUID().uuidString)"))
        XCTAssertNil(store.object(forKey: Preferences.updateNoteKey))
        XCTAssertEqual(store.object(forKey: Preferences.updateNoteKey) as? Bool ?? true, true)
        XCTAssertEqual(WhatsNewCard.stopLabel, "Don't show this after updates")
        let row = try XCTUnwrap(SettingsIndex.item("news.note"))
        XCTAssertEqual(row.title, "Show a note after updates")
        XCTAssertFalse(row.advanced, "visible, not under Advanced")
        XCTAssertEqual(row.keys, [Preferences.updateNoteKey])
        for words in ["update", "what's new", "popup", "note after updates"] {
            XCTAssertTrue(SettingsIndex.find(words).contains { $0.id == "news.note" }, words)
        }
        XCTAssertTrue(SettingsIndex.drawn.contains { $0.id == "news.note" })
    }

    func testReleasesAreNewestFirst() {
        for (a, b) in zip(WhatsNew.releases, WhatsNew.releases.dropFirst()) {
            XCTAssertTrue(WhatsNew.older(b.version, than: a.version), "\(b.version) before \(a.version)")
        }
    }

    func testSummary() {
        XCTAssertEqual(WhatsNew.summary(.init(version: "1.0.22", changes: 26, fixes: 63)),
                       "26 new features and changes, 63 fixes in 1.0.22")
        XCTAssertEqual(WhatsNew.summary(.init(version: "1.0.9", changes: 1, fixes: 1)),
                       "1 new feature or change, 1 fix in 1.0.9")
        XCTAssertEqual(WhatsNew.summary(.init(version: "1.0.23")), "What's new in 1.0.23")
    }

    func testLatestIsTheNewestReleaseNotAfterTheVersion() {
        XCTAssertEqual(WhatsNew.latest(for: "1.0.22")?.version, "1.0.22")
        XCTAssertEqual(WhatsNew.latest(for: "1.0.22.1")?.version, "1.0.22")
        XCTAssertEqual(WhatsNew.latest(for: "9.0")?.version, WhatsNew.releases.first?.version)
        // A dev build falls back to the newest.
        XCTAssertEqual(WhatsNew.latest(for: "dev")?.version, WhatsNew.releases.first?.version)
    }

    func testDotUntilOpened() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "whatsnew-dot-\(UUID().uuidString)"))
        XCTAssertFalse(WhatsNew.unopened(store), "no dot on a fresh install")
        guard let latest = WhatsNew.latest else { return XCTFail("no release") }
        store.set(latest.version, forKey: WhatsNew.dotKey)
        XCTAssertTrue(WhatsNew.unopened(store))
        WhatsNew.opened(store)
        XCTAssertFalse(WhatsNew.unopened(store))
        store.set("1.0.1", forKey: WhatsNew.dotKey)
        XCTAssertFalse(WhatsNew.unopened(store), "a dot from an older update doesn't linger")
    }

    /// Sync with iCloud and Handoff, offered as rows while off and not yet
    /// seen there; gone once seen or turned on.
    func testWorthALook() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "whatsnew-worth-\(UUID().uuidString)"))
        let prefs = Shared.prefs
        let before = prefs.handoff
        defer { prefs.handoff = before }
        prefs.handoff = false
        let first = WhatsNew.worthALook(prefs, store)
        XCTAssertTrue(first.contains("handoff"))
        XCTAssertEqual(first.contains("icloud"), !ICloudSync.shared.on && !Sync.shared.on)
        for id in first { XCTAssertNotNil(SettingsIndex.item(id), id) }
        XCTAssertEqual(WhatsNew.toggles.filter(\.lead).compactMap(\.settingsID), ["icloud", "handoff"])
        // Turned on: not offered.
        prefs.handoff = true
        XCTAssertFalse(WhatsNew.worthALook(prefs, store).contains("handoff"))
        // Seen once: not offered again, even off.
        prefs.handoff = false
        WhatsNew.sawWorth(first, store)
        XCTAssertEqual(WhatsNew.worthALook(prefs, store), [])
        WhatsNew.sawWorth(first, store)
        XCTAssertEqual(store.stringArray(forKey: WhatsNew.worthSeenKey)?.count, first.count)
    }

    func testWhatsNewSectionTopsTheRail() {
        XCTAssertEqual(SettingsPanel.Page.blocks.first?.first, .whatsNew)
        XCTAssertEqual(SettingsPanel.Page.named("whatsnew"), .whatsNew)
        XCTAssertEqual(SettingsPanel.Page.named(SettingsPanel.Page.whatsNew.rawValue), .whatsNew)
    }

    func testURLBarFindsTheAddressBar() {
        for words in ["url bar", "address bar", "url field"] {
            XCTAssertTrue(SettingsIndex.find(words).contains { $0.id == "address.shown" }, words)
        }
    }

    func testRoomierPinSquares() {
        XCTAssertEqual(SideBar.square(roomy: false), 34)
        // As much taller as the rows: 36 for 28.
        XCTAssertEqual(SideBar.square(roomy: true), 44)
        XCTAssertEqual(SideBar.square(roomy: true) / SideBar.square(roomy: false), 36 / 28, accuracy: 0.02)
    }
}
