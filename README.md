# Spina

[English](README.en.md)

Aggiorna le app di un tap Homebrew, e llama.cpp, sui Mac dove Homebrew non c'è più: dal 2026 Homebrew non si
installa sui Mac Intel. Il nome: un *tap* di birra è una spina.

Il tap predefinito è [GGuidotz/homebrew-tap](https://github.com/GGuidotz/homebrew-tap); nelle impostazioni se ne
può scegliere un altro (`utente/homebrew-tap`).

## Cosa fa

- **Una frase sola.** In cima alla finestra: "Tutto aggiornato" o "2 aggiornamenti pronti". Sotto, le app da
  aggiornare, quelle aggiornate e, chiuse in fondo, le altre app del tap da installare. Il numero compare anche
  sull'icona nel Dock.
- **Un clic.** "Aggiorna" su una riga, o "Aggiorna tutto". Spina scarica il DMG del cask, lo controlla con lo
  sha256, sostituisce l'app e, se era aperta, la chiude e la riapre.
- **Novità.** Il pulsante accanto alla versione mostra cosa cambia, letto dal CHANGELOG dell'app su GitHub.
- **llama.cpp.** Controlla la build in `~/.local/llama.cpp` (dove la cerca Type with Me) e scarica l'ultima per
  questo Mac. Su Intel avvisa quando ggml-org non pubblica più build x64: l'ultima è la b13171.
- **Si aggiorna da sola**, se è nel tap.

Sicurezza: niente sudo; ogni file si verifica con lo sha256 del cask o della release prima di toccare il disco; la
versione vecchia va nel Cestino, così si recupera. Spina non invia nulla: legge solo GitHub.

## Installare

Scarica `Spina-<versione>.dmg` dall'[ultima release](https://github.com/GGuidotz/spina/releases/latest) e trascina
Spina in Applicazioni. L'app non è notarizzata: la prima volta, clic destro › Apri (o `xattr -dr
com.apple.quarantine /Applications/Spina.app`). Dopo, si aggiorna da sola.

Dove Homebrew c'è: `brew install --cask gguidotz/tap/spina`.

## Compilare

```bash
git clone --recursive https://github.com/GGuidotz/spina.git && cd spina
./build.sh --install
```

Servono i Command Line Tools o Xcode (swiftc). Senza `--recursive`: `git submodule update --init`.
L'interfaccia usa [Sguardo](https://github.com/GGuidotz/sguardo), il sistema di design comune delle nostre app.

## Licenza

MIT.
