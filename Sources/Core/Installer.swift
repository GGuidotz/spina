// Scarica, controlla e installa. L'ordine conta: prima il download e il controllo sha256, poi si tocca il disco.
// La copia vecchia va nel Cestino (si recupera), mai cancellata. Niente sudo: /Applications e ~/.local sono
// scrivibili dall'utente. Solo Foundation: chiudere e riaprire le app lo fa chi chiama (AppKit), con `hooks`.

import CryptoKit
import Foundation

enum Phase: Equatable, Sendable {
    case downloading
    case verifying
    case installing
}

struct InstallHooks: Sendable {
    /// Chiude l'app con quel bundle id se è aperta. Ritorna true se era aperta (per riaprirla dopo).
    var quit: @Sendable (_ bundleID: String, _ appURL: URL) async throws -> Bool
    /// Riapre l'app.
    var relaunch: @Sendable (_ appURL: URL) async -> Void
    /// Spina si è appena aggiornata: apre la copia nuova (e questa si chiude).
    var relaunchSelf: @Sendable (_ appURL: URL) async -> Void
}

enum Installer {
    static func install(_ item: Item, hooks: InstallHooks, reopen: Bool,
                        progress: @escaping @Sendable (Phase, Double?) -> Void) async throws {
        guard let url = item.downloadURL else { throw SpinaError.noDownload }
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("spina-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }

        progress(.downloading, 0)
        let file = try await Downloader.download(url, to: work.appendingPathComponent(url.lastPathComponent)) {
            progress(.downloading, $0)
        }

        progress(.verifying, nil)
        if let expected = item.sha256 {
            guard try sha256(of: file) == expected else { throw SpinaError.checksum }
        }

        progress(.installing, nil)
        switch item.kind {
        case .app(let appName):
            try await installApp(dmg: file, appName: appName, item: item, work: work, hooks: hooks, reopen: reopen)
        case .llama:
            try installLlama(archive: file, item: item, work: work)
        }
    }

    // MARK: - App da DMG

    private static func installApp(dmg: URL, appName: String, item: Item, work: URL,
                                   hooks: InstallHooks, reopen: Bool) async throws {
        let mount = work.appendingPathComponent("mnt")
        try FileManager.default.createDirectory(at: mount, withIntermediateDirectories: true)
        try Shell.check("/usr/bin/hdiutil", ["attach", dmg.path, "-nobrowse", "-readonly", "-noautoopen",
                                             "-mountpoint", mount.path])
        var mounted = true
        func detach() {
            guard mounted else { return }
            mounted = false
            _ = try? Shell.run("/usr/bin/hdiutil", ["detach", mount.path, "-force"], timeout: 30)
        }
        defer { detach() }

        let source = mount.appendingPathComponent(appName)
        guard FileManager.default.fileExists(atPath: source.path) else { throw SpinaError.missingApp(appName) }

        let target = item.location ?? URL(fileURLWithPath: "/Applications").appendingPathComponent(appName)
        let folder = target.deletingLastPathComponent()
        // Copia accanto alla destinazione con un nome provvisorio: così lo scambio finale è un rename sullo stesso disco.
        let staged = folder.appendingPathComponent(".\(appName).spina-new")
        try? FileManager.default.removeItem(at: staged)
        try Shell.check("/usr/bin/ditto", [source.path, staged.path], timeout: 300)
        detach()   // copiata: il DMG non serve più, e staccarlo alla fine teneva ferma la riga su "Installo…"
        _ = try? Shell.run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", staged.path])

        // Spina che aggiorna se stessa: la copia in uso si può spostare nel Cestino mentre gira; poi chi chiama
        // apre la nuova e chiude questa (hooks.relaunchSelf).
        let isSelf = item.bundleID != nil && item.bundleID == Bundle.main.bundleIdentifier
        var wasRunning = false
        if FileManager.default.fileExists(atPath: target.path) {
            if let id = item.bundleID, !isSelf {
                wasRunning = try await hooks.quit(id, target)
            }
            do {
                try FileManager.default.trashItem(at: target, resultingItemURL: nil)
            } catch {
                try? FileManager.default.removeItem(at: staged)
                throw error
            }
        }
        try FileManager.default.moveItem(at: staged, to: target)
        if isSelf { await hooks.relaunchSelf(target) }
        else if wasRunning && reopen { await hooks.relaunch(target) }
        // Il Finder e il Dock tengono in cache l'icona vecchia: si registra di nuovo l'app (può metterci qualche secondo).
        _ = try? Shell.run("/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister",
                           ["-f", target.path], timeout: 30)
    }

    // MARK: - llama.cpp da tar.gz

    private static func installLlama(archive: URL, item: Item, work: URL) throws {
        let out = work.appendingPathComponent("x")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try Shell.check("/usr/bin/tar", ["-xzf", archive.path, "-C", out.path], timeout: 300)
        // L'archivio contiene una cartella sola (llama-b13171/); per sicurezza si accetta anche il contenuto sciolto.
        let entries = try FileManager.default.contentsOfDirectory(at: out, includingPropertiesForKeys: nil)
            .filter { !$0.lastPathComponent.hasPrefix(".") }
        let root = entries.count == 1 && entries[0].hasDirectoryPath ? entries[0] : out
        guard FileManager.default.isExecutableFile(atPath: root.appendingPathComponent("llama-server").path) else {
            throw SpinaError.missingApp("llama-server")
        }
        _ = try? Shell.run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", root.path])

        let target = item.location ?? Catalog.defaultLlamaFolder
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Un llama-server già aperto continua a funzionare con i file vecchi (stanno nel Cestino, non spariscono).
        if FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.trashItem(at: target, resultingItemURL: nil)
        }
        try FileManager.default.moveItem(at: root, to: target)
    }

    // MARK: - sha256

    static func sha256(of file: URL) throws -> String {
        let h = try FileHandle(forReadingFrom: file)
        defer { try? h.close() }
        var hasher = SHA256()
        while let chunk = try h.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

/// Download con avanzamento. Una sessione per file, chiusa alla fine.
final class Downloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let destination: URL
    private let onProgress: @Sendable (Double) -> Void
    private var continuation: CheckedContinuation<URL, Error>?
    private var moveError: Error?
    private var lastReport = Date.distantPast

    private init(destination: URL, onProgress: @escaping @Sendable (Double) -> Void) {
        self.destination = destination
        self.onProgress = onProgress
    }

    static func download(_ url: URL, to destination: URL,
                         progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let d = Downloader(destination: destination, onProgress: progress)
        let session = URLSession(configuration: .ephemeral, delegate: d, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        var req = URLRequest(url: url, timeoutInterval: 60)
        req.setValue("Spina", forHTTPHeaderField: "User-Agent")
        return try await withCheckedThrowingContinuation { c in
            d.continuation = c
            session.downloadTask(with: req).resume()
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0, Date().timeIntervalSince(lastReport) > 0.1 else { return }
        lastReport = Date()
        onProgress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // Il file temporaneo sparisce appena questo metodo ritorna: si sposta subito.
        if let http = downloadTask.response as? HTTPURLResponse, http.statusCode != 200 {
            moveError = SpinaError.network("HTTP \(http.statusCode)")
            return
        }
        do {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: location, to: destination)
        } catch { moveError = error }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let c = continuation
        continuation = nil
        if let error { c?.resume(throwing: SpinaError.network(error.localizedDescription)) }
        else if let moveError { c?.resume(throwing: moveError) }
        else { onProgress(1); c?.resume(returning: destination) }
    }
}
