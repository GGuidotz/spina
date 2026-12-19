// Lettura dei cask del tap Homebrew (file Ruby semplici, scritti da release.sh): ne bastano poche righe.
// Solo Foundation.

import Foundation

struct Cask: Equatable, Sendable {
    var token: String
    var version: String
    var sha256: String?
    var url: URL?
    var name: String?
    var desc: String?
    var homepage: URL?
    var appName: String?
    var minimumMacOS: Int?

    /// Legge il testo di un cask. nil se mancano token, versione o app.
    static func parse(_ text: String) -> Cask? {
        guard let token = first(#"^\s*cask\s+"([^"]+)""#, in: text),
              let version = first(#"^\s*version\s+"([^"]+)""#, in: text),
              let appName = first(#"^\s*app\s+"([^"]+\.app)""#, in: text) else { return nil }
        var c = Cask(token: token, version: version)
        c.appName = appName
        if let s = first(#"^\s*sha256\s+"([0-9a-fA-F]{64})""#, in: text) { c.sha256 = s.lowercased() }
        if let u = first(#"^\s*url\s+"([^"]+)""#, in: text) {
            c.url = URL(string: u.replacingOccurrences(of: "#{version}", with: version))
        }
        c.name = first(#"^\s*name\s+"([^"]+)""#, in: text)
        c.desc = first(#"^\s*desc\s+"([^"]+)""#, in: text)
        if let h = first(#"^\s*homepage\s+"([^"]+)""#, in: text) { c.homepage = URL(string: h) }
        if let m = first(#"depends_on\s+macos:\s*(?:"?>=\s*)?:([a-z_]+)"#, in: text) { c.minimumMacOS = macOSMajor[m] }
        return c
    }

    private init(token: String, version: String) {
        self.token = token
        self.version = version
    }

    /// I nomi dei sistemi che Homebrew usa in `depends_on macos:`.
    private static let macOSMajor: [String: Int] = [
        "big_sur": 11, "monterey": 12, "ventura": 13, "sonoma": 14, "sequoia": 15, "tahoe": 26,
    ]

    private static func first(_ pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }
}
