import AppKit
import Combine
import XCTest
@testable import Search

/// View › Toggle Dark Mode (#2758): the other of light and dark, found from
/// the address field by "dark", "light" or "theme".
@MainActor
final class ToggleLookTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testGoesToTheOther() {
        XCTAssertEqual(Look.light.opposite, .dark)
        XCTAssertEqual(Look.dark.opposite, .light)
    }

    func testOnlyLastSelectionInATurnRepaints() async {
        let prefs = Shared.prefs
        let original = prefs.look
        defer { prefs.look = original; original.apply(immediately: true) }
        Look.light.apply(immediately: true)
        var changes = 0
        let observer = NotificationCenter.default.publisher(for: Look.didChange).sink { _ in changes += 1 }
        defer { observer.cancel() }
        Look.dark.apply()
        Look.light.apply()
        await nextTurn()
        XCTAssertEqual(changes, 0)
        Look.dark.apply()
        Look.light.apply()
        Look.dark.apply()
        await nextTurn()
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(NSApp.appearance?.name, .darkAqua)
        Look.light.apply()
        Look.dark.apply(immediately: true)
        await nextTurn()
        XCTAssertEqual(NSApp.appearance?.name, .darkAqua)
    }

    private func nextTurn() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    func testReaderFollowsTheBrowserUntilExplicitlyOverridden() {
        let defaults = Store.settings
        let saved = ["look", "reader.look", "reader.follows"].map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        defaults.set(true, forKey: "reader.follows")
        defaults.removeObject(forKey: "reader.look")
        defaults.set("light", forKey: "look")
        XCTAssertEqual(Reader.look, .light)
        XCTAssertEqual(Reader.pageLook, "system")
        defaults.set("dark", forKey: "look")
        XCTAssertEqual(Reader.look, .dark)
        Reader.look = .light
        XCTAssertEqual(Reader.pageLook, "light")
    }

    func testToolbarRemeasuresAfterSwitchingFromCompactStripToSidebar() {
        let prefs = Shared.prefs
        let before = (prefs.sidebar, prefs.compactStrip)
        defer { (prefs.sidebar, prefs.compactStrip) = before }
        prefs.sidebar = false
        prefs.compactStrip = true
        XCTAssertEqual(Toolbar.height, 36)
        prefs.sidebar = true
        XCTAssertEqual(Toolbar.height, 52)
        XCTAssertEqual(Toolbar.inCard, 52 - 2 * Metrics.cardGap)
    }

    func testRelookDoesNotWakeASleepingTab() {
        let tab = Search.Tab(bench: true)
        tab.restore(url: URL(string: "https://sleeping.example/")!, title: "Sleeping")
        XCTAssertNil(tab.built)
        Favicons.shared.relook([tab])
        XCTAssertNil(tab.built)
    }

    func testFoundFromTheAddressField() throws {
        let command = try XCTUnwrap(Command.named("view.look"))
        XCTAssertNil(command.defaultKey)
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }
        for typed in ["dark", "light", "dark mode", "theme"] {
            XCTAssertTrue(AddressCommand.listed(typed, in: browser).contains(.menu("view.look")), typed)
        }
    }
}
