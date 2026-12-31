import SwiftUI

/// Settings › Spaces & Pins: the window's profile's spaces in the order the
/// swipe, ⌃1–⌃9 and the space menu follow, with rename, delete, arrows to
/// move each one, and a handle to carry it.
struct SpaceList: View {
    @ObservedObject var browser: Browser
    @State private var dragging: UUID?

    var body: some View {
        if !browser.spaces.isEmpty {
            VStack(spacing: 0) {
                ForEach(browser.spaces) { space in
                    SpaceRow(
                        space: space,
                        index: index(of: space),
                        count: browser.spaces.count,
                        canDelete: browser.canDeleteSpace(space.id),
                        dragging: $dragging,
                        move: { step in
                            withAnimation(Motion.settle) {
                                browser.moveSpace(space.id, to: index(of: space) + step)
                            }
                        },
                        rename: {
                            Ask.name("Rename Space", placeholder: space.name, initial: space.name, confirm: "Rename") {
                                browser.renameSpace(space.id, to: $0)
                            }
                        },
                        delete: {
                            Ask.sure("Delete “\(space.name)”?",
                                     detail: "Its tabs and pins close, and its history, cookies, sign-ins, and cache are erased from this Mac. Bookmarks stay.",
                                     confirm: "Delete") {
                                browser.deleteSpace(space.id)
                            }
                        }
                    )
                    .onDrop(of: [.text], delegate: SpaceOrderDrop(browser: browser, target: space.id,
                                                                  dragging: $dragging))
                }
            }
            .animation(Motion.settle, value: browser.spaces.map(\.id))
        }
    }

    private func index(of space: Space) -> Int {
        browser.spaces.firstIndex { $0.id == space.id } ?? 0
    }
}

/// One space in the list: its icon and name, rename and delete buttons, plus
/// arrows and a drag handle when there is more than one space.
private struct SpaceRow: View {
    let space: Space
    let index: Int
    let count: Int
    let canDelete: Bool
    @Binding var dragging: UUID?
    let move: (Int) -> Void
    let rename: () -> Void
    let delete: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 0) {
            Rule()
            HStack(spacing: 8) {
                Image(systemName: space.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(space.tint ?? Palette.muted)
                    .frame(width: 18)
                Text(space.name)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: 8)
                Door(icon: "pencil", help: "Rename \(space.name)", act: rename)
                    .accessibilityLabel("Rename \(space.name)")
                if canDelete {
                    Door(icon: "trash", help: "Delete \(space.name)", act: delete)
                        .accessibilityLabel("Delete \(space.name)")
                }
                if count > 1 {
                    OrderButtons(name: space.name, index: index, count: count, move: move)
                    handle
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
    }

    /// Carried up or down the list; the rows it passes make room as it comes.
    /// Two columns of three dots, as a grip handle: SF Symbols has no 2×3.
    private var handle: some View {
        HStack(spacing: 3) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(spacing: 2.5) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle()
                            .fill(hovering ? Palette.ink.opacity(0.75) : Palette.muted)
                            .frame(width: 2.5, height: 2.5)
                    }
                }
            }
        }
        .frame(width: 24, height: 24)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(hovering ? Palette.hover : .clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(Motion.quick, value: hovering)
        .help("Drag to reorder")
        .accessibilityLabel("Reorder \(space.name)")
        .onDrag {
            dragging = space.id
            return NSItemProvider(object: space.id.uuidString as NSString)
        } preview: {
            HStack(spacing: 8) {
                Image(systemName: space.symbol)
                    .foregroundStyle(space.tint ?? Palette.muted)
                Text(space.name)
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Palette.ground, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
        }
    }
}

/// A space carried over another takes its place as it comes, as a tab
/// carried over another row does.
private struct SpaceOrderDrop: DropDelegate {
    let browser: Browser
    let target: UUID
    @Binding var dragging: UUID?

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging != target,
              let to = browser.spaces.firstIndex(where: { $0.id == target }) else { return }
        withAnimation(Motion.settle) {
            browser.moveSpace(dragging, to: to)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: dragging == nil ? .forbidden : .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        withAnimation(Motion.quick) { dragging = nil }
        return true
    }
}
