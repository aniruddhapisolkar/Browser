import Darwin
import WebKit

// Two of WebKit's own privacy features that Safari turns on and a
// WKWebView doesn't get unless it asks.
//
// Global Privacy Control: every request carries Sec-GPC: 1, and a page that
// reads navigator.globalPrivacyControl finds it true. It is how a browser
// says you don't want your data sold or shared, and some laws (California's,
// Colorado's) make a site honour it. WebKit has it from macOS 27, per
// navigation, set in the page's policy decision. Reached by selector, so
// Search builds against an SDK without it; on a WebKit without it there is
// nothing to set, nothing is sent and the switch isn't shown.
//
// Click IDs: the gclid, fbclid and the like that an ad network adds to a
// link so the site it leads to can tell whose click on which ad it was.
// WebKit takes them off the address before the page loads; utm_ tags, which
// only name a campaign, stay, as in Safari. One of WebKit's feature flags,
// as FrameRate's is. The names come from the system's own list (WebPrivacy),
// which is not CleanLink.tracking: the two disagree on some (mc_eid, _hsenc,
// si…), so a copied clean link and a loaded address can differ. Unlike
// CleanLink, the flag can't spare an address that carries a signature: it is
// set per WKPreferences, not per navigation.
//
// Enabled for every tab and website panel, including private browsing.
enum PrivacySignal {
    /// Whether this Mac's WebKit can send it at all: the setter is there.
    static let possible = WKWebpagePreferences.instancesRespond(to: setter)

    @MainActor static func apply(to preferences: WKWebpagePreferences) {
        set(true, in: preferences)
    }

    @MainActor static func apply(to configuration: WKWebViewConfiguration) {
        apply(to: configuration.defaultWebpagePreferences)
    }

    private static let setter = NSSelectorFromString("setGlobalPrivacyControlEnabled:")

    private static func set(_ on: Bool, in preferences: WKWebpagePreferences) {
        guard preferences.responds(to: setter) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(preferences.method(for: setter), to: Setter.self)(preferences, setter, on)
    }
}

enum ClickIDs {
    /// Available when the flag is there, on a macOS where it
    /// was seen to take the IDs off (27.2). macOS 26 has the flag too, but
    /// whether its WebPrivacy list strips anything there is unchecked.
    static var possible: Bool {
        guard flag != nil else { return false }
        if #available(macOS 27, *) { return true }
        return false
    }

    @MainActor static func apply(to preferences: WKPreferences) {
        set(true, in: preferences)
    }

    // MARK: - WebKit's switch

    /// Not in the public framework, so each step is asked first. Looked up
    /// once, as FrameRate's is.
    private static let flag: NSObject? = {
        let list = NSSelectorFromString("_features")
        let type: AnyObject = WKPreferences.self
        guard type.responds(to: list),
              let all = type.perform(list)?.takeUnretainedValue() as? [NSObject]
        else { return nil }
        return all.first { $0.value(forKey: "key") as? String == "FilterLinkDecorationByDefaultEnabled" }
    }()

    private static func set(_ on: Bool, in preferences: WKPreferences) {
        let set = NSSelectorFromString("_setEnabled:forFeature:")
        guard let flag, preferences.responds(to: set) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool, AnyObject) -> Void
        unsafeBitCast(preferences.method(for: set), to: Setter.self)(preferences, set, on, flag)
    }
}

/// Let WebKit upgrade public HTTP pages. Never silently resend the
/// request in clear text. Local devices can still use plain HTTP.
enum HTTPSFirst {
    /// WebKit provides this policy from macOS 15.2.
    static var possible: Bool {
        if #available(macOS 15.2, *) { return true }
        return false
    }

    /// Default for views without a per-navigation override.
    static func apply(to configuration: WKWebViewConfiguration) {
        guard #available(macOS 15.2, *) else { return }
        configuration.defaultWebpagePreferences.preferredHTTPSNavigationPolicy = .userMediatedFallbackToHTTP
    }

    /// For one top-level navigation, from Browser's policy decision.
    static func apply(to preferences: WKWebpagePreferences, for url: URL, method: String? = nil) {
        guard #available(macOS 15.2, *) else { return }
        if local(url) || url == CaptivePortal.fallbackURL {
            preferences.preferredHTTPSNavigationPolicy = .keepAsRequested
        } else if url.user != nil || url.password != nil || url.query != nil
                    || !["GET", "HEAD"].contains(method?.uppercased() ?? "GET") {
            preferences.preferredHTTPSNavigationPolicy = .errorOnFailure
        } else {
            preferences.preferredHTTPSNavigationPolicy = .userMediatedFallbackToHTTP
        }
    }

    /// WebKit starts each frame with the configuration's HTTPS policy.
    /// Only extend a local HTTP page's exception to its own origin.
    static func applyLocalFrame(to preferences: WKWebpagePreferences, for url: URL?, in page: URL?) {
        guard #available(macOS 15.2, *), let url, let page,
              url.scheme?.lowercased() == "http", local(url),
              let origin = Tab.origin(of: url), origin == Tab.origin(of: page) else { return }
        preferences.preferredHTTPSNavigationPolicy = .keepAsRequested
    }

    static func local(_ url: URL) -> Bool {
        guard let written = url.host()?.lowercased() else { return true }
        let host = written.hasSuffix(".") ? String(written.dropLast()) : written
        if host == "localhost" || host.hasSuffix(".localhost") || host.hasSuffix(".test") || Address.lanName(host) {
            return true
        }
        // Only local address ranges bypass HTTPS. Public IP literals are
        // subject to the same upgrade policy as public DNS names.
        func localV4(_ address: UInt32) -> Bool {
            return address == 0 || address >> 24 == 127 || address >> 24 == 10
                || address >> 16 == 0xA9FE || address >> 16 == 0xC0A8
                || address >> 20 == 0xAC1
        }
        var ip = in_addr()
        if inet_aton(host, &ip) == 1 { return localV4(UInt32(bigEndian: ip.s_addr)) }
        if host.contains(":") {
            let bare = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
            var ip = in6_addr()
            guard inet_pton(AF_INET6, bare, &ip) == 1 else { return false }
            return withUnsafeBytes(of: ip) { bytes in
                if bytes.prefix(10).allSatisfy({ $0 == 0 }), bytes[10] == 255, bytes[11] == 255 {
                    return localV4(bytes.suffix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
                }
                return (bytes.prefix(15).allSatisfy { $0 == 0 } && bytes[15] <= 1)
                    || bytes[0] & 0xFE == 0xFC
                    || (bytes[0] == 0xFE && bytes[1] & 0xC0 == 0x80)
            }
        }
        return !host.contains(".")
    }
}

/// Only a bare host guessed by the address field can enter WebKit's
/// fallback flow. Never replay paths, credentials, redirected URLs or
/// query strings in clear text, even on older macOS versions.
enum HTTPSGuess {
    private static func bare(_ url: URL) -> Bool {
        guard url.port == nil, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil else { return false }
        let path = url.path(percentEncoded: true)
        return path.isEmpty || path == "/"
    }

    static func fallback(failing: URL?, guess: URL, domain: String, code: Int) -> URL? {
        guard #available(macOS 15.2, *), domain == NSURLErrorDomain,
              [NSURLErrorSecureConnectionFailed, NSURLErrorCannotConnectToHost].contains(code),
              let failing, failing.scheme?.lowercased() == "https", guess.scheme?.lowercased() == "https",
              let host = failing.host(), !host.isEmpty,
              host.lowercased() == guess.host()?.lowercased(), !HTTPSFirst.local(failing),
              bare(failing), bare(guess),
              var parts = URLComponents(url: failing, resolvingAgainstBaseURL: false) else { return nil }
        parts.scheme = "http"
        return parts.url
    }
}
