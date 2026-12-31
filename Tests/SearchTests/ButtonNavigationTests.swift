import AppKit
import WebKit
import XCTest
@testable import Search

/// Two local names exercise cross-site navigation without contacting a remote site.
@MainActor
final class ButtonNavigationTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    private func click(_ markup: String, privateTab: Bool = false, opens: Bool = true,
                       checkMedia: Bool = false) async throws {
        _ = NSApplication.shared
        let server = try LocalPageServer([
            "/page": .init(type: "text/html", body: """
                <!doctype html><style>body{margin:0} #control{display:block;width:260px;height:100px}</style>
                <script>const next = 'http://localhost:' + location.port + '/opened'</script>
                \(markup)
                """),
            "/opened": .init(type: "text/html", body: "<title>Opened</title>")
        ])
        defer { server.stop() }
        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }
        let window = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 800, height: 500),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let opener = browser.benchOpen(server.url("/page"), shy: privateTab)
        browser.activeID = opener.id
        let host = try XCTUnwrap(window.contentView)
        host.addSubview(opener.web)
        opener.web.frame = host.bounds
        defer { opener.web.removeFromSuperview() }
        for _ in 0..<300 where opener.web.url != server.url("/page") || opener.web.isLoading {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(opener.web.url, server.url("/page"))
        XCTAssertTrue(PopUnders.on(for: opener.web.url))
        let count = browser.tabs.count
        if checkMedia { opener.stilled = true }
        XCTAssertTrue(PageHands.click(opener.web, at: [40, 40]))
        for _ in 0..<250 {
            if opens && browser.active?.web.url?.path == "/opened" && server.requests.contains("/opened") { break }
            if !opener.blockedPopups.isEmpty { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(opener.web.url, server.url("/page"))
        if checkMedia { XCTAssertTrue(opener.stilled, "Opening a tab must preserve the opener's media state") }
        if opens {
            XCTAssertTrue(opener.blockedPopups.isEmpty, "Blocked: \(opener.blockedPopups)")
            XCTAssertEqual(browser.tabs.count, count + 1)
            XCTAssertEqual(browser.active?.web.url?.path, "/opened")
            XCTAssertEqual(browser.active?.shy, privateTab)
            XCTAssertEqual(server.requests.filter { $0 == "/opened" }.count, 1)
        } else {
            XCTAssertFalse(opener.blockedPopups.isEmpty)
            XCTAssertEqual(browser.tabs.count, count)
        }
    }

    func testButtonOpensOneCrossSiteTab() async throws {
        try await click("""
            <button id="control" onclick="window.open(next); window.open(next)"><span>Open</span></button>
            """)
    }

    func testButtonCanWaitForAServerResponse() async throws {
        try await click("""
            <button id="control" onclick="fetch('/page').then(() => window.open(next))">Continue</button>
            """)
    }

    func testRoleButtonOpensPrivateTab() async throws {
        try await click(#"<div id="control" role="button" onclick="window.open(next)">Open</div>"#, privateTab: true)
    }

    func testLinkStyledAsButtonWithPlaceholderDestination() async throws {
        try await click(##"<a id="control" href="#" role="button" onclick="window.open(next); return false">Continue</a>"##)
        try await click(#"<a id="control" href="javascript:void(0)" onclick="window.open(next)">Continue</a>"#)
    }

    func testFormSubmitOpensItsDestination() async throws {
        try await click("""
            <form target="_blank"><input id="control" type="submit"></form>
            <script>document.forms[0].action = next</script>
            """)
    }

    func testDisabledControlAndUnrelatedLinkDoNotAuthorizeAnotherSite() async throws {
        try await click(#"<div id="control" role="button" aria-disabled="true" onclick="window.open(next)">Ad</div>"#, opens: false)
        try await click(#"<a id="control" href="/other" role="button" onclick="window.open(next); return false">Ad</a>"#, opens: false)
    }

    func testPageBackgroundCannotOpenAnotherSite() async throws {
        try await click(#"<div id="control" onclick="window.open(next)">Watch</div>"#, opens: false)
    }

    func testControlGrantBelongsToThePressedOriginAndEndsOnTheNextInput() {
        var gesture = PopupGesture()
        gesture.record(origin: "frame", kind: "input", pointer: true, control: true)
        XCTAssertTrue(gesture.pressedControl(in: "frame"))
        XCTAssertFalse(gesture.pressedControl(in: "page"))
        gesture.record(origin: "frame", kind: "input", pointer: true)
        XCTAssertFalse(gesture.pressedControl(in: "frame"))
    }

    func testNewTabLeavesSourceMediaPaused() async throws {
        try await click(#"<a id="control" href="/opened" target="_blank">Open</a>"#, checkMedia: true)
    }
}
