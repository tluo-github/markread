cask "zhiyue" do
  arch arm: "arm64", intel: "x86_64"

  version "0.2.1"
  sha256 arm:   "6ba18a42077fde6e242a1b1dc1eef4dfb44f71ad4ab6b8a0138f1021d6a87b9d",
         intel: "32f3e4a43601fed50e04fd0b956d219d3310b0205e04dc71f2df864b76c523f0"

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
