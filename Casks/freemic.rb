# This repository doubles as a Homebrew tap:
#   brew tap dy1945/freemic https://github.com/dy1945/FreeMic
#   brew install --cask dy1945/freemic/freemic
# After publishing a release, update version and sha256 (build.sh prints both).
cask "freemic" do
  version "0.0.9"
  sha256 "30325be6eb92c723fbad13320d84aa067e4e67ecc4bda0858f76e77534e5e14c"

  url "https://github.com/dy1945/FreeMic/releases/download/v#{version}/FreeMic-v#{version}.zip"
  name "FreeMic"
  desc "Menu-bar microphone switcher that keeps Bluetooth headphones in high quality"
  homepage "https://github.com/dy1945/FreeMic"

  depends_on macos: :ventura

  app "FreeMic.app"

  # FreeMic isn't notarized, so macOS would block its first launch.
  postflight_steps do
    run "/usr/bin/xattr", args:           ["-dr", "com.apple.quarantine", "{{appdir}}/FreeMic.app"],
                          writable_base:  :appdir,
                          writable_paths: ["FreeMic.app"]
  end

  uninstall quit: "com.vibe.freemic"

  zap trash: "~/Library/Preferences/com.vibe.freemic.plist"
end
