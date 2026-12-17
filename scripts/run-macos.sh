#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_PATH="$ROOT_DIR/dist/YouAI.app"

if [[ ! -d "$APP_PATH" ]]; then
  echo "YouAI.app not found. Build it first with: bash scripts/build-macos.sh" >&2
  exit 1
fi

open "$APP_PATH"
