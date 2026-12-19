# What's new in Spina

## 0.1.0 · 2026-12-19
First version: updates the apps of a Homebrew tap and llama.cpp on Macs without Homebrew.

### New features
- **Updates without Homebrew.** Reads the tap's casks on GitHub, compares them with the installed apps and updates them in one click, one at a time or all together.
- **Verified downloads.** Every file is checked against the cask or release sha256 before anything on disk changes; the old version goes to the Trash.
- **Open apps.** If an app is open, Spina quits it, updates it and opens it again.
- **What's new in each app.** Next to the version, notes on what changes, read from the app's CHANGELOG.
- **llama.cpp.** Checks the build in ~/.local/llama.cpp and downloads the latest one for this Mac; tells you when no more Intel builds are published.
- **Updates itself** from the tap, and shows the number of updates on the Dock icon.
- **Any tap.** Settings let you pick another tap; llama.cpp can be hidden.
