import XCTest
@testable import Search

/// A stale startup option must never erase the tabs a window will restore.
@MainActor
final class StartupModeTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    override func tearDown() {
        Store.settings.removeObject(forKey: Preferences.freshKey)
        super.tearDown()
    }

    func testContinueWhereYouLeftOffByDefault() {
        Store.settings.removeObject(forKey: Preferences.freshKey)
        let prefs = Preferences()
        XCTAssertEqual(prefs.startupMode, .continueLast)
        XCTAssertFalse(prefs.startsFresh)
    }

    func testOldSwitchCannotRequestSessionTruncation() {
        Store.settings.set(true, forKey: Preferences.freshKey)
        let prefs = Preferences()
        XCTAssertEqual(prefs.startupMode, .continueLast)
        XCTAssertFalse(prefs.startsFresh)
        // The old value still protects users who opted out of cookie storage.
        XCTAssertTrue(Store.settings.bool(forKey: Preferences.freshKey))
    }

    func testRetiredPickerCannotWriteTheLegacyKey() {
        Store.settings.removeObject(forKey: Preferences.freshKey)
        let prefs = Preferences()
        prefs.startupMode = .newTab
        XCTAssertFalse(prefs.startsFresh)
        XCTAssertNil(Store.settings.object(forKey: Preferences.freshKey))
        XCTAssertEqual(Preferences().startupMode, .continueLast)
    }
}
