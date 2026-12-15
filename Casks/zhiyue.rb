cask "zhiyue" do
  arch arm: "arm64", intel: "x86_64"

  version "0.2.0"
  sha256 arm:   "aa19640f2a1db20778f94b794a2f1a3ab286bb4effe0eee31e965c9b026ccf39",
         intel: "b5cbb1ddd1d60e58fe9fc3e4ba3eebb125e14c7232fabeef9b2b623752c60786"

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
