import AppKit
import SwiftUI

/// Settings › Keyboard & Mouse › Shortcuts: every menu command with its key, a card to a menu,
/// narrowed by name or key. Click a key and press the new one; right-click
/// to clear it or put the default back.
struct ShortcutsPage: View {
    @ObservedObject var browser: Browser
    @ObservedObject var store: ShortcutStore
    @ObservedObject var prefs: Preferences

    @State private var hunt = ""
    @FocusState private var hunting: Bool

    private var searching: Bool { !hunt.trimmingCharacters(in: .whitespaces).isEmpty }

    /// By name, or by key as the menus write it: "tab" and "⌘T" both find New Tab.
    private func shown(_ command: Command) -> Bool {
        if command.section == .spaces, !prefs.usesSpaces { return false }
        if Command.dusk.contains(command.id), !browser.prefs.darkensPages { return false }
        if Command.archive.contains(command.id), prefs.tabLife == .never { return false }
        if Command.capture.contains(command.id), !prefs.capturesPages { return false }
        if Command.styles.contains(command.id), !prefs.sitesStyles { return false }
        if ["history.show", "history.downloads", Command.downloadsPanel, "history.clearData", "history.clear"].contains(command.id) { return false }
        return command.found(by: hunt, key: store.key(for: command.id))
    }

    /// The keys that pick a tab by its place: not a menu command, and not
    /// yours to move one by one, but listed so they can be found, with the
    /// switch that hands ⌘1–⌘9 to the spaces.
    private var numbersShown: Bool {
        let words = hunt.trimmingCharacters(in: .whitespaces)
        guard !words.isEmpty else { return true }
        let key = words.replacingOccurrences(of: " ", with: "")
        return "Tab 1 to 9".localizedCaseInsensitiveContains(words) || "numbers".localizedCaseInsensitiveContains(words)
            || KeyCombo.tabNumbers.localizedCaseInsensitiveContains(key)
            || (1...9).contains { KeyCombo.tabNumber($0).display.localizedCaseInsensitiveContains(key) }
    }

    private var numbersNote: String { "The ninth is the last." }

    func singleKeys(matching query: String) -> [ModernKeys.Binding] {
        guard prefs.singleKeyNavigation else { return [] }
        let available = ModernKeys.availableKeys(in: browser)
        let words = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return ModernKeys.bindings.filter { binding in
            guard binding.keys.contains(where: { available.contains($0.lowercased()) }) else { return false }
            return words.isEmpty || binding.title.localizedCaseInsensitiveContains(words)
                || binding.keys.contains { $0.localizedCaseInsensitiveContains(words) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Hunt(text: $hunt, prompt: "Search commands or keys", focus: $hunting)
                .padding(.bottom, 4)
            let singleKeys = singleKeys(matching: hunt)
            if !singleKeys.isEmpty {
                let tabKey = store.key(for: "file.newTab")?.display ?? "None"
                let windowKey = store.key(for: "file.newWindow")?.display ?? "None"
                ShortcutCategory(
                    title: "Added single-key shortcuts",
                    count: singleKeys.count,
                    note: "Press Space or / to search in a new tab. New Tab (\(tabKey)) and New Window (\(windowKey)) are menu shortcuts.",
                    store: store,
                    forceOpen: searching
                ) {
                    ForEach(Array(singleKeys.enumerated()), id: \.element.keys) { index, binding in
                        if index > 0 { Rule() }
                        Line(binding.title) {
                            FixedKey(text: binding.keys.joined(separator: " or "))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            let found = Command.all.filter(shown)
            let numbers = numbersShown
            if found.isEmpty, !numbers, singleKeys.isEmpty { Nothing("No command called that, or on that key") }
            ForEach(Command.Section.allCases, id: \.self) { section in
                let commands = found.filter { $0.section == section }
                let numbered = section == .tabs && numbers
                if !commands.isEmpty || numbered {
                    ShortcutCategory(
                        title: section.rawValue,
                        count: commands.count + (numbered ? 1 : 0),
                        store: store,
                        forceOpen: searching
                    ) {
                        ForEach(Array(commands.enumerated()), id: \.element.id) { index, command in
                            if index > 0 { Rule() }
                            Line(command.title) {
                                KeyBox(browser: browser, store: store, id: command.id)
                            }
                            .contextMenu {
                                Button("Clear Shortcut") { store.clear(command.id) }
                                    .disabled(store.key(for: command.id) == nil)
                                Button("Reset to Default") { store.reset(command.id) }
                                    .disabled(!store.isChanged(command.id))
                            }
                        }
                        if numbered {
                            if !commands.isEmpty { Rule() }
                            Line("Tab 1 to 9", numbersNote) {
                                FixedKey(text: KeyCombo.tabNumbers)
                            }
                        }
                    }
                }
            }
            if #available(macOS 15.4, *) { extensionCommands }
            if store.anyChanged || prefs.peekClick != .shift, hunt.isEmpty {
                Pill("Reset All to Defaults") {
                    store.resetAll()
                    prefs.peekClick = .shift
                }
                .padding(.top, 4)
            }
        }
    }
}

extension ShortcutsPage {
    /// The commands extensions bring, with the keys their manifests ask for
    /// unless you gave them others (#189).
    @available(macOS 15.4, *)
    @ViewBuilder private var extensionCommands: some View {
        let words = hunt.trimmingCharacters(in: .whitespaces)
        let commands = store.extensionCommands().filter { item in
            words.isEmpty || item.command.title.localizedCaseInsensitiveContains(words)
                || item.extensionName.localizedCaseInsensitiveContains(words)
                || (store.key(for: item.id)?.display ?? "").localizedCaseInsensitiveContains(words.replacingOccurrences(of: " ", with: ""))
        }
        if !commands.isEmpty {
            ShortcutCategory(
                title: "Extensions",
                count: commands.count,
                store: store,
                forceOpen: searching
            ) {
                ForEach(Array(commands.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Rule() }
                    Line(item.command.title, item.extensionName) {
                        KeyBox(browser: browser, store: store, id: item.id)
                    }
                    .contextMenu {
                        Button("Clear Shortcut") { store.clear(item.id) }
                            .disabled(store.key(for: item.id) == nil)
                        Button("Reset to Default") { store.reset(item.id) }
                            .disabled(!store.isChanged(item.id))
                    }
                }
            }
        }
    }
}

/// Collapsible shortcut category card: expands while the mouse hovers over
/// it (or while searching / actively recording a shortcut inside it), and
/// collapses when the pointer leaves.
private struct ShortcutCategory<Content: View>: View {
    let title: String
    let count: Int
    var note: String? = nil
    @ObservedObject var store: ShortcutStore
    var forceOpen = false
    @ViewBuilder let content: () -> Content

    @State private var hovering = false
    @State private var holdOpen = false

    private var expanded: Bool { forceOpen || hovering || holdOpen }

    var body: some View {
        Card {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                        .frame(width: 12)
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Spacer(minLength: 8)
                    Text("\(count)")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(Palette.muted)
                        .padding(.horizontal, 7)
                        .frame(height: 18)
                        .background(Palette.wash, in: Capsule())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .contentShape(Rectangle())

                if expanded {
                    Rule()
                    if let note {
                        Text(note)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Palette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                        Rule()
                    }
                    content()
                }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { over in
            hovering = over
            if !over && !store.recording {
                holdOpen = false
            }
        }
        .onChange(of: store.recording) { _, recording in
            if recording && hovering {
                holdOpen = true
            } else if !recording {
                holdOpen = false
            }
        }
        .animation(Motion.quick, value: expanded)
    }
}

/// Keys that are listed but not moved here, drawn as a KeyBox at rest.
private struct FixedKey: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(Palette.muted)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(minWidth: 64, minHeight: 24)
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Palette.hairline, lineWidth: 1)
            )
    }
}

/// The key a command is on. Click it and press another: that key moves
/// here, from whichever command had it. Esc stops without changing it,
/// ⌫ takes it off.
private struct KeyBox: View {
    let browser: Browser
    @ObservedObject var store: ShortcutStore
    /// A menu command's id, or an extension command's ("ext:…").
    let id: String

    @State private var listening = false
    @State private var monitor: Any?
    @State private var note: String?
    @State private var hovering = false
    /// A key another command has, pressed once: pressed again, it moves here.
    @State private var taking: KeyCombo?

    var body: some View {
        Button(action: listen) {
            Text(label)
                .font(.system(size: 12, weight: store.isChanged(id) ? .semibold : .regular))
                .foregroundStyle(listening || store.key(for: id) != nil ? Palette.ink : Palette.muted)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(minWidth: 64, minHeight: 24)
                .background(listening ? Palette.hover : (hovering ? Palette.hover : Palette.ground),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(listening ? Palette.ink.opacity(0.4) : Palette.hairline, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // What the Shortcuts group's line under its title used to say.
        .help("Click, then press the new shortcut")
        .onHover { hovering = $0 }
        .onDisappear(perform: stop)
    }

    private var label: String {
        if let taking, let other = store.owner(of: taking, except: id) {
            return "Used by \(other.title) — press again"
        }
        if let note { return note }
        if listening { return "Type a shortcut" }
        return store.key(for: id)?.display ?? "None"
    }

    private func listen() {
        guard !listening else { return stop() }
        listening = true
        note = nil
        taking = nil
        store.recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            take(event)
            return nil
        }
    }

    private func take(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if event.keyCode == 53, flags.isEmpty { return stop() }
        if [51, 117].contains(event.keyCode), flags.isEmpty {
            store.clear(id)
            return stop()
        }
        guard let combo = KeyCombo(event: event) else { return }
        guard combo.isUsable else { return say("Add ⌘, ⌥ or ⌃") }
        // ⌘1–⌘9 (or ⌃1–⌃9) pick tabs: the whole set moves, with its switch.
        guard !combo.isTabNumber else {
            return say(browser.prefs.usesSpaces ? "Picks a tab — see Spaces & Pins" : "Picks a tab")
        }
        guard !KeyCombo.isReserved(combo) else { return say("Can’t be changed") }
        // The switcher stays up while its key's ⌃, ⌥ or ⌘ is held, and
        // takes the tab picked when it is let go of: a key needs one.
        guard id != Command.recentTabs || combo.control || combo.option || combo.command
        else { return say("Hold ⌃, ⌥ or ⌘ with it") }
        // An extension's command takes a key as its manifest would: one
        // that types a character, not an arrow or a function key.
        guard !id.hasPrefix("ext:") || combo.key.count == 1 else { return say("Not for an extension") }
        guard !id.hasPrefix("ext:") || !KeyCombo.isBrowserOnly(combo) else { return say("Not for an extension") }
        if store.owner(of: combo, except: id) != nil, taking != combo {
            taking = combo
            return
        }
        let other = store.owner(of: combo, except: id)
        store.assign(combo, to: id)
        stop()
        if let other { browser.announce("\(combo.display) moved from \(other.title)") }
        // A key macOS keeps for itself, as Spotlight's ⌘Space, reaches
        // Search only while macOS lets go of it (#1956): said, not refused.
        if HotKey.usedByMacOS(code: event.keyCode, modifiers: HotKey.modifiers(of: combo)) {
            browser.announce("macOS uses \(combo.display) too: change it in System Settings › Keyboard › Keyboard Shortcuts")
        } else if combo == KeyCombo("space") {
            browser.announce("⌘Space is yours while Spotlight doesn’t use it")
        }
    }

    /// Why that key won't do, for a moment, still listening.
    private func say(_ text: String) {
        note = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { if note == text { note = nil } }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        listening = false
        note = nil
        taking = nil
        store.recording = false
    }
}
