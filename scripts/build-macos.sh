#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED_DATA="$ROOT_DIR/.build/DerivedData"
APP_SOURCE="$DERIVED_DATA/Build/Products/Release/YouAI.app"
APP_DEST="$ROOT_DIR/dist/YouAI.app"

cd "$ROOT_DIR"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "XcodeGen is required. Install it with: brew install xcodegen" >&2
  exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "Xcode is required. Install Xcode and select it with xcode-select." >&2
  exit 1
fi

echo "==> Generating Xcode project"
xcodegen generate

echo "==> Running Swift package tests"
swift test

echo "==> Building Release app with ad-hoc code signing"
xcodebuild \
  -project YouAI.xcodeproj \
  -scheme YouAI \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=YES \
  CODE_SIGN_IDENTITY=- \
  build

if [[ ! -d "$APP_SOURCE" ]]; then
  echo "Build completed but app bundle was not found at: $APP_SOURCE" >&2
  exit 1
fi

mkdir -p "$ROOT_DIR/dist"
ditto "$APP_SOURCE" "$APP_DEST"

echo "==> Verifying app signature"
codesign --force --deep --sign - --identifier com.yhaddar.YouAI "$APP_DEST"
codesign --verify --deep --strict --verbose=2 "$APP_DEST"

echo
echo "Build complete: $APP_DEST"
echo "The app is ad-hoc signed for local testing. A Developer ID signature is required for stable distribution and notarization."
