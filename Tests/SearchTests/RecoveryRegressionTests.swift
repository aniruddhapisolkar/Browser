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

    func testEraseDuringSave() throws {
        let id = UUID()
        let file = Store.file("session-\(id.uuidString).json")
        defer { Disk.remove(file) }
        let gate = DispatchSemaphore(value: 0)
        Disk.write(Store.file("session-test-gate")) { _ = gate.wait(timeout: .now() + 3); return nil }
        Session.write(space: id, .init(tabs: [.init(url: "https://example.org", title: "Test")], active: 0))
        Session.erase(space: id, .forGood)
        gate.signal()
        Disk.drain()
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testEquivalentDiskPaths() throws {
        let file = Store.file("alias-\(UUID()).json")
        defer { Disk.remove(file) }
        let gate = DispatchSemaphore(value: 0)
        Disk.write(Store.file("test-disk-gate")) { _ = gate.wait(timeout: .now() + 3); return nil }
        Disk.remove(file.deletingLastPathComponent().appendingPathComponent("./" + file.lastPathComponent))
        Disk.write(file, now: true) { Data("new".utf8) }
        gate.signal()
        Disk.drain()
        XCTAssertEqual(try Data(contentsOf: file), Data("new".utf8))
    }

    func testBackupScope() throws {
        XCTAssertFalse(Backups.keeps("session-cookies-personal.json"))
        XCTAssertTrue(Backups.keeps("session-" + UUID().uuidString + ".json"))
    }

    func testRepeatedQuarantine() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        let file = root.appendingPathComponent("tabs.json")
        for n in 1...4 {
            try Data(String(n).utf8).write(to: file)
            Store.quarantine(file)
        }
        XCTAssertFalse(files.fileExists(atPath: file.path))
        XCTAssertEqual(try files.contentsOfDirectory(atPath: root.path).count, 4)
    }

    func testBackupExtension() throws {
        let name = "bookmarks-\(UUID())"
        let files = FileManager.default
        try files.createDirectory(at: Backups.folder, withIntermediateDirectories: true)
        let other = Backups.folder.appendingPathComponent(name + ".1234.data")
        defer { try? files.removeItem(at: other) }
        try Data("keep".utf8).write(to: other)
        Backups.forgetBookmarks(of: name + ".json")
        XCTAssertTrue(files.fileExists(atPath: other.path))
    }

    func testRapidBackups() throws {
        let name = "bookmarks-\(UUID()).json"
        defer { Backups.forgetBookmarks(of: name) }
        for n in 0..<12 {
            _ = Backups.keepBookmarks(Data([UInt8(n)]), list: name)
        }
        let rows = try Backups.bookmarkCopies(of: name).map { try Data(contentsOf: $0) }
        XCTAssertEqual(rows, [11, 10, 9, 8, 7].map { Data([UInt8($0)]) })
    }
}
