// Le scelte salvate di Spina (UserDefaults). Le chiavi servono anche alle viste con @AppStorage.

import Foundation

enum Prefs {
    static let language = "spina.language"
    static let checkOnLaunch = "spina.checkOnLaunch"
    static let reopenApps = "spina.reopenApps"
    static let showOthers = "spina.showOthers"
    static let llamaFolder = "spina.llamaFolder"
    static let showLlama = "spina.showLlama"
    static let tap = "spina.tap"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            language: AppLanguage.system.rawValue,
            checkOnLaunch: true,
            reopenApps: true,
            showOthers: true,
            showLlama: true,
            tap: Catalog.defaultTapRepo,
        ])
    }

    static var llamaFolderURL: URL {
        if let p = UserDefaults.standard.string(forKey: llamaFolder), !p.isEmpty { return URL(fileURLWithPath: p) }
        return Catalog.defaultLlamaFolder
    }

    /// "utente/homebrew-tap", ripulito. Vuoto = quello predefinito.
    static var tapRepo: String {
        let raw = (UserDefaults.standard.string(forKey: tap) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://github.com/", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return raw.isEmpty ? Catalog.defaultTapRepo : raw
    }

    static func applyLanguage() {
        let raw = UserDefaults.standard.string(forKey: language) ?? AppLanguage.system.rawValue
        Localization.language = AppLanguage(rawValue: raw) ?? .system
    }
}
