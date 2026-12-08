cask "snaptab" do
  version "1.0.0"
  sha256 :no_check

  url "https://github.com/aaygupta/SnapTab/releases/download/v#{version}/SnapTab.dmg"
  name "SnapTab"
  desc "Minimal, text-only, native macOS window switcher"
  homepage "https://github.com/aaygupta/SnapTab"

  depends_on macos: ">= :ventura"

  app "SnapTab.app"

  zap trash: [
    "~/Library/Preferences/com.snaptab.app.plist",
  ]
end
