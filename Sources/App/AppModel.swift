// Lo stato della finestra: cosa c'è da aggiornare e a che punto è ogni installazione.

import AppKit
import SwiftUI

enum ItemState: Equatable {
    case idle
    case working(Phase, Double?)
    case done
    case failed(String)

    var isWorking: Bool { if case .working = self { true } else { false } }
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var items: [Item] = [] {
        didSet { updateBadge() }
    }
    @Published private(set) var states: [String: ItemState] = [:]
    @Published private(set) var checking = false
    @Published private(set) var lastCheck: Date?
    @Published private(set) var error: String?
    @Published private(set) var warnings: [String] = []

    /// Da aggiornare e installabili su questo Mac.
    var updates: [Item] { items.filter { $0.hasUpdate } }
    /// Installate e già all'ultima versione (o appena aggiornate).
    var current: [Item] { items.filter { $0.isInstalled && !$0.hasUpdate } }
    /// Nel tap ma non su questo Mac.
    var others: [Item] { items.filter { !$0.isInstalled } }

    var isBusy: Bool { states.values.contains { $0.isWorking } }

    func state(of item: Item) -> ItemState { states[item.id] ?? .idle }

    // MARK: - Controllo

    func refresh() async {
        guard !checking, !isBusy else { return }
        checking = true
        error = nil
        defer { checking = false }
        let folder: URL? = UserDefaults.standard.bool(forKey: Prefs.showLlama) ? Prefs.llamaFolderURL : nil
        let tap = Prefs.tapRepo
        do {
            let result = try await Task.detached { try await Catalog.check(tapRepo: tap, llamaFolder: folder) }.value
            withAnimation(SG.Motion.respecting(SG.Motion.standard)) {
                items = result.items
                warnings = result.warnings
                states = states.filter { if case .failed = $0.value { true } else { false } }
                lastCheck = Date()
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Tornando sulla finestra dopo un po': si ricontrolla da solo (al massimo una volta l'ora).
    func refreshIfStale() async {
        guard let last = lastCheck, Date().timeIntervalSince(last) > 3600 else { return }
        await refresh()
    }

    /// Le novità delle versioni che si stanno per installare, dal CHANGELOG dell'app su GitHub.
    func notes(for item: Item) async throws -> [ChangelogEntry] {
        guard let home = item.homepage, let latest = item.latest else { return [] }
        let english = Localization.effectiveCode.hasPrefix("en")
        let installed = item.hasUpdate ? item.installed : nil
        return try await Changelog.notes(homepage: home, installed: installed, latest: latest, english: english)
    }

    /// Il numero di aggiornamenti sull'icona nel Dock.
    private func updateBadge() {
        let n = items.filter { $0.hasUpdate && !$0.unsupported }.count
        NSApp.dockTile.badgeLabel = n > 0 ? "\(n)" : nil
    }

    // MARK: - Installazione

    func install(_ item: Item) async {
        guard !state(of: item).isWorking else { return }
        states[item.id] = .idle
        set(item.id, .working(.downloading, 0))
        let reopen = UserDefaults.standard.bool(forKey: Prefs.reopenApps)
        let id = item.id
        do {
            try await Installer.install(item, hooks: Self.hooks, reopen: reopen) { phase, value in
                Task { @MainActor [weak self] in self?.set(id, .working(phase, value)) }
            }
            // Il progresso arriva con Task separati: si aspetta un giro perché non sovrascriva "Fatto".
            await Task.yield()
            if let i = items.firstIndex(where: { $0.id == id }) {
                var updated = items[i]
                updated.installed = updated.latest
                if case .app(let name) = updated.kind, let found = InstalledApps.find(name) {
                    updated.installed = found.version
                    updated.location = found.url
                    updated.bundleID = found.bundleID
                }
                if updated.kind == .llama {
                    let folder = updated.location ?? Prefs.llamaFolderURL
                    updated.installed = await Task.detached { Catalog.installedLlamaBuild(folder: folder) }.value
                }
                withAnimation(SG.Motion.respecting(SG.Motion.standard)) { items[i] = updated }
            }
            set(id, .done)
        } catch {
            set(id, .failed(error.localizedDescription))
        }
    }

    /// Una alla volta: meno banda contesa e un errore resta leggibile.
    func installAll() async {
        for item in updates where !item.unsupported {
            await install(item)
        }
    }

    private func set(_ id: String, _ state: ItemState) {
        // Un aggiornamento di avanzamento in ritardo non deve cancellare "Fatto" o un errore.
        if case .working = state, let now = states[id], !now.isWorking, now != .idle { return }
        withAnimation(SG.Motion.respecting(SG.Motion.snappy)) { states[id] = state }
    }

    /// Prepara il prossimo giro: "Fatto" e gli errori tornano normali quando si riprova.
    func reset(_ item: Item) { states[item.id] = .idle }

    // MARK: - Chiudere e riaprire le app (AppKit)

    nonisolated static let hooks = InstallHooks(
        quit: { bundleID, appURL in
            let path = appURL.standardizedFileURL.path
            let name = (appURL.lastPathComponent as NSString).deletingPathExtension
            let found = await MainActor.run { () -> Bool in
                let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                    .filter { $0.bundleURL?.standardizedFileURL.path == path }
                apps.forEach { $0.terminate() }
                return !apps.isEmpty
            }
            guard found else { return false }
            for _ in 0..<50 {
                try? await Task.sleep(nanoseconds: 200_000_000)
                let alive = await MainActor.run {
                    NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                        .contains { $0.bundleURL?.standardizedFileURL.path == path && !$0.isTerminated }
                }
                if !alive { return true }
            }
            throw SpinaError.stillRunning(name)
        },
        relaunch: { appURL in
            // Senza aspettare: la versione async ritorna solo quando l'app ha finito di avviarsi (anche 30 s),
            // e intanto la riga restava su "Installo…".
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, _ in }
        },
        relaunchSelf: { appURL in
            // La copia nuova parte quando questa è uscita: un processo a parte aspetta un secondo e la apre.
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", appURL.path]
            try? p.run()
            await MainActor.run { Main.delegate.terminateAfterSelfUpdate() }
        }
    )
}
