import AppKit
import XCTest
@testable import Search

@MainActor
final class ImportRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testHostlessBookmark() throws {
        let input = #"<DL><DT><A href="https:/missing">Broken</A></DL>"#
        XCTAssertTrue(BookmarksFile.parse(input).isEmpty)
    }

    func testAttributeName() throws {
        let input = #"<DL><DT><A data-href="https://wrong.example/" title=" href=elsewhere " HREF="https://ok.example/">Test</A></DL>"#
        XCTAssertEqual(BookmarksFile.parse(input).first?.url, "https://ok.example/")
    }

    func testQuotedDelimiter() throws {
        let input = #"<DL><DT><A title="A > B" href="https://ok.example/">Title</A></DL>"#
        XCTAssertEqual(BookmarksFile.parse(input).first?.title, "Title")
    }

    func testComment() throws {
        let input = #"<DL><DT><!-- <A href="https://hidden.example/">Hidden</A> --><A href="https://shown.example/">Shown</A></DL>"#
        XCTAssertEqual(BookmarksFile.parse(input).map(\.title), ["Shown"])
    }

    func testUppercaseHex() throws {
        let input = #"<DL><DT><A href="https://ok.example/">caf&#XE9;</A></DL>"#
        XCTAssertEqual(BookmarksFile.parse(input).first?.title, "café")
    }

    func testLiteralReference() throws {
        let input = #"<DL><A href="https://ok.example/">&#38;amp;</A></DL>"#
        XCTAssertEqual(BookmarksFile.parse(input).first?.title, "&amp;")
        let node = Bookmark(title: "Example &#42;", url: "https://example.org/", children: nil)
        XCTAssertEqual(BookmarksFile.parse(BookmarksFile.html([node])).first?.title, node.title)
    }

    func testBookmarkExportCredentials() throws {
        let node = Bookmark(title: "Example", url: "https://me:secret@example.org/", children: nil)
        let html = BookmarksFile.html([node])
        XCTAssertFalse(html.contains("secret"))
        XCTAssertEqual(BookmarksFile.parse(html).first?.url, "https://example.org/")
    }

    func testProfileSeparators() throws {
        let profile = Profile(id: UUID(), name: "Work/A:B", home: UUID())
        XCTAssertEqual(Browser.bookmarksFileName(profile, several: true), "Search Bookmarks (Work-A-B).html")
    }

    func testMixedRows() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let data = Data(#"{"metadata":{"data_type":"history"},"history":[null,{"url":"https://ok.example/"}]}"#.utf8)
        try data.write(to: file)
        let places = try ImportFile.read(file).places
        XCTAssertEqual(places.count, 1)
    }

    func testSafariScheme() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let data = Data(#"{"metadata":{"data_type":"history"},"history":[{"url":"HTTPS://ok.example/"},{"url":"https:/missing"}]}"#.utf8)
        try data.write(to: file)
        let places = try ImportFile.read(file).places
        XCTAssertEqual(places.compactMap { $0.url.host() }, ["ok.example"])
        XCTAssertEqual(places.count, 1)
    }

    func testSafariCredentials() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let data = Data(#"{"metadata":{"data_type":"history"},"history":[{"url":"https://user:secret@ok.example/"}]}"#.utf8)
        try data.write(to: file)
        let places = try ImportFile.read(file).places
        XCTAssertEqual(places.first?.url.absoluteString, "https://ok.example/")
    }

    func testNumericText() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let data = Data(#"{"metadata":{"data_type":"history"},"history":[{"url":"https://ok.example/","time_usec":"1700000000000000","visits_count":"12"}]}"#.utf8)
        try data.write(to: file)
        let places = try ImportFile.read(file).places
        XCTAssertEqual(places.first?.last.timeIntervalSince1970, 1700000000)
        XCTAssertEqual(places.first?.count, 12)
    }

    func testFolderSuffix() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).zip", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let html = #"<DL><A href="https://ok.example/">Page</A></DL>"#
        try Data(html.utf8).write(to: folder.appendingPathComponent("bookmarks.html"))
        XCTAssertEqual(try ImportFile.read(folder).bookmarks.first?.title, "Page")
    }

    func testCallbackHost() throws {
        XCTAssertEqual(Vault.host(of: "example.org/login?to=https://other.example/home"), "example.org")
        XCTAssertEqual(Vault.host(of: "android://app.example"), "")
    }
}
