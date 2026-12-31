import XCTest
@testable import Search

final class DownloadFoldersTests: XCTestCase {
    func testFileNamesStayVisibleAndKeepTheirTrueExtension() {
        XCTAssertEqual(Browser.fileName("../.profile"), "download.profile")
        XCTAssertEqual(Browser.fileName("photo\u{202E}gpj.app"), "photogpj.app")
        XCTAssertEqual(Browser.fileName("report\n:copy.txt "), "report_copy.txt")
        XCTAssertEqual(Browser.fileName(".."), "download")
        XCTAssertEqual(Browser.fileName("旅行 2026.pdf"), "旅行 2026.pdf")
        XCTAssertEqual(Browser.downloadFolders(".hidden/a.jpg"), [])
        XCTAssertEqual(Browser.downloadFolders("foo\0bar/a.jpg"), [])
    }

    func testSubfoldersDoNotFollowLinksAndDanglingLinksAreTaken() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        let downloads = try XCTUnwrap(Browser.downloadDirectory(["Downloads"], under: root))
        try files.createSymbolicLink(at: downloads.appendingPathComponent("alias"), withDestinationURL: root)
        XCTAssertNil(Browser.downloadDirectory(["alias", "outside"], under: downloads))
        XCTAssertFalse(files.fileExists(atPath: root.appendingPathComponent("outside").path))
        XCTAssertNotNil(Browser.downloadDirectory(["Photos", "2026"], under: downloads))
        try files.createSymbolicLink(at: downloads.appendingPathComponent("x.pdf"),
                                     withDestinationURL: root.appendingPathComponent("missing"))
        XCTAssertEqual(Browser.free("x.pdf", in: downloads).lastPathComponent, "x 2.pdf")
    }

    func testFolders() {
        XCTAssertEqual(Browser.downloadFolders("a.jpg"), [])
        XCTAssertEqual(Browser.downloadFolders("photos/2026/a.jpg"), ["photos", "2026"])
        XCTAssertEqual(Browser.downloadFolders("/etc/a.jpg"), [])
        XCTAssertEqual(Browser.downloadFolders("../a.jpg"), [])
        XCTAssertEqual(Browser.downloadFolders("x/../../a.jpg"), [])
        XCTAssertEqual(Browser.downloadFolders("x//a.jpg"), [])
        XCTAssertEqual(Browser.downloadFolders("~/a.jpg"), [])
        XCTAssertEqual(Browser.downloadFolders("./a.jpg"), [])
    }

    /// A folder Search can't write to is found out before WebKit fails on
    /// it with "Cannot create file" (#1291), and nothing is left behind.
    func testCanWrite() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("can-write-\(UUID().uuidString)")
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.appendingPathComponent("locked").path)
            try? FileManager.default.removeItem(at: root)
        }
        let open = root.appendingPathComponent("open")
        XCTAssertTrue(Browser.canWrite(in: open), "a missing folder is made")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: open.path), [])
        let locked = root.appendingPathComponent("locked")
        try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked.path)
        XCTAssertFalse(Browser.canWrite(in: locked))
        XCTAssertFalse(Browser.canWrite(in: URL(fileURLWithPath: "/System/search-can-write")))
    }
}
