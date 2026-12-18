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

echo "==> Building Release app with Apple Development code signing"
xcodebuild \
  -project YouAI.xcodeproj \
  -scheme YouAI \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=YES \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="Apple Development" \
  DEVELOPMENT_TEAM=SADHCK8Q4B \
  build

if [[ ! -d "$APP_SOURCE" ]]; then
  echo "Build completed but app bundle was not found at: $APP_SOURCE" >&2
  exit 1
fi

mkdir -p "$ROOT_DIR/dist"
ditto "$APP_SOURCE" "$APP_DEST"

echo "==> Verifying Apple Development signature"
codesign --verify --deep --strict --verbose=2 "$APP_DEST"
codesign -dv --verbose=4 "$APP_DEST" 2>&1 | grep -E 'Identifier|Authority|TeamIdentifier|Signature'

echo
echo "Build complete: $APP_DEST"
echo "The app is signed with the configured Apple Development identity for local testing."
