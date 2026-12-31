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

    func testBadGroup() throws {
        let raw = Data(#"{"tabs":[{"url":"https://one.example/","title":"One"}],"active":0,"groups":[{},{"id":"00000000-0000-0000-0000-000000000002","name":"Good"}]}"#.utf8)
        let shape = try JSONDecoder().decode(Session.Shape.self, from: raw)

        XCTAssertEqual(shape.groups?.first?.name, "Good")
    }

    func testRepeatedGroupID() throws {
        let raw = Data(#"{"tabs":[{"url":"https://one.example/","title":"One"}],"active":0,"groups":[{"id":"00000000-0000-0000-0000-000000000002","name":"Good"},{"id":"00000000-0000-0000-0000-000000000002","name":"Good"}]}"#.utf8)
        let shape = try JSONDecoder().decode(Session.Shape.self, from: raw)

        XCTAssertEqual(shape.groups?.count, 1)
    }

    func testBadSplit() throws {
        let raw = Data(#"{"tabs":[{"url":"https://one.example/","title":"One"},{"url":"https://one.example/","title":"One"}],"active":0,"splits":[null,{"tabs":[0,1]}]}"#.utf8)
        let shape = try JSONDecoder().decode(Session.Shape.self, from: raw)

        XCTAssertEqual(shape.splits.first?.tabs, [0, 1])
    }

    func testBlankName() throws {
        let tab = Session.Entry(url: "https://one.example/", title: "One", name: " \t")
        XCTAssertEqual(Session.fresh(.init(tabs: [tab], active: 0)).tabs.count, 0)
    }

    func testSplitFocus() throws {
        let raw = Data(#"{"tabs":[{"url":"https://one.example/","title":"One"},{"url":"https://one.example/","title":"One"},{"url":"https://one.example/","title":"One"}],"active":0,"splits":[{"tabs":[0,1],"focused":2}]}"#.utf8)
        let shape = try JSONDecoder().decode(Session.Shape.self, from: raw)

        XCTAssertNil(shape.splits.first?.focused)
    }
}
