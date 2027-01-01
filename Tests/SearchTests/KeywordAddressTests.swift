import XCTest
@testable import Search

/// A site shortcut: a word of your own typed on its own that opens a site.
/// Its address written without https:// is taken as https (#1654).
final class KeywordAddressTests: XCTestCase {
    func testAnAddressWithoutItsSchemeIsTakenAsHTTPS() {
        XCTAssertEqual(Keyword.address("github.com"), "https://github.com")
        XCTAssertNil(Keyword.problem(word: "gh", template: "github.com", among: []))
    }

    func testAnAddressWithASchemeIsLeftAsItIs() {
        XCTAssertEqual(Keyword.address(" http://example.com/ "), "http://example.com/")
        XCTAssertEqual(Keyword.address(""), "")
    }

    func testTheWordAloneOpensTheSite() throws {
        let gh = Keyword(keyword: "gh", template: "https://github.com")
        XCTAssertEqual(gh.name, "github.com")
        let match = try XCTUnwrap(Keyword.match("gh", in: [gh]))
        XCTAssertEqual(match.url?.absoluteString, "https://github.com")
        XCTAssertEqual(Keyword.match("  GH ", in: [gh])?.id, gh.id, "in any case, with room round it")
        XCTAssertNil(Keyword.match("gh issues", in: [gh]), "words after it are a search, not the shortcut")
        XCTAssertNil(Keyword.match("g", in: [gh]))
    }

    /// A template an older search shortcut saved, with "%s" where its words
    /// went, still opens its site: the mark is taken out of the address.
    func testASearchTemplateStillOpensItsSite() throws {
        let yt = Keyword(keyword: "yt", template: "https://www.youtube.com/results?search_query=%s")
        XCTAssertEqual(yt.name, "youtube.com")
        XCTAssertEqual(try XCTUnwrap(Keyword.match("yt", in: [yt])).url?.absoluteString,
                       "https://www.youtube.com/results?search_query=")
    }

    func testRefusedUnlessItIsASiteToOpen() {
        XCTAssertNotNil(Keyword.problem(word: "", template: "https://github.com", among: []))
        XCTAssertNotNil(Keyword.problem(word: "g h", template: "https://github.com", among: []))
        XCTAssertNotNil(Keyword.problem(word: "gh", template: "", among: []))
        XCTAssertNotNil(Keyword.problem(word: "gh", template: "javascript:alert(1)", among: []))
        XCTAssertNotNil(Keyword.problem(word: "gh", template: "ftp://example.com/", among: []))
    }
}
