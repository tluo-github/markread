#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> Generating Xcode project via XcodeGen..."
xcodegen generate

echo "==> Building Zhiyue (Release)..."
xcodebuild \
  -project Zhiyue.xcodeproj \
  -scheme Zhiyue \
  -configuration Release \
  -derivedDataPath "$ROOT_DIR/.build/DerivedData" \
  build

APP_PATH="$ROOT_DIR/.build/DerivedData/Build/Products/Release/Zhiyue.app"
echo "==> Build succeeded: $APP_PATH"

if [[ "${1:-}" == "--run" ]]; then
  echo "==> Launching Zhiyue..."
  open "$APP_PATH"
fi
