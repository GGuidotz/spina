// Il controllo: legge i cask del tap su GitHub e le release di llama.cpp, e li confronta con ciò che c'è sul Mac.
// GitHub senza account concede 60 richieste API all'ora: un controllo ne usa 2-4 (i cask si leggono da
// raw.githubusercontent.com, che non conta). Solo Foundation.

import Foundation

struct CatalogResult: Sendable {
    var items: [Item]
    /// Avvisi non bloccanti (già tradotti), per esempio "llama.cpp non raggiungibile".
    var warnings: [String]
}

enum Catalog {
    /// Il tap predefinito; si cambia nelle impostazioni ("utente/homebrew-tap").
    static let defaultTapRepo = "GGuidotz/homebrew-tap"
    /// Il repository di Spina (guida, novità, segnalazioni).
    static let appRepo = "GGuidotz/spina"
    static let llamaRepo = "ggml-org/llama.cpp"

    static var defaultLlamaFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/llama.cpp")
    }

    /// Fa tutto il controllo. Lancia solo se il tap non si legge per niente.
    static func check(tapRepo: String, llamaFolder: URL?) async throws -> CatalogResult {
        async let tap = tapItems(repo: tapRepo)
        var warnings: [String] = []
        var items = try await tap
        guard let llamaFolder else { return CatalogResult(items: items, warnings: warnings) }
        do { items.append(try await llamaItem(folder: llamaFolder)) } catch {
            warnings.append(L("llama.cpp non raggiungibile: %@", error.localizedDescription))
            var offline = Item(id: "llama.cpp", name: "llama.cpp", summary: L("Il motore di Gemma per Type with Me"),
                               kind: .llama)
            offline.installed = installedLlamaBuild(folder: llamaFolder)
            offline.location = llamaFolder
            items.append(offline)
        }
        return CatalogResult(items: items, warnings: warnings)
    }

    // MARK: - Tap

    static func tapItems(repo: String) async throws -> [Item] {
        let files = try await caskFileNames(repo: repo)
        return try await withThrowingTaskGroup(of: Item?.self) { group in
            for file in files {
                group.addTask {
                    guard let url = URL(string: "https://raw.githubusercontent.com/\(repo)/HEAD/Casks/\(file)") else { return nil }
                    let text = String(decoding: try await HTTP.get(url), as: UTF8.self)
                    guard let cask = Cask.parse(text) else { return nil }
                    return item(for: cask)
                }
            }
            var out: [Item] = []
            for try await i in group { if let i { out.append(i) } }
            return out.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// I nomi dei file in Casks/. Se l'API di GitHub non risponde (limite orario), usa l'ultimo elenco buono.
    private static func caskFileNames(repo: String) async throws -> [String] {
        let cachedListKey = "spina.tap.files.\(repo)"
        guard let api = URL(string: "https://api.github.com/repos/\(repo)/contents/Casks") else {
            throw SpinaError.network(L("Nome del tap non valido: %@", repo))
        }
        do {
            let data = try await HTTP.get(api, api: true)
            let list = try JSONDecoder().decode([Entry].self, from: data)
            let names = list.map(\.name).filter { $0.hasSuffix(".rb") }
            UserDefaults.standard.set(names, forKey: cachedListKey)
            return names
        } catch {
            if let cached = UserDefaults.standard.stringArray(forKey: cachedListKey), !cached.isEmpty { return cached }
            throw error
        }
    }

    private struct Entry: Decodable { let name: String }

    static func item(for cask: Cask) -> Item {
        let appName = cask.appName ?? "\(cask.token).app"
        var i = Item(id: cask.token, name: cask.name ?? (appName as NSString).deletingPathExtension,
                     summary: cask.desc ?? "", kind: .app(appName: appName))
        i.latest = cask.version
        i.downloadURL = cask.url
        i.sha256 = cask.sha256
        i.homepage = cask.homepage
        i.minimumMacOS = cask.minimumMacOS
        if let home = cask.homepage, home.host == "github.com" {
            i.releasePage = home.appendingPathComponent("releases/tag/v\(cask.version)")
        }
        if let found = InstalledApps.find(appName) {
            i.installed = found.version
            i.location = found.url
            i.bundleID = found.bundleID
        } else {
            i.location = URL(fileURLWithPath: "/Applications").appendingPathComponent(appName)
        }
        return i
    }

    // MARK: - llama.cpp

    /// "bin-macos-x64.tar.gz" su Intel, "bin-macos-arm64.tar.gz" su Apple Silicon.
    static var llamaAssetSuffix: String {
        #if arch(x86_64)
        return "bin-macos-x64.tar.gz"
        #else
        return "bin-macos-arm64.tar.gz"
        #endif
    }

    private struct Release: Decodable {
        let tag_name: String
        let html_url: String
        let assets: [Asset]
    }

    private struct Asset: Decodable {
        let name: String
        let browser_download_url: String
        let digest: String?
    }

    static func llamaItem(folder: URL) async throws -> Item {
        var i = Item(id: "llama.cpp", name: "llama.cpp", summary: L("Il motore di Gemma per Type with Me"), kind: .llama)
        i.location = folder
        i.installed = installedLlamaBuild(folder: folder)
        i.homepage = URL(string: "https://github.com/\(llamaRepo)")

        // Le build escono più volte al giorno: si cerca la più recente che abbia l'archivio per questo Mac,
        // fino a 300 release indietro (3 richieste al massimo).
        var newestTag: String?
        for page in 1...3 {
            let url = URL(string: "https://api.github.com/repos/\(llamaRepo)/releases?per_page=100&page=\(page)")!
            let releases = try JSONDecoder().decode([Release].self, from: try await HTTP.get(url, api: true))
            if releases.isEmpty { break }
            for r in releases where r.tag_name.hasPrefix("b") {
                if newestTag == nil { newestTag = r.tag_name }
                if let a = r.assets.first(where: { $0.name.hasSuffix(llamaAssetSuffix) }) {
                    i.latest = r.tag_name
                    i.downloadURL = URL(string: a.browser_download_url)
                    i.releasePage = URL(string: r.html_url)
                    if let d = a.digest, d.hasPrefix("sha256:") { i.sha256 = String(d.dropFirst(7)).lowercased() }
                    if let newestTag, newestTag != r.tag_name {
                        i.note = L("ggml-org non pubblica più build per Mac Intel: la %@ è l'ultima.", r.tag_name)
                    }
                    return i
                }
            }
        }
        i.note = L("Nessuna build per questo Mac nelle ultime release.")
        return i
    }

    /// Il numero di build della copia installata, come "b13171", chiedendolo a llama-server.
    static func installedLlamaBuild(folder: URL) -> String? {
        let server = folder.appendingPathComponent("llama-server")
        guard FileManager.default.isExecutableFile(atPath: server.path),
              let out = try? Shell.run(server.path, ["--version"], timeout: 10) else { return nil }
        guard let re = try? NSRegularExpression(pattern: #"build (\d+)"#),
              let m = re.firstMatch(in: out.output, range: NSRange(out.output.startIndex..., in: out.output)),
              let r = Range(m.range(at: 1), in: out.output) else { return "?" }
        return "b" + out.output[r]
    }
}

/// Le app installate: /Applications e ~/Applications.
enum InstalledApps {
    struct Found {
        let url: URL
        let version: String
        let bundleID: String?
    }

    static func find(_ appName: String) -> Found? {
        let dirs = [URL(fileURLWithPath: "/Applications"),
                    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        for dir in dirs {
            let url = dir.appendingPathComponent(appName)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let plist = url.appendingPathComponent("Contents/Info.plist")
            let info = NSDictionary(contentsOf: plist) as? [String: Any] ?? [:]
            let version = info["CFBundleShortVersionString"] as? String ?? "?"
            return Found(url: url, version: version, bundleID: info["CFBundleIdentifier"] as? String)
        }
        return nil
    }
}

enum HTTP {
    static func get(_ url: URL, api: Bool = false) async throws -> Data {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        req.setValue("Spina", forHTTPHeaderField: "User-Agent")
        if api { req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept") }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw SpinaError.network("?") }
        if http.statusCode == 403 || http.statusCode == 429 {
            throw SpinaError.network(L("GitHub chiede di aspettare (limite orario). Riprova tra poco."))
        }
        guard http.statusCode == 200 else { throw SpinaError.network("HTTP \(http.statusCode)") }
        return data
    }
}
