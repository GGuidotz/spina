# frozen_string_literal: true

# Cask di Spina per il tap GGuidotz/homebrew-tap. Version e sha256 li aggiorna release.sh.
cask "spina" do
  version "0.1.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/GGuidotz/spina/releases/download/v#{version}/Spina-#{version}.dmg"
  name "Spina"
  desc "Updates the apps of a Homebrew tap, and llama.cpp, on Macs without Homebrew"
  homepage "https://github.com/GGuidotz/spina"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "Spina.app"

  postflight_steps do
    # L'app non è notarizzata (niente account Apple Developer): togliere la quarantena evita "Apri comunque".
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/Spina.app"],
        writable_paths: ["{{appdir}}/Spina.app"],
        must_succeed:   false
  end

  uninstall quit: "local.spina.app"

  zap trash: "~/Library/Preferences/local.spina.app.plist"

  caveats <<~EOS
    Spina is for Macs where Homebrew is not available (Intel Macs since 2026): once installed,
    it updates itself and the other apps of the tap from its own window.
  EOS
end
