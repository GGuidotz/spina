# Spina

[Italiano](README.md)

Updates the apps of a Homebrew tap, and llama.cpp, on Macs where Homebrew is gone: since 2026 Homebrew no longer
installs on Intel Macs. The name: *spina* is Italian for a beer tap.

The default tap is [GGuidotz/homebrew-tap](https://github.com/GGuidotz/homebrew-tap); you can pick another one in
Settings (`user/homebrew-tap`).

## What it does

- **One sentence.** At the top of the window: "All up to date" or "2 updates ready". Below, the apps to update, the
  ones up to date and, folded at the bottom, the other apps of the tap you can install. The count also shows on the
  Dock icon.
- **One click.** "Update" on a row, or "Update all". Spina downloads the cask's DMG, checks its sha256, replaces the
  app and, if it was open, quits it and opens it again.
- **What's new.** The button next to the version shows what changes, read from the app's CHANGELOG on GitHub.
- **llama.cpp.** Checks the build in `~/.local/llama.cpp` (where Type with Me looks for it) and downloads the latest
  one for this Mac. On Intel it tells you when ggml-org stops publishing x64 builds: the last one is b13171.
- **Updates itself**, when it's in the tap.

Safety: no sudo; every file is checked against the cask or release sha256 before anything on disk changes; the old
version goes to the Trash, so you can get it back. Spina sends nothing: it only reads GitHub.

## Install

Download `Spina-<version>.dmg` from the [latest release](https://github.com/GGuidotz/spina/releases/latest) and
drag Spina to Applications. The app isn't notarized: the first time, right-click › Open (or `xattr -dr
com.apple.quarantine /Applications/Spina.app`). After that it updates itself.

Where Homebrew is available: `brew install --cask gguidotz/tap/spina`.

## Build

```bash
git clone --recursive https://github.com/GGuidotz/spina.git && cd spina
./build.sh --install
```

Needs the Command Line Tools or Xcode (swiftc). Without `--recursive`: `git submodule update --init`.
The interface uses [Sguardo](https://github.com/GGuidotz/sguardo), the shared design system of our apps.

## License

MIT.
