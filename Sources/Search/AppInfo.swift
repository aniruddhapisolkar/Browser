import AppKit
import Security

/// App identity, Developer ID verification, and relaunch helpers kept after
/// removing the built-in Updates feature.
@MainActor
final class AppInfo {
    static let shared = AppInfo()

    nonisolated static let version: String = {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0"
    }()

    nonisolated static let team = ""

    nonisolated static var overridden: Bool {
        Store.testing && ProcessInfo.processInfo.environment["SEARCH_FEED"] != nil
    }

    nonisolated static func developerID(team: String, identifier: String?) -> SecRequirement? {
        guard !team.isEmpty else { return nil }
        let text = "anchor apple generic" + (identifier.map { " and identifier \"\($0)\"" } ?? "")
            + " and certificate 1[field.1.2.840.113635.100.6.2.6]"
            + " and certificate leaf[field.1.2.840.113635.100.6.1.13]"
            + " and certificate leaf[subject.OU] = \"\(team)\""
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess else { return nil }
        return requirement
    }

    private var relaunchRequested = false

    func relaunch() {
        relaunchRequested = true
        NSApp.terminate(nil)
    }

    func cancelRelaunch() { relaunchRequested = false }

    func relaunchAfterQuit() {
        guard relaunchRequested else { return }
        relaunchRequested = false
        let waiter = Process()
        waiter.executableURL = URL(fileURLWithPath: "/bin/sh")
        waiter.arguments = Relaunch.arguments(
            pid: ProcessInfo.processInfo.processIdentifier,
            bundleIdentifier: Bundle.main.bundleIdentifier,
            open: Relaunch.open(bundle: Bundle.main.bundleURL.path, environment: ProcessInfo.processInfo.environment)
        )
        try? waiter.run()
    }
}
