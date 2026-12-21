import Foundation

/// Decides whether a page URL is covered by one of the patterns from
/// Preferences › Ignored Pages.
///
/// A pattern is read in one of two ways:
/// - With a scheme (`chrome://password-manager`, `about:logins`,
///   `https://example.com/vault`) it is a prefix of the whole URL that has to
///   end at a URL boundary, so `https://example.com` does not cover
///   `https://example.com.evil.test`.
/// - Without a scheme (`passwords.google.com`, `example.com/vault`,
///   `localhost:3000`) it is a host with an optional port and path prefix.
///   The host also covers its subdomains, so `1password.com` covers
///   `my.1password.com`.
enum IgnoredPageMatcher {
    static func firstMatch(urls: [String], patterns: [String]) -> String? {
        for pattern in patterns {
            if urls.contains(where: { matches(url: $0, pattern: pattern) }) {
                return pattern
            }
        }
        return nil
    }

    static func matches(url: String, pattern rawPattern: String) -> Bool {
        let pattern = rawPattern.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let url = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pattern.isEmpty, !url.isEmpty else { return false }

        if hasScheme(pattern) {
            return matchesPrefix(url: url.lowercased(), pattern: pattern)
        }
        return matchesHost(url: url, pattern: pattern)
    }

    /// `about:logins` and `chrome://settings` have a scheme, `localhost:3000`
    /// is a host with a port.
    private static func hasScheme(_ pattern: String) -> Bool {
        if pattern.contains("://") { return true }
        guard let colon = pattern.firstIndex(of: ":") else { return false }
        let scheme = pattern[..<colon]
        guard let first = scheme.first, first.isLetter,
              scheme.allSatisfy({ $0.isLetter || $0.isNumber || "+-.".contains($0) })
        else { return false }
        let rest = pattern[pattern.index(after: colon)...]
        let port = rest.prefix(while: { $0 != "/" })
        return port.isEmpty || !port.allSatisfy(\.isNumber)
    }

    private static func matchesPrefix(url: String, pattern: String) -> Bool {
        guard url.hasPrefix(pattern) else { return false }
        if url.count == pattern.count { return true }
        if let last = pattern.last, isBoundary(last) { return true }
        return isBoundary(url[url.index(url.startIndex, offsetBy: pattern.count)])
    }

    private static func isBoundary(_ character: Character) -> Bool {
        "/?#:".contains(character)
    }

    private static func matchesHost(url: String, pattern: String) -> Bool {
        guard let components = URLComponents(string: url),
              let host = components.host?.lowercased(), !host.isEmpty
        else { return false }

        var hostPattern = pattern
        var pathPrefix = ""
        if let slash = pattern.firstIndex(of: "/") {
            hostPattern = String(pattern[..<slash])
            pathPrefix = String(pattern[slash...])
        }

        if let colon = hostPattern.lastIndex(of: ":") {
            guard let port = Int(hostPattern[hostPattern.index(after: colon)...]),
                  components.port == port
            else { return false }
            hostPattern = String(hostPattern[..<colon])
        }

        if hostPattern.hasPrefix("*.") { hostPattern.removeFirst(2) }
        while hostPattern.hasPrefix(".") { hostPattern.removeFirst() }
        guard !hostPattern.isEmpty else { return false }
        guard host == hostPattern || host.hasSuffix("." + hostPattern) else { return false }

        guard pathPrefix.count > 1 else { return true }
        return matchesPrefix(url: components.path.lowercased(), pattern: pathPrefix)
    }
}
