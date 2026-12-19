// Avvio di Spina: app normale con finestra e Dock (non barra dei menu), avviata da AppKit come le altre app.

import AppKit
import SwiftUI

@main @MainActor
enum Main {
    static let delegate = AppDelegate()

    static func main() {
        Prefs.registerDefaults()
        Prefs.applyLanguage()
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = AppModel()
    private var window: NSWindow?
    private var settings: NSWindow?
    private var selfUpdated = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        showMain()
        NSApp.activate(ignoringOtherApps: true)
        if UserDefaults.standard.bool(forKey: Prefs.checkOnLaunch) || model.items.isEmpty {
            Task { await model.refresh() }
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        Task { await model.refreshIfStale() }
    }

    /// Spina si è appena aggiornata da sola: esce senza chiedere, la copia nuova si apre subito dopo.
    func terminateAfterSelfUpdate() {
        selfUpdated = true
        NSApp.terminate(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMain() }
        return true
    }

    /// Non si esce a metà di un'installazione.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.isBusy, !selfUpdated else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = L("Aggiornamento in corso")
        alert.informativeText = L("Aspetta che finisca: chiudere adesso può lasciare un'app a metà.")
        alert.addButton(withTitle: L("Aspetta"))
        alert.addButton(withTitle: L("Esci lo stesso"))
        return alert.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
    }

    // MARK: - Finestre

    private func showMain() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 580, height: 660),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = "Spina"
            w.isMovableByWindowBackground = true
            w.contentView = NSHostingView(rootView: MainView(model: model).sguardoAccent(default: .spina))
            w.minSize = NSSize(width: 520, height: 500)
            w.setFrameAutosaveName("SpinaMain")
            if !w.setFrameUsingName("SpinaMain") { w.center() }
            w.isReleasedWhenClosed = false
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
    }

    @objc func showSettings() {
        if settings == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 660),
                             styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.contentView = NSHostingView(rootView: SettingsView { [weak self] in self?.buildMenu() }
                .sguardoAccent(default: .spina))
            w.isReleasedWhenClosed = false
            w.center()
            settings = w
        }
        settings?.title = L("Impostazioni")
        settings?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func checkNow() { Task { await model.refresh() } }

    @objc func showMainWindow() { showMain() }

    @objc func openTap() { openGitHub(Prefs.tapRepo) }

    @objc func openGuide() { openGitHub(Catalog.appRepo + "#readme") }

    @objc func openReleases() { openGitHub(Catalog.appRepo + "/releases") }

    /// Nuova segnalazione su GitHub con versione, macOS e processore già scritti. Niente dati personali.
    @objc func reportProblem() {
        var c = URLComponents(string: "https://github.com/\(Catalog.appRepo)/issues/new")!
        c.queryItems = [URLQueryItem(name: "template", value: "bug_report.yml"),
                        URLQueryItem(name: "environment", value: Self.environment)]
        if let url = c.url { NSWorkspace.shared.open(url) }
    }

    @objc func suggestIdea() {
        var c = URLComponents(string: "https://github.com/\(Catalog.appRepo)/issues/new")!
        c.queryItems = [URLQueryItem(name: "template", value: "feature_request.yml")]
        if let url = c.url { NSWorkspace.shared.open(url) }
    }

    private func openGitHub(_ path: String) {
        if let url = URL(string: "https://github.com/\(path)") { NSWorkspace.shared.open(url) }
    }

    /// "Spina 0.2.0 (5) · macOS 26.1 · x86_64 · it"
    static var environment: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let v = info["CFBundleShortVersionString"] as? String ?? "?"
        let b = info["CFBundleVersion"] as? String ?? "?"
        let os = ProcessInfo.processInfo.operatingSystemVersion
        #if arch(x86_64)
        let arch = "x86_64"
        #else
        let arch = "arm64"
        #endif
        return "Spina \(v) (\(b)) · macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion) · \(arch) · \(Localization.effectiveCode)"
    }

    // MARK: - Menu

    func buildMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: L("Informazioni su Spina"),
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("Impostazioni…"), action: #selector(showSettings), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("Nascondi Spina"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: L("Esci da Spina"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: L("Archivio"))
        fileMenu.addItem(withTitle: L("Controlla aggiornamenti"), action: #selector(checkNow), keyEquivalent: "r")
        fileMenu.addItem(withTitle: L("Apri il tap su GitHub"), action: #selector(openTap), keyEquivalent: "")
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: L("Chiudi finestra"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: L("Modifica"))
        editMenu.addItem(withTitle: L("Copia"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L("Seleziona tutto"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        main.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: L("Finestra"))
        windowMenu.addItem(withTitle: "Spina", action: #selector(showMainWindow), keyEquivalent: "0")
        windowMenu.addItem(withTitle: L("Contrai"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        NSApp.windowsMenu = windowMenu

        let helpItem = NSMenuItem()
        let helpMenu = NSMenu(title: L("Aiuto"))
        helpMenu.addItem(withTitle: L("Guida di Spina"), action: #selector(openGuide), keyEquivalent: "")
        helpMenu.addItem(withTitle: L("Novità delle versioni"), action: #selector(openReleases), keyEquivalent: "")
        helpMenu.addItem(.separator())
        helpMenu.addItem(withTitle: L("Segnala un problema…"), action: #selector(reportProblem), keyEquivalent: "")
        helpMenu.addItem(withTitle: L("Suggerisci un'idea…"), action: #selector(suggestIdea), keyEquivalent: "")
        helpItem.submenu = helpMenu
        main.addItem(helpItem)
        NSApp.helpMenu = helpMenu

        NSApp.mainMenu = main
    }
}
