cask "zhiyue" do
  arch arm: "arm64", intel: "x86_64"

  version "0.2.2"
  sha256 arm:   "45a086c260a39148edeaaad978a0510d4892f11a1daac147dd432cb03e466b0c",
         intel: "cc8e0a367db408d338f5e2d78cb9dfb2c2656db9bfb10855cfc3b1a75cb9747f"

  url "https://github.com/tluo-github/zhiyue/releases/download/v#{version}/Zhiyue-#{version}-#{arch}.zip"
  name "Zhiyue"
  desc "Minimal, free and offline Markdown reader with Highlight.js syntax highlighting and Quick Look"
  homepage "https://github.com/tluo-github/zhiyue"

  depends_on macos: ">= :ventura"

  app "Zhiyue.app"

  uninstall quit: "com.markread.app"

  zap trash: [
    "~/Library/Application Support/Zhiyue",
    "~/Library/Caches/com.markread.app",
    "~/Library/Preferences/com.markread.app.plist",
  ]
end
