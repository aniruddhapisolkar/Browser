import AppKit
import XCTest
@testable import Search

@MainActor
final class AddressRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testNestedScheme() throws {
        for input in ["example.org/go?to=https://other.example/a", "example.org/https://example.net/", "localhost:8080/#https://example.org"] {
            XCTAssertEqual(Address.url(from: input)?.host(), input.hasPrefix("localhost") ? "localhost" : "example.org")
        }
        XCTAssertNil(Address.url(from: "other://example.org"))
    }
}
