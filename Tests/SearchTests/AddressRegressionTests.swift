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

    func testPastedSpaces() throws {
        XCTAssertEqual(Address.url(from: "https://example.org/June 1?q=two words")?.absoluteString,
                       "https://example.org/June%201?q=two%20words")
        XCTAssertNil(Address.url(from: "https://example.org and words"))
        XCTAssertNil(Address.url(from: "look up a word"))
    }

    func testMultipleAddresses() throws {
        XCTAssertNil(Address.url(from: "https://one.example/page\nhttps://two.example/"))
        XCTAssertNil(Address.url(from: "https://one.example/abc\tdef"))
        XCTAssertNotNil(Address.url(from: "\n https://one.example/ \n"))
    }

    func testRootDot() throws {
        XCTAssertEqual(Address.url(from: "example.org./news")?.absoluteString, "https://example.org./news")
        XCTAssertEqual(Address.url(from: "router.local.:8080/")?.scheme, "http")
        XCTAssertNil(Address.url(from: "example.org.."))
    }

    func testIPv4LocalRanges() throws {
        for input in ["127.0.0.2:9090", "169.254.8.12/"] {
            XCTAssertEqual(Address.url(from: input)?.scheme, "http")
        }
        XCTAssertEqual(Address.url(from: "169.255.8.12")?.scheme, "https")
    }

    func testIPV6Literal() throws {
        XCTAssertEqual(Address.url(from: "[fd00::2]:8080/home")?.absoluteString, "http://[fd00::2]:8080/home")
        XCTAssertEqual(Address.url(from: "[2001:db8::123]/news")?.scheme, "https")
        XCTAssertEqual(Address.url(from: "[::1]:3000")?.scheme, "http")
        XCTAssertNil(Address.url(from: "[not-a-host]"))
    }

    func testTabPort() throws {
        XCTAssertEqual(Address.pretty(try XCTUnwrap(URL(string: "http://localhost:5173/a"))), "localhost:5173/a")
        XCTAssertEqual(Address.pretty(try XCTUnwrap(URL(string: "https://www.example.com:443/"))), "example.com")
    }

    func testCredentialDisplay() throws {
        let url = try XCTUnwrap(URL(string: "https://name:private@example.org/news"))
        let editable = Address.editable(url)
        XCTAssertFalse(editable.contains("private"))
        XCTAssertFalse(Address.displayed(url).contains("private"))
        XCTAssertEqual(Address.copied(editable, selection: NSRange(location: 0, length: editable.utf16.count), from: url),
                       "https://example.org/news")
    }

    func testCleanCredentials() throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        CleanLink.copy(try XCTUnwrap(URL(string: "https://user:pass@example.org/x?q=a&utm_source=x")), to: board)
        XCTAssertEqual(board.string(forType: .string), "https://example.org/x?q=a")
    }

    func testPasteboardRace() throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let previous = board.changeCount
        board.clearContents()
        board.setString("a note with spaces", forType: .string)
        CleanLink.rewrite(board, since: previous)
        XCTAssertEqual(board.string(forType: .string), "a note with spaces")
    }

    func testShareRootDot() throws {
        let url = try XCTUnwrap(URL(string: "https://youtu.be./clip?si=token&t=15"))
        XCTAssertEqual(CleanLink.clean(url).absoluteString, "https://youtu.be./clip?t=15")
    }

    func testSignedLink() throws {
        let url = try XCTUnwrap(URL(string: "https://files.example.org/file?utm_source=share&hmac=123"))
        XCTAssertEqual(CleanLink.clean(url), url)
    }
}
