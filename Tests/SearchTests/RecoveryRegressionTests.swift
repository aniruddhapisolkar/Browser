import AppKit
import XCTest
@testable import Search

@MainActor
final class RecoveryRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testMissingActive() throws {
        let raw = Data(#"{"tabs":[{"url":"https://one.example/","title":"One"}]}"#.utf8)
        let shape = try JSONDecoder().decode(Session.Shape.self, from: raw)

        XCTAssertEqual(shape.tabs.count, 1)
        XCTAssertEqual(shape.active, 0)
    }
}
