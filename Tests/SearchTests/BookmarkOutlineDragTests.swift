import XCTest
@testable import Search

@MainActor
final class BookmarkOutlineDragTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    private func makeStore(_ roots: [Bookmark]) throws -> Bookmarks {
        let name = "drag-test-\(UUID().uuidString).json"
        let url = Store.folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: Store.folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(roots).write(to: url)
        return Bookmarks(file: name)
    }

    private func makeBookmarks() throws -> (Bookmarks, Bookmark, Bookmark, Bookmark, Bookmark) {
        let leaf = Bookmark.site("Leaf", URL(string: "https://example.com/leaf")!)
        let top = Bookmark.site("Top", URL(string: "https://example.com/top")!)
        let inner = Bookmark(title: "Inner", url: nil, children: [leaf])
        let outer = Bookmark(title: "Outer", url: nil, children: [inner])
        let store = try makeStore([outer, top])
        return (store, outer, inner, leaf, top)
    }

    func testDropTargetStepsOutOfNestedFoldersOnLeftDrag() throws {
        let (store, outer, inner, leaf, _) = try makeBookmarks()
        var shown: [BookmarkOutline.Shown] = []
        BookmarkOutline.lines(store.roots, expanded: [outer.id, inner.id], into: &shown)
        guard let leafLine = shown.first(where: { $0.node.id == leaf.id }) else {
            return XCTFail("expected leaf line")
        }
        XCTAssertEqual(leafLine.depth, 2)

        // Staying right of depth 2's indent keeps the drop inside Inner.
        let stayInInner = BookmarkOutline.dropTarget(for: leafLine, zone: .after, x: 56)
        XCTAssertEqual(stayInInner, .init(parent: inner.id, index: 1, depth: 2))

        // Sliding left into depth 1 steps out to Outer right after Inner.
        let intoOuter = BookmarkOutline.dropTarget(for: leafLine, zone: .after, x: 32)
        XCTAssertEqual(intoOuter, .init(parent: outer.id, index: 1, depth: 1))

        // Sliding left into depth 0 steps out to the top level right after Outer.
        let toRoot = BookmarkOutline.dropTarget(for: leafLine, zone: .after, x: 14)
        XCTAssertEqual(toRoot, .init(parent: nil, index: 1, depth: 0))
    }

    func testDropTargetSupportsEmptyOpenFolderAndOutdent() throws {
        let outer = Bookmark(title: "Outer", url: nil, children: [])
        let store = try makeStore([outer])
        var shown: [BookmarkOutline.Shown] = []
        BookmarkOutline.lines(store.roots, expanded: [outer.id], into: &shown)
        guard let emptyLine = shown.first(where: { $0.empty }) else {
            return XCTFail("expected empty line")
        }

        let inside = BookmarkOutline.dropTarget(for: emptyLine, zone: .after, x: 40)
        XCTAssertEqual(inside, .init(parent: outer.id, index: nil, depth: 1))

        let out = BookmarkOutline.dropTarget(for: emptyLine, zone: .after, x: 12)
        XCTAssertEqual(out, .init(parent: nil, index: 1, depth: 0))
    }

    func testMoveBookmarksAndFoldersInAndOutAndBlockCycles() throws {
        let (store, outer, inner, leaf, top) = try makeBookmarks()

        // Bookmark into folder.
        store.move(top.id, into: outer.id)
        XCTAssertEqual(store.roots.map(\.id), [outer.id])
        XCTAssertEqual(store.roots[0].children?.map(\.id), [inner.id, top.id])

        // Bookmark out of nested folder to top level.
        store.move(leaf.id, into: nil, at: 1)
        XCTAssertEqual(store.roots.map(\.id), [outer.id, leaf.id])
        XCTAssertTrue(store.roots[0].children?[0].children?.isEmpty == true)

        // Folder out of folder to top level.
        store.move(inner.id, into: nil, at: 0)
        XCTAssertEqual(store.roots.map(\.id), [inner.id, outer.id, leaf.id])

        // Folder into another folder.
        store.move(outer.id, into: inner.id)
        XCTAssertEqual(store.roots.map(\.id), [inner.id, leaf.id])
        XCTAssertEqual(store.roots[0].children?.map(\.id), [outer.id])

        // Refuses dropping a folder into its own descendant.
        store.move(inner.id, into: outer.id)
        XCTAssertEqual(store.roots.map(\.id), [inner.id, leaf.id])
        XCTAssertEqual(store.roots[0].children?.map(\.id), [outer.id])
    }

    func testDragAndDropOnlyEnabledInBookmarkManager() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Search/Bookmarks.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(source.contains("BookmarkOutline(bookmarks: bookmarks, expanded: $expanded, browser: browser, commandClickInNewTab: true)"))
        XCTAssertTrue(source.contains("BookmarkOutline(bookmarks: bookmarks, expanded: $expanded, shown: shown, browser: browser, editable: true)"))
        XCTAssertTrue(source.contains("RowDrag(enabled: editable && editing != node.id)"))
        XCTAssertTrue(source.contains("ConditionalLanding(\n            enabled: editable,"))
    }
}
