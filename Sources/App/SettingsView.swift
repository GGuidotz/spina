// Impostazioni: una pagina sola, poche scelte.

import AppKit
import SwiftUI

struct SettingsView: View {
    @AppStorage(Prefs.language) private var language = AppLanguage.system.rawValue
    @AppStorage(Prefs.checkOnLaunch) private var checkOnLaunch = true
    @AppStorage(Prefs.reopenApps) private var reopenApps = true
    @AppStorage(Prefs.showOthers) private var showOthers = true
    @AppStorage(Prefs.llamaFolder) private var llamaFolder = ""
    @AppStorage(Prefs.showLlama) private var showLlama = true
    @AppStorage(Prefs.tap) private var tap = Catalog.defaultTapRepo
    var onLanguageChange: () -> Void = {}

    var body: some View {
        SGPage(hasTabBar: false) {
            SGSection(L("Generale")) {
                SGMenuRow(L("Lingua"), selection: languageBinding,
                          options: AppLanguage.allCases.map { (value: $0, title: $0.title) })
                SGDivider()
                SGAccentRow(L("Colore d'accento"),
                            options: (app: L("Colore dell'app"), system: L("Colore di sistema"),
                                      custom: L("Personalizzato")),
                            appDefault: .spina)
            }

            SGSection(L("Aggiornamenti")) {
                SGLabeledRow {
                    Text(L("Tap"))
                } trailing: {
                    TextField(Catalog.defaultTapRepo, text: $tap)
                        .textFieldStyle(.plain)
                        .font(SG.Font.body)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 210)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Capsule().fill(SG.Fill.pickerPill))
                        .overlay(Capsule().strokeBorder(SG.Fill.rowBorder, lineWidth: SG.Stroke.hairline))
                        .accessibilityLabel(L("Tap"))
                }
                SGDivider()
                SGToggleRow(L("Controlla all'apertura"), isOn: $checkOnLaunch)
                SGDivider()
                SGToggleRow(L("Riapri le app aggiornate"),
                            subtitle: L("Se un'app era aperta, Spina la chiude, la aggiorna e la riapre."),
                            isOn: $reopenApps)
                SGDivider()
                SGToggleRow(L("Mostra le altre app del tap"), isOn: $showOthers)
            } footer: {
                SGFootnote(L("Il tap è un repository GitHub \"utente/homebrew-tap\" con i cask in Casks/. La versione vecchia va nel Cestino, così si recupera; ogni file scaricato viene controllato con lo sha256 del cask o della release prima di toccare il disco."))
            }

            SGSection("llama.cpp") {
                SGToggleRow(L("Tieni aggiornato llama.cpp"),
                            subtitle: L("Il motore usato da Type with Me sui Mac Intel."), isOn: $showLlama)
                if showLlama {
                    SGDivider()
                    SGLabeledRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("Cartella"))
                            Text(folderPath)
                                .font(SG.Font.caption)
                                .foregroundStyle(SG.Ink.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    } trailing: {
                        HStack(spacing: 6) {
                            if !llamaFolder.isEmpty {
                                Button(L("Predefinita")) { llamaFolder = "" }.buttonStyle(.sgSecondary)
                            }
                            Button(L("Cambia…"), action: chooseFolder).buttonStyle(.sgSecondary)
                        }
                    }
                }
            } footer: {
                SGFootnote(L("Type with Me cerca llama-server in ~/.local/llama.cpp: cambiala solo se l'hai messa altrove."))
            }
        }
        .background(SGWindowBackground())
        .frame(width: 480, height: 660)
        .ignoresSafeArea()
        .id(language)
    }

    private var folderPath: String {
        (Prefs.llamaFolderURL.path as NSString).abbreviatingWithTildeInPath
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(get: { AppLanguage(rawValue: language) ?? .system },
                set: { language = $0.rawValue; Prefs.applyLanguage(); onLanguageChange() })
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = Prefs.llamaFolderURL.deletingLastPathComponent()
        panel.prompt = L("Scegli")
        if panel.runModal() == .OK, let url = panel.url { llamaFolder = url.path }
    }
}
