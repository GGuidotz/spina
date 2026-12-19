// Le novità di un'app, lette dal suo CHANGELOG su GitHub (raw.githubusercontent.com, fuori dal limite dell'API).
// Formato delle nostre app: "## 0.9.0 · 2026-12-18", una riga di riassunto, poi "### Gruppo" e "- **Titolo.** frase".
// Solo Foundation.

import Foundation

struct ChangelogEntry: Identifiable, Equatable, Sendable {
    var id: String { version }
    let version: String
    let date: String?
    var summary: String = ""
    var groups: [(title: String, items: [String])] = []

    static func == (a: ChangelogEntry, b: ChangelogEntry) -> Bool {
        a.version == b.version && a.summary == b.summary && a.groups.map(\.title) == b.groups.map(\.title)
    }
}

enum Changelog {
    /// Le versioni dopo `installed` fino a `latest` compresa, dalla più nuova. `installed` nil = solo `latest`.
    static func notes(homepage: URL, installed: String?, latest: String, english: Bool) async throws -> [ChangelogEntry] {
        guard homepage.host == "github.com" else { return [] }
        let repo = homepage.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let base = "https://raw.githubusercontent.com/\(repo)/HEAD/"
        var text: String?
        if english, let url = URL(string: base + "CHANGELOG.en.md") {
            text = try? String(decoding: await HTTP.get(url), as: UTF8.self)
        }
        if text == nil, let url = URL(string: base + "CHANGELOG.md") {
            text = String(decoding: try await HTTP.get(url), as: UTF8.self)
        }
        return parse(text ?? "").filter { e in
            Version.compare(e.version, latest) != .orderedDescending
                && (installed.map { Version.compare(e.version, $0) == .orderedDescending } ?? (e.version == latest))
        }
    }

    static func parse(_ text: String) -> [ChangelogEntry] {
        var out: [ChangelogEntry] = []
        var current: ChangelogEntry?
        func close() { if let c = current { out.append(c) } }
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("## ") {
                close()
                let head = line.dropFirst(3).components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
                current = ChangelogEntry(version: head[0], date: head.count > 1 ? head[1] : nil)
            } else if current != nil {
                if line.hasPrefix("### ") {
                    current!.groups.append((title: String(line.dropFirst(4)), items: []))
                } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                    let item = String(line.dropFirst(2))
                    if current!.groups.isEmpty { current!.groups.append((title: "", items: [])) }
                    current!.groups[current!.groups.count - 1].items.append(item)
                } else if !line.isEmpty, current!.groups.isEmpty, current!.summary.isEmpty {
                    current!.summary = line
                }
            }
        }
        close()
        return out
    }
}
