cask "markread" do
  arch arm: "arm64", intel: "x86_64"

  version "0.1.5"
  sha256 arm:   "25b606b26d36ed59d11ba297f0d51beee92f09b37497b1ca4671f4be1dc0ff5b",
         intel: "083ca49175ef4bd53e78063285cde2de46b8c7e2ace426116cce774869fc4158"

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
