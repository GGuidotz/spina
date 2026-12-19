// Cosa Spina sa di ogni cosa da tenere aggiornata: un'app del tap Homebrew o llama.cpp.
// Solo Foundation.

import Foundation

/// Da dove arriva l'aggiornamento e come si installa.
enum ItemKind: Equatable, Sendable {
    /// App distribuita come DMG da un cask del tap: `appName` è "Nome.app" dentro il DMG.
    case app(appName: String)
    /// Cartella di llama.cpp, da un archivio tar.gz delle release di ggml-org.
    case llama
}

struct Item: Identifiable, Equatable, Sendable {
    /// Token del cask ("nod") o "llama.cpp".
    let id: String
    var name: String
    var summary: String
    var kind: ItemKind
    /// Ultima versione pubblicata ("0.8.2", "b13171").
    var latest: String?
    /// Versione installata, nil se manca.
    var installed: String?
    /// Dove sta (o dove andrà) sul disco.
    var location: URL?
    var bundleID: String?
    var downloadURL: URL?
    /// sha256 atteso del file scaricato, in esadecimale minuscolo. nil = niente controllo possibile.
    var sha256: String?
    var homepage: URL?
    var releasePage: URL?
    /// macOS minimo richiesto (major), se il cask lo dice.
    var minimumMacOS: Int?
    /// Una frase in più da mostrare sotto il nome (già tradotta).
    var note: String?

    var isInstalled: Bool { installed != nil }

    var hasUpdate: Bool {
        guard let latest, let installed else { return false }
        return Version.compare(latest, installed) == .orderedDescending
    }

    /// true se questo Mac è troppo vecchio per l'ultima versione.
    var unsupported: Bool {
        guard let min = minimumMacOS else { return false }
        return ProcessInfo.processInfo.operatingSystemVersion.majorVersion < min
    }
}

enum Version {
    /// Confronta versioni come "0.10.2" e "0.9", o "b13171" e "b13504": conta solo le cifre, gruppo per gruppo.
    static func compare(_ a: String, _ b: String) -> ComparisonResult {
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l < r ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }

    private static func parts(_ s: String) -> [Int] {
        s.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    }
}

enum SpinaError: LocalizedError {
    case network(String)
    case checksum
    case missingApp(String)
    case stillRunning(String)
    case command(String)
    case noDownload

    var errorDescription: String? {
        switch self {
        case .network(let s): L("Download non riuscito: %@", s)
        case .checksum: L("Il file scaricato non corrisponde: niente è stato toccato.")
        case .missingApp(let n): L("Nel DMG manca %@.", n)
        case .stillRunning(let n): L("%@ non si è chiusa: chiudila e riprova.", n)
        case .command(let s): s
        case .noDownload: L("Nessun file da scaricare per questo Mac.")
        }
    }
}
