import SwiftUI
import AppKit

/// A picture behind a blank tab (Settings › Appearance › Home background).
/// Only a picture: the colour and gradient walls that came before it are not
/// offered. A copy is kept inside Search, so moving or deleting the original
/// never leaves a new tab bare.
enum HomePicture {
    /// Where the kept copy lives. One at a time.
    static var folder: URL { Store.folder.appendingPathComponent("Theme", isDirectory: true) }

    /// Copies a picture into the folder and returns where it went. Nil when
    /// it can't be copied; the caller then keeps what it had.
    static func keep(_ source: URL) -> String? {
        let files = FileManager.default
        // The kept copy chosen again: removing the old one would delete it.
        if source.standardizedFileURL.path.hasPrefix(folder.standardizedFileURL.path) { return source.path }
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            let target = folder.appendingPathComponent("home." + (source.pathExtension.isEmpty ? "img" : source.pathExtension))
            for old in (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            where old.lastPathComponent.hasPrefix("home.") { try? files.removeItem(at: old) }
            try files.copyItem(at: source, to: target)
            return target.path
        } catch {
            return nil
        }
    }

    /// Drops the kept copy, if any. Only one of Search's own.
    static func forget(_ path: String?) {
        guard let path, path.hasPrefix(folder.path) else { return }
        try? FileManager.default.removeItem(atPath: path)
    }

    /// Asks for a picture; nil when cancelled or not copied.
    @MainActor
    static func choose() -> String? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Choose"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return keep(url)
    }

    /// The picture, or nil where there is none to read. Kept once it is
    /// decoded: the body runs on every resize, and a new pick is copied to
    /// the same name, so the file's date is part of the key.
    @MainActor private static var decoded: (key: String, image: NSImage)?

    @MainActor
    static func image(_ path: String?) -> NSImage? {
        guard let path, !path.isEmpty,
              let date = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
        else { return nil }
        let key = path + "@\(date.timeIntervalSince1970)"
        if let decoded, decoded.key == key { return decoded.image }
        guard let image = NSImage(contentsOfFile: path) else { return nil }
        decoded = (key, image)
        return image
    }
}

/// The picture filled into the page's card, cropped to it as a desktopping
/// does, and never in the way of a click: the field and the sites go over it.
struct HomePictureView: View {
    let path: String?

    var body: some View {
        if let image = HomePicture.image(path) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fill)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .center)
                .clipped()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
