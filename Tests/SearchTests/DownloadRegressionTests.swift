import AppKit
import XCTest
@testable import Search

@MainActor
final class DownloadRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testLongComponent() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }

        let part = String(repeating: "a", count: 256)
        XCTAssertTrue(Browser.downloadFolders("ok/" + part + "/file.txt").isEmpty)
        XCTAssertNil(Browser.downloadDirectory(["ok", part], under: root))
        XCTAssertFalse(files.fileExists(atPath: root.appendingPathComponent("ok").path))
    }

    func testCollisionLength() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }

        let name = String(repeating: "a", count: 251) + ".pdf"
        try Data().write(to: root.appendingPathComponent(name))
        let result = Browser.free(name, in: root)
        XCTAssertLessThanOrEqual(result.lastPathComponent.utf16.count, 255)
        XCTAssertTrue(result.lastPathComponent.hasSuffix(" 2.pdf"))
    }
}
