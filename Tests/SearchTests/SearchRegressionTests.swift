import AppKit
import XCTest
@testable import Search

@MainActor
final class SearchRegressionTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testTemplateWhitespace() throws {
        let template = "  https://search.example/?q=%s  "
        XCTAssertTrue(Keyword.accepts(template))
        XCTAssertEqual(Engine.url(for: "apple", template: template)?.absoluteString, "https://search.example/?q=apple")
    }

    func testLiteralTemplateToken() throws {
        let template = "https://example.org/SEARCHWORDSGOHERE?q=%s"
        XCTAssertEqual(Engine.url(for: "a&b", template: template)?.absoluteString,
                       "https://example.org/SEARCHWORDSGOHERE?q=a%26b")
    }

    func testSearchUserInfo() throws {
        XCTAssertFalse(Engine.accepts("https://%s@search.example/"))
        XCTAssertFalse(Engine.accepts("https://user:pass@search.example/?q=%s"))
        XCTAssertNil(EngineSuggest.endpoint(for: .custom, custom: "https://%s@search.example/"))
        XCTAssertTrue(Engine.accepts("https://search.example/?q=%s"))
    }

    func testNestedTemplateScheme() throws {
        let template = "search.example/find?q=%s&return=https://site.example/"
        XCTAssertEqual(Engine.written(template), "https://" + template)
        XCTAssertEqual(Keyword.address(template), "https://" + template)
        XCTAssertFalse(Engine.accepts(Engine.written("ftp://search.example/?q=%s")))
    }

    func testDuplicateKeyword() throws {
        let template = "https://example.org/find?q=%s"
        let existing = Keyword(keyword: "  Find ", template: template)
        XCTAssertNotNil(Keyword.problem(word: "find", template: template, among: [existing]))
    }

    func testShortcutWhitespace() throws {
        let key = Keyword(keyword: "site", template: "https://example.org/")
        for typed in ["site", "  site  ", "SITE"] {
            XCTAssertEqual(Keyword.match(typed, in: [key]), key, typed)
        }
        for typed in ["site to do", "site\tto do", "site\u{a0}to do", "si"] {
            XCTAssertNil(Keyword.match(typed, in: [key]), "words after it, or a part of it, are no shortcut")
        }
    }

    func testEmbeddedPaths() throws {
        for words in ["open /Users/demo/file", "check https://internal.example/orders", "locate ~/notes", "find src/main.swift"] {
            XCTAssertFalse(EngineSuggest.sendable(words), words)
        }
        XCTAssertTrue(EngineSuggest.sendable("what is node.js"))
    }

    func testGroupedNumbers() throws {
        XCTAssertFalse(EngineSuggest.sendable("4111 1111 1111 1111"))
        XCTAssertFalse(EngineSuggest.sendable("my number 555 123 4567"))
        XCTAssertTrue(EngineSuggest.sendable("iphone 15 pro"))
    }

    func testPartialEmail() throws {
        XCTAssertFalse(EngineSuggest.sendable("applicant@school"))
        XCTAssertFalse(EngineSuggest.sendable("write to person@"))
        XCTAssertTrue(EngineSuggest.sendable("@weather"))
    }

    func testTabSeparatedData() throws {
        XCTAssertFalse(EngineSuggest.sendable("user\tsecret"))
        XCTAssertTrue(EngineSuggest.sendable("user guide"))
    }

    func testResponseQuery() throws {
        let data = Data(#"["previous", ["unrelated"]]"#.utf8)
        XCTAssertTrue(EngineSuggest.parse(data, asked: "current").isEmpty)
        XCTAssertEqual(EngineSuggest.parse(data, asked: " Previous "), ["unrelated"])
    }

    func testSuggestionControls() throws {
        let data = Data(#"["ask", ["bad\u0000value","bad\tvalue","good"]]"#.utf8)
        XCTAssertEqual(EngineSuggest.parse(data, asked: "ask"), ["good"])
    }

    func testOversizeSuggestions() throws {
        let json = #"["a",["answer"],""# + String(repeating: "x", count: 512 * 1024) + #""]"#
        XCTAssertTrue(EngineSuggest.parse(Data(json.utf8), asked: "a").isEmpty)
    }
}
