#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BINARY="$ROOT_DIR/dist/YouAI.app/Contents/MacOS/YouAI"

cd "$ROOT_DIR"

ARCH="$(uname -m)"
if [[ "$ARCH" != "arm64" ]]; then
  echo "This acceptance build must run on the target Apple Silicon Mac (arm64). Current architecture: $ARCH" >&2
  exit 2
fi

echo "==> Target architecture: $ARCH"
echo "==> Running Swift tests, generating the Xcode project, and building the Release app"
bash "$ROOT_DIR/scripts/build-macos.sh"

echo "==> Running the macOS app scheme tests"
xcodebuild \
  -project "$ROOT_DIR/YouAI.xcodeproj" \
  -scheme YouAI \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath "$ROOT_DIR/.build/M1TestDerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  test

if [[ ! -x "$APP_BINARY" ]]; then
  echo "Expected app executable was not created: $APP_BINARY" >&2
  exit 1
fi

APP_ARCHS="$(lipo -archs "$APP_BINARY")"
if [[ " $APP_ARCHS " != *" arm64 "* ]]; then
  echo "The app binary does not contain an arm64 slice: $APP_ARCHS" >&2
  exit 1
fi

echo "==> Verified app architecture: $APP_ARCHS"
echo "M1 build and tests completed. Continue with docs/M1_ACCEPTANCE_TEST.md for permissions, WhatsApp, notifications, lock/unlock and voice runtime checks."
