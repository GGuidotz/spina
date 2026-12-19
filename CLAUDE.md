# Spina

App macOS a finestra (non barra dei menu) che aggiorna le app di un tap Homebrew e llama.cpp senza Homebrew.
Interfaccia con il design Sguardo (submodule Vendor/Sguardo). Repository pubblico: niente dati personali in codice,
commenti, testi, commit o esempi.

- `Sources/Core`: solo Foundation. Cask.swift (lettura dei cask), Catalog.swift (GitHub: elenco Casks via API,
  file via raw; release di llama.cpp), Changelog.swift (note delle versioni), Installer.swift (download con
  avanzamento, sha256, DMG con hdiutil, tar.gz, auto-aggiornamento), Shell.swift.
- `Sources/App`: AppKit + SwiftUI. Main.swift (finestra, menu, Aiuto), AppModel.swift (stato, chiusura e
  riapertura delle app, badge), MainView.swift (righe, Novità), SettingsView.swift, Style.swift (accento `.spina`).
- Testi: chiave italiana `L("…")`, inglese in Localization/en.lproj; `python3 -I tools/check-strings.py` a 0 problemi.
- Sicurezza: niente installazione senza controllo sha256 quando il cask lo dà; la copia vecchia va nel Cestino.
- Build: `./build.sh [--install|--dmg]`. Rilascio: VERSION + sezione in CHANGELOG.md e CHANGELOG.en.md, poi
  `./release.sh` (release GitHub, cask aggiornato qui e nel tap).
- Icona: `swift tools/render-icon.swift Resources/Icon/AppIcon-1024.png`.
