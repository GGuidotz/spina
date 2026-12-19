// La finestra di Spina: una frase che dice com'è la situazione, le righe raggruppate, una barra in basso con
// l'unica azione colorata ("Aggiorna tutto"). Sguardo: righe traslucide, vetro solo sulla barra che galleggia.

import AppKit
import SwiftUI

struct MainView: View {
    @ObservedObject var model: AppModel
    @AppStorage(Prefs.showOthers) private var showOthers = true
    @AppStorage(Prefs.language) private var language = AppLanguage.system.rawValue
    @AppStorage(Prefs.tap) private var tap = Catalog.defaultTapRepo
    @AppStorage(Prefs.showLlama) private var showLlama = true
    @AppStorage("spina.othersOpen") private var othersOpen = false

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    content
                }
                .padding(.top, SG.Size.header)
                .sgPagePadding()
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollContentBackground(.hidden)

            bottomBar
                .padding(.bottom, SG.Size.tabBarBottomInset)
        }
        .overlay(alignment: .top) { SGProgressiveBlur() }
        .background(SGWindowBackground())
        .frame(minWidth: 520, idealWidth: 580, minHeight: 500, idealHeight: 660)
        .ignoresSafeArea()
        .id(language)   // cambiando lingua si ridisegna tutto subito
        .onChange(of: showLlama) { Task { await model.refresh() } }
        .task(id: tap) {
            // Si ricontrolla poco dopo l'ultima lettera scritta nel campo del tap, non a ogni tasto.
            guard model.lastCheck != nil else { return }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if !Task.isCancelled { await model.refresh() }
        }
    }

    // MARK: - Intestazione

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(headline)
                .font(SG.Font.title)
                .foregroundStyle(SG.Ink.primary)
                .contentTransition(.opacity)
            Text(subline)
                .font(SG.Font.caption)
                .foregroundStyle(SG.Ink.secondary)
                .monospacedDigit()
        }
        .padding(.horizontal, SG.Space.sectionTitleInset)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var headline: String {
        if model.items.isEmpty {
            return model.error == nil ? L("Controllo in corso…") : L("Niente da mostrare")
        }
        if model.isBusy { return L("Aggiornamento in corso…") }
        switch model.updates.count {
        case 0: return L("Tutto aggiornato")
        case 1: return L("Un aggiornamento pronto")
        default: return L("%d aggiornamenti pronti", model.updates.count)
        }
    }

    private var subline: String {
        let owner = Prefs.tapRepo.split(separator: "/").first.map(String.init) ?? Prefs.tapRepo
        let source = showLlama ? L("Dal tap %@ e da llama.cpp", owner) : L("Dal tap %@", owner)
        if model.checking { return source + " · " + L("controllo…") }
        guard let date = model.lastCheck else { return source }
        let time = date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Localization.locale))
        return source + " · " + L("controllato alle %@", time)
    }

    // MARK: - Contenuto

    @ViewBuilder
    private var content: some View {
        if let error = model.error, model.items.isEmpty {
            SGEmptyState(systemImage: "wifi.exclamationmark", message: error, buttonTitle: L("Riprova")) {
                Task { await model.refresh() }
            }
        } else if model.items.isEmpty {
            loading
        } else {
            if !model.updates.isEmpty {
                section(L("Da aggiornare"), model.updates)
            }
            if !model.current.isEmpty {
                section(L("Aggiornate"), model.current)
            }
            if showOthers && !model.others.isEmpty {
                othersSection
            }
            if let error = model.error {
                SGFootnote(error).padding(.horizontal, SG.Space.sectionTitleInset)
            }
            ForEach(model.warnings, id: \.self) { w in
                SGFootnote(w).padding(.horizontal, SG.Space.sectionTitleInset)
            }
        }
    }

    private var loading: some View {
        VStack(spacing: SG.Space.m) {
            ProgressView().controlSize(.small)
            Text(L("Leggo il tap e le release su GitHub"))
                .font(SG.Font.caption)
                .foregroundStyle(SG.Ink.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 300)
    }

    private func section(_ title: String, _ items: [Item]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SGSectionTitle(title).accessibilityAddTraits(.isHeader)
            rows(items)
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func rows(_ items: [Item]) -> some View {
        SGGroup {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { SGDivider() }
                ItemRow(item: item, state: model.state(of: item), model: model) {
                    Task { await model.install(item) }
                }
            }
        }
    }

    private var othersSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(SG.Motion.respecting(SG.Motion.standard)) { othersOpen.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Text(L("Altre app del tap"))
                    Text("\(model.others.count)").monospacedDigit().foregroundStyle(SG.Ink.tertiary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(othersOpen ? 90 : 0))
                    Spacer()
                }
                .font(SG.Font.bodyEmphasis)
                .foregroundStyle(SG.Ink.secondary)
                .padding(.horizontal, SG.Space.sectionTitleInset)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(othersOpen ? L("aperto") : L("chiuso"))

            if othersOpen {
                rows(model.others)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Barra in basso

    private var bottomBar: some View {
        HStack(spacing: SG.Space.s) {
            Button {
                Task { await model.refresh() }
            } label: {
                if model.checking {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text(L("Controllo…"))
                    }
                } else {
                    Label(L("Controlla"), systemImage: "arrow.clockwise")
                }
            }
            .buttonStyle(SGCapsuleButtonStyle(.secondary, size: .large))
            .disabled(model.checking || model.isBusy)
            .keyboardShortcut("r", modifiers: .command)
            .help(L("Controlla di nuovo (⌘R)"))

            let ready = model.updates.filter { !$0.unsupported }
            if !ready.isEmpty {
                Button {
                    Task { await model.installAll() }
                } label: {
                    Label(ready.count == 1 ? L("Aggiorna") : L("Aggiorna tutto (%d)", ready.count),
                          systemImage: "arrow.down.circle.fill")
                }
                .buttonStyle(SGCapsuleButtonStyle(.primary, size: .large))
                .disabled(model.isBusy)
                .keyboardShortcut(.defaultAction)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .padding(8)
        .sgFloatingChrome(in: Capsule())
        .animation(SG.Motion.respecting(SG.Motion.standard), value: model.updates.count)
    }
}

// MARK: - Riga

struct ItemRow: View {
    let item: Item
    let state: ItemState
    let model: AppModel
    let install: () -> Void
    @State private var hover = false
    @State private var showNotes = false

    var body: some View {
        HStack(spacing: SG.Space.m) {
            ItemIcon(item: item)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name).font(SG.Font.bodyEmphasis).foregroundStyle(SG.Ink.primary)
                    versionText
                    if hasNotes { notesButton }
                }
                detail
            }
            Spacer(minLength: SG.Space.s)
            trailing
        }
        .padding(.horizontal, SG.Space.rowInset)
        .padding(.vertical, 9)
        .frame(minHeight: 56)
        .background(hover ? SG.Fill.tile : Color.clear)
        .onHover { h in withAnimation(SG.Motion.hover) { hover = h } }
        .contextMenu { menu }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var versionText: some View {
        Group {
            if item.hasUpdate, let from = item.installed, let to = item.latest {
                Text(from) + Text("  →  ").foregroundColor(SG.Ink.tertiary) + Text(to)
            } else if let v = item.installed ?? item.latest {
                Text(v)
            }
        }
        .font(SG.Font.caption)
        .foregroundStyle(SG.Ink.secondary)
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize()
    }

    /// Le app del tap hanno il CHANGELOG su GitHub; llama.cpp no (le sue note si aprono dal menu).
    private var hasNotes: Bool {
        if case .app = item.kind, item.homepage?.host == "github.com", item.latest != nil { return true }
        return false
    }

    private var notesButton: some View {
        Button { showNotes = true } label: {
            Text(item.hasUpdate ? L("Novità") : L("Note"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(SG.Ink.secondary)
                .padding(.horizontal, 7)
                .frame(height: 18)
                .background(Capsule().fill(SG.Fill.pickerPill))
                .overlay(Capsule().strokeBorder(SG.Fill.rowBorder, lineWidth: SG.Stroke.hairline))
                .contentShape(Capsule())
        }
        .buttonStyle(SGPressStyle())
        .help(L("Cosa cambia"))
        .popover(isPresented: $showNotes, arrowEdge: .bottom) {
            NotesView(item: item, model: model)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if case .failed(let message) = state {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(SG.Font.caption)
                .foregroundStyle(SG.Status.danger)
                .lineLimit(2)
        } else if let note = item.note {
            Text(note).font(SG.Font.caption).foregroundStyle(SG.Ink.secondary).lineLimit(2)
        } else if !item.summary.isEmpty {
            Text(item.summary).font(SG.Font.caption).foregroundStyle(SG.Ink.secondary).lineLimit(1)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch state {
        case .working(let phase, let value):
            progress(phase, value)
        case .done:
            Label(L("Fatto"), systemImage: "checkmark.circle.fill")
                .font(SG.Font.label)
                .foregroundStyle(SG.Status.success)
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
        case .failed:
            SGSmallButton(L("Riprova"), role: .secondary, action: install)
        case .idle:
            if item.unsupported, item.hasUpdate || !item.isInstalled, let min = item.minimumMacOS {
                Text(L("Richiede macOS %d", min)).font(SG.Font.caption).foregroundStyle(SG.Ink.tertiary)
            } else if item.hasUpdate {
                SGSmallButton(L("Aggiorna"), role: .secondary, isEnabled: item.downloadURL != nil, action: install)
            } else if !item.isInstalled {
                SGSmallButton(L("Installa"), role: .secondary, isEnabled: item.downloadURL != nil, action: install)
            } else {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SG.Ink.tertiary)
                    .accessibilityLabel(L("Aggiornata"))
            }
        }
    }

    private func progress(_ phase: Phase, _ value: Double?) -> some View {
        HStack(spacing: 8) {
            switch phase {
            case .downloading:
                ProgressView(value: value ?? 0)
                    .progressViewStyle(.linear)
                    .frame(width: 80)
                Text("\(Int(((value ?? 0) * 100).rounded()))%")
                    .font(SG.Font.caption)
                    .foregroundStyle(SG.Ink.secondary)
                    .monospacedDigit()
                    .frame(width: 32, alignment: .trailing)
            case .verifying:
                ProgressView().controlSize(.mini)
                Text(L("Controllo…")).font(SG.Font.caption).foregroundStyle(SG.Ink.secondary)
            case .installing:
                ProgressView().controlSize(.mini)
                Text(L("Installo…")).font(SG.Font.caption).foregroundStyle(SG.Ink.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var menu: some View {
        if hasNotes {
            Button(item.hasUpdate ? L("Novità") : L("Note")) { showNotes = true }
        }
        if let page = item.releasePage {
            Button(L("Apri la release su GitHub")) { NSWorkspace.shared.open(page) }
        }
        if let home = item.homepage {
            Button(L("Apri il sito")) { NSWorkspace.shared.open(home) }
        }
        if item.isInstalled, let url = item.location {
            Divider()
            Button(L("Mostra nel Finder")) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
    }
}

// MARK: - Novità

/// Le note delle versioni in arrivo (o dell'ultima), lette dal CHANGELOG dell'app.
struct NotesView: View {
    let item: Item
    let model: AppModel
    @State private var entries: [ChangelogEntry]?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.hasUpdate ? L("Novità di %@", item.name) : item.name)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(SG.Ink.primary)
                .padding([.horizontal, .top], 18)
                .padding(.bottom, 10)
            content
        }
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .task {
            do { entries = try await model.notes(for: item) } catch { failed = true }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let entries, !entries.isEmpty {
            // Alto quanto il testo; oltre 420 pt scorre (uno ScrollView da solo nel popover si schiaccia a una riga).
            let list = VStack(alignment: .leading, spacing: 16) {
                ForEach(entries) { entry($0) }
            }
            .padding([.horizontal, .bottom], 18)
            .frame(width: 380, alignment: .leading)
            ViewThatFits(in: .vertical) {
                list.fixedSize(horizontal: false, vertical: true)
                ScrollView { list }.frame(height: 420)
            }
        } else if failed || entries != nil {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("Note non disponibili."))
                    .font(SG.Font.body)
                    .foregroundStyle(SG.Ink.secondary)
                if let page = item.releasePage {
                    Button(L("Apri la release su GitHub")) { NSWorkspace.shared.open(page) }
                        .buttonStyle(.sgSecondary)
                }
            }
            .padding([.horizontal, .bottom], 18)
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(L("Leggo le note…")).font(SG.Font.caption).foregroundStyle(SG.Ink.secondary)
            }
            .padding([.horizontal, .bottom], 18)
        }
    }

    private func entry(_ e: ChangelogEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(e.version).font(SG.Font.bodyEmphasis).monospacedDigit()
                if let date = e.date {
                    Text(date).font(SG.Font.caption).foregroundStyle(SG.Ink.tertiary).monospacedDigit()
                }
            }
            .foregroundStyle(SG.Ink.primary)
            if !e.summary.isEmpty {
                Text(markdown(e.summary)).font(SG.Font.body).foregroundStyle(SG.Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(e.groups.enumerated()), id: \.offset) { _, group in
                if !group.title.isEmpty {
                    Text(group.title).font(SG.Font.label).foregroundStyle(SG.Ink.secondary).padding(.top, 2)
                }
                ForEach(Array(group.items.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("•").foregroundStyle(SG.Ink.tertiary)
                        Text(markdown(line)).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(SG.Font.field)
                    .foregroundStyle(SG.Ink.primary)
                }
            }
        }
        .textSelection(.enabled)
    }

    private func markdown(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(s)
    }
}
