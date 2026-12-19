# Novità di Spina

## 0.1.0 · 2026-12-19
Prima versione: aggiorna le app di un tap Homebrew e llama.cpp sui Mac senza Homebrew.

### Novità
- **Aggiornamenti senza Homebrew.** Legge i cask del tap su GitHub, li confronta con le app installate e le aggiorna con un clic, una alla volta o tutte insieme.
- **Download controllati.** Ogni file si verifica con lo sha256 del cask o della release prima di toccare il disco; la versione vecchia va nel Cestino.
- **App aperte.** Se un'app è aperta, Spina la chiude, la aggiorna e la riapre.
- **Novità delle app.** Accanto alla versione, le note di ciò che cambia, lette dal CHANGELOG dell'app.
- **llama.cpp.** Controlla la build in ~/.local/llama.cpp e scarica l'ultima per questo Mac; avvisa quando per Intel non ne escono più.
- **Si aggiorna da sola** dal tap, e mostra il numero di aggiornamenti sull'icona nel Dock.
- **Tap a scelta.** Nelle impostazioni si può indicare un altro tap; llama.cpp si può nascondere.
