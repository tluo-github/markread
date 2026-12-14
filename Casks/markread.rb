cask "markread" do
  arch arm: "arm64", intel: "x86_64"

  version "0.1.6"
  sha256 arm:   "0da8b945fecb5af114b96da4d45069c6897aea220db44a028c18eacfee8f2267",
         intel: "fa1bd73809ec3bc822d7c1f424ec25cb173d1ec71ea10380297f38dc76a894c8"

  url "https://github.com/tluo-github/markread/releases/download/v#{version}/MarkRead-#{version}-#{arch}.zip"
  name "MarkRead"
  desc "Minimal, free and offline Markdown reader with Highlight.js syntax highlighting and Quick Look"
  homepage "https://github.com/tluo-github/markread"

  depends_on macos: ">= :ventura"

  app "MarkRead.app"

  uninstall quit: "com.markread.app"

  zap trash: [
    "~/Library/Application Support/MarkRead",
    "~/Library/Caches/com.markread.app",
    "~/Library/Preferences/com.markread.app.plist",
  ]
end
