import AppKit
import XCTest
@testable import Search

/// The picture behind a blank tab (Settings › Appearance › Home background):
/// a copy is kept inside Search, one at a time, and removed with it.
@MainActor
final class HomePictureTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    private func makePNG(_ name: String, wide: Int = 2, high: Int = 2) throws -> URL {
        let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: wide, pixelsHigh: high,
                                                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                                isPlanar: false, colorSpaceName: .deviceRGB,
                                                bytesPerRow: 0, bitsPerPixel: 0))
        let data = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try data.write(to: file)
        return file
    }

    func testAPictureIsCopiedInsideSearchAndReadBack() throws {
        let kept = try XCTUnwrap(HomePicture.keep(try makePNG("wall-one.png")))
        XCTAssertTrue(kept.hasPrefix(HomePicture.folder.path), "the copy lives in Search's own folder")
        XCTAssertNotEqual(kept, FileManager.default.temporaryDirectory.appendingPathComponent("wall-one.png").path,
                          "the original is not the one drawn")
        XCTAssertTrue(FileManager.default.fileExists(atPath: kept))
        XCTAssertNotNil(HomePicture.image(kept), "the kept copy is the picture drawn")

        HomePicture.forget(kept)
        XCTAssertFalse(FileManager.default.fileExists(atPath: kept))
        XCTAssertNil(HomePicture.image(kept))
    }

    func testOnePictureIsKeptAtATime() throws {
        let first = try XCTUnwrap(HomePicture.keep(try makePNG("wall-two.jpg")))
        let second = try XCTUnwrap(HomePicture.keep(try makePNG("wall-three.png")))
        XCTAssertNotEqual(first, second, "a picture of another kind is kept under its own name")
        let files = try FileManager.default.contentsOfDirectory(at: HomePicture.folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("home.") }
        XCTAssertEqual(files.count, 1, "only the picture chosen last is kept")
        XCTAssertTrue(FileManager.default.fileExists(atPath: second))
    }

    func testOnlySearchsOwnCopiesAreRemoved() throws {
        let elsewhere = try makePNG("wall-elsewhere.png")
        HomePicture.forget(elsewhere.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: elsewhere.path), "a picture of yours is never taken away")
    }

    /// The setting is a line of its own, and no line is off.
    func testTheSettingIsAFileOfItsOwnAndOffUntilChosen() {
        let prefs = Shared.prefs
        XCTAssertNil(prefs.homePicture, "nothing is drawn until a picture is chosen")
        prefs.homePicture = "/tmp/nowhere.png"
        XCTAssertEqual(Store.settings.string(forKey: "home.picture"), "/tmp/nowhere.png")
        prefs.homePicture = nil
        XCTAssertNil(Store.settings.string(forKey: "home.picture"), "removed leaves no line")
    }
}
