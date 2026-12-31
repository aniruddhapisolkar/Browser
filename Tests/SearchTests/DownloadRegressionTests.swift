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

    func testReplaceNonfile() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }

        let link = root.appendingPathComponent("link")
        let folder = root.appendingPathComponent("data", isDirectory: true)
        try files.createSymbolicLink(at: link, withDestinationURL: root.appendingPathComponent("missing"))
        try files.createDirectory(at: folder, withIntermediateDirectories: false)
        for item in [link, folder] {
            let target = Browser.clearing(item) { _ in XCTFail("Only a regular file may be removed") }
            XCTAssertNotEqual(target.lastPathComponent, item.lastPathComponent)
        }
    }

    func testInvisibleName() throws {
        XCTAssertEqual(Browser.fileName("\u{200B}.hidden"), "download.hidden")
        XCTAssertEqual(Browser.fileName("report.pdf\u{FEFF}.app"), "report.pdf.app")
        XCTAssertEqual(Browser.fileName("team👩‍💻.png"), "team👩‍💻.png")
    }

    func testReplacedDownload() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }

        let path = root.appendingPathComponent("file")
        let keep = Keep(name: "file", from: "", path: path.path, date: Date())
        try files.createDirectory(at: path, withIntermediateDirectories: false)
        XCTAssertFalse(keep.stillThere)
        try files.removeItem(at: path)
        try files.createSymbolicLink(at: path, withDestinationURL: root)
        XCTAssertNil(keep.dragged)
    }

    func testDeletedProfile() throws {
        let id = UUID()
        let old = Loot.of(id)
        let file = Store.file("downloads-" + id.uuidString + ".json")
        defer { Disk.remove(file) }
        Loot.forget(profile: id)
        old.add(Keep(name: "late", from: "", path: "/tmp/late", date: Date()))
        Disk.drain()
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testRestoredDuplicates() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        let file = root.appendingPathComponent("downloads.json")
        defer { Disk.drain() }

        let now = Keep(name: "new", from: "", path: "/tmp/item", date: Date())
        let old = Keep(name: "old", from: "", path: now.path, date: .distantPast)
        try JSONEncoder().encode([now, old]).write(to: file)
        XCTAssertEqual(Loot(file: file).kept, [now])
    }

    func testRestoredLimit() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        let file = root.appendingPathComponent("downloads.json")
        defer { Disk.drain() }

        let rows = (0..<60).map { Keep(name: "file", from: "", path: "/tmp/\($0)", date: Date()) }
        try JSONEncoder().encode(rows).write(to: file)
        XCTAssertEqual(Loot(file: file).kept.count, 50)
    }

    func testOldAddress() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        let file = root.appendingPathComponent("downloads.json")
        defer { Disk.drain() }

        let rows = ["https://u:p@example.org/x", "data:text/plain,test", "https:/invalid"].enumerated().map {
            Keep(name: "file", from: "", path: "/tmp/" + String($0.offset), date: Date(), address: $0.element)
        }
        try JSONEncoder().encode(rows).write(to: file)
        XCTAssertEqual(Loot(file: file).kept.compactMap { $0.address }, ["https://example.org/x"])
        Disk.drain()
        XCTAssertFalse(try String(contentsOf: file, encoding: .utf8).contains("u:p"))
    }

    func testArcHost() throws {
        XCTAssertNil(Arc.page("https:/missing"))
        XCTAssertEqual(Arc.page("HTTPS://example.org/path")?.host(), "example.org")
    }

    func testUnknownVersion() throws {
        let bundle = SpacesExport.Bundle(version: SpacesExport.version + 1, profiles: [])
        XCTAssertNil(SpacesExport.bundle(SpacesExport.json(bundle)))
    }

    func testLostGroup() throws {
        var space = SpacesExport.Space(name: "Work")

        space.tabs = [.init(title: "A", url: "https://example.org/", group: "missing")]
        let bundle = SpacesExport.Bundle(profiles: [.init(name: "P", spaces: [space])])
        XCTAssertTrue(SpacesExport.html(bundle).contains("https://example.org/"))
    }

    func testRepeatedGroup() throws {
        var space = SpacesExport.Space(name: "Work")

        space.tabs = [.init(title: "A", url: "https://example.org/", group: "g")]
        space.groups = [.init(id: "g", name: "One"), .init(id: "g", name: "Two")]
        let bundle = SpacesExport.Bundle(profiles: [.init(name: "P", spaces: [space])])
        XCTAssertEqual(SpacesExport.html(bundle).components(separatedBy: "https://example.org/").count, 2)
    }

    func testSpaceCredentials() throws {
        let tab = Session.Entry(url: "https://u:pass@example.org/", title: "Example")
        let source = Space(id: UUID(), name: "Work", colour: 0)
        let space = SpacesExport.gather(source, rows: [.init(tabs: [tab], active: 0)])
        XCTAssertEqual(space.tabs.first?.url, "https://example.org/")
    }
}
