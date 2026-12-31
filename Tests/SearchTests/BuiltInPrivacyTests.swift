import WebKit
import XCTest
@testable import Search

@MainActor
final class BuiltInPrivacyTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testOldSettingsCannotDisableProtection() throws {
        let defaults = Store.settings
        let old = ["sites.keep": true, "privacy.gpc": false, "privacy.clickIDs": false,
                   "privacy.httpsFirst": false, "shield": false]
        let saved = old.keys.map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        for (key, value) in old { defaults.set(value, forKey: key) }
        let prefs = Preferences()
        XCTAssertFalse(prefs.keepsSignIns)
        XCTAssertTrue(prefs.sendsPrivacySignal && prefs.removesClickIDs && prefs.triesHTTPSFirst && prefs.shielded)
        for shy in [false, true] {
            let config = Web.configuration(shy: shy)
            XCTAssertTrue(config.preferences.isFraudulentWebsiteWarningEnabled)
            if #available(macOS 15.2, *) {
                XCTAssertEqual(config.defaultWebpagePreferences.preferredHTTPSNavigationPolicy, .userMediatedFallbackToHTTP)
            }
            if PrivacySignal.possible {
                XCTAssertEqual(config.defaultWebpagePreferences.value(forKey: "globalPrivacyControlEnabled") as? Bool, true)
            }
        }
    }

    func testPublicAndLocalNavigationPolicies() throws {
        guard #available(macOS 15.2, *) else { throw XCTSkip("No WebKit HTTPS policy") }
        let prefs = WKWebpagePreferences()
        HTTPSFirst.apply(to: prefs, for: try XCTUnwrap(URL(string: "http://localhost:8000")))
        XCTAssertEqual(prefs.preferredHTTPSNavigationPolicy, .keepAsRequested)
        HTTPSFirst.apply(to: prefs, for: try XCTUnwrap(URL(string: "http://example.com")))
        XCTAssertEqual(prefs.preferredHTTPSNavigationPolicy, .userMediatedFallbackToHTTP)
        HTTPSFirst.apply(to: prefs, for: try XCTUnwrap(URL(string: "http://example.com/")), method: "POST")
        XCTAssertEqual(prefs.preferredHTTPSNavigationPolicy, .errorOnFailure)
        HTTPSFirst.apply(to: prefs, for: try XCTUnwrap(URL(string: "http://example.com/?token=secret")))
        XCTAssertEqual(prefs.preferredHTTPSNavigationPolicy, .errorOnFailure)
    }
}
