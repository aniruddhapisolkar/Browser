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

    func testMissingTitle() throws {
        let raw = Data(#"{"tabs":[{"url":"https://one.example/"}],"active":0}"#.utf8)
        let shape = try JSONDecoder().decode(Session.Shape.self, from: raw)

        XCTAssertEqual(shape.tabs.first?.url, "https://one.example/")
        XCTAssertEqual(shape.tabs.first?.title, "")
    }

    func testBadPin() throws {
        let raw = Data(#"{"tabs":[{"url":"https://one.example/","title":"One","pin":false,"name":3,"home":true}],"active":0}"#.utf8)
        let shape = try JSONDecoder().decode(Session.Shape.self, from: raw)

        XCTAssertEqual(shape.tabs.count, 1)
        XCTAssertNil(shape.tabs.first?.pin)
        XCTAssertNil(shape.tabs.first?.name)
        XCTAssertNil(shape.tabs.first?.home)
    }
}
