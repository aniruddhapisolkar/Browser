import Foundation

// A shortcut of your own: a word typed on its own in the address field that
// opens a site. "gh" opens GitHub. The word is yours, the site is an address.
// A template an older search shortcut left with "%s" in it still opens its
// site, with the mark taken out.

struct Keyword: Codable, Identifiable, Equatable {
    let id: UUID
    var keyword: String
    var template: String

    init(id: UUID = UUID(), keyword: String = "", template: String = "") {
        self.id = id
        self.keyword = keyword
        self.template = template
    }

    /// What a row calls this: the site's own name, stood in for by its host,
    /// without a leading www, the same way Engine.bareHost does for the one
    /// default engine.
    var name: String {
        guard let host = Keyword.host(of: template) else { return template }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// Where the shortcut goes: the site's address.
    var url: URL? {
        guard Keyword.accepts(template) else { return nil }
        return URL(string: Keyword.plain(template))
    }

    /// The shortcut `typed` names, typed exactly and on its own, whatever its
    /// case. Nil unless one of them was typed whole: words after it are a
    /// search as any words are.
    static func match(_ typed: String, in keywords: [Keyword]) -> Keyword? {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        for keyword in keywords where accepts(keyword.template) {
            let word = keyword.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty, text.caseInsensitiveCompare(word) == .orderedSame else { continue }
            return keyword
        }
        return nil
    }

    /// An address a shortcut may open: http or https, at one site with a
    /// host. A "%s" an older search shortcut left is taken out first.
    static func accepts(_ template: String) -> Bool {
        guard let parts = URLComponents(string: plain(template)),
              let scheme = parts.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = parts.host, !host.isEmpty, (parts.port ?? 0) <= 65535
        else { return false }
        return true
    }

    /// A site's address as typed into Settings: one written without its
    /// scheme (github.com) is taken as https, as the address field takes a
    /// site typed without one (#1654).
    static func address(_ typed: String) -> String {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !Engine.hasScheme(trimmed),
              let first = trimmed.first, first.isLetter || first.isNumber else { return trimmed }
        return "https://" + trimmed
    }

    /// Why `word` and `template` can't be saved alongside `keywords` yet, in
    /// a line Settings can show — or nil when they can.
    static func problem(word: String, template: String, among keywords: [Keyword]) -> String? {
        let word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        if word.isEmpty { return "A word to type first, like gh" }
        if word.contains(where: \.isWhitespace) { return "One word, with no spaces in it" }
        if let taken = keywords.first(where: { $0.keyword.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(word) == .orderedSame }) {
            return "\(taken.keyword) already goes to \(taken.name)"
        }
        guard accepts(address(template)) else {
            return "An http or https address, like https://github.com"
        }
        return nil
    }

    /// The address as it opens, without any "%s" an older search shortcut
    /// left in it.
    private static func plain(_ template: String) -> String {
        template.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "%s", with: "")
    }

    private static func host(of template: String) -> String? {
        URLComponents(string: plain(template))?.host?.lowercased()
    }
}
