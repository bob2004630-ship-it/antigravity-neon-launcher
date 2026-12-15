#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Antigravity Neon.app"

find_launcher() {
  for app in "$SCRIPT_DIR/$APP_NAME" "/Applications/$APP_NAME" "$HOME/Applications/$APP_NAME"; do
    if [ -x "$app/Contents/MacOS/AntigravityNeonLauncher" ]; then
      echo "$app/Contents/MacOS/AntigravityNeonLauncher"
      return 0
    fi
  done
  return 1
}

BIN="$(find_launcher || true)"
if [ -z "$BIN" ]; then
  echo "首次运行，正在自动编译 Antigravity Neon.app..."
  bash "$SCRIPT_DIR/build.sh"
  BIN="$SCRIPT_DIR/$APP_NAME/Contents/MacOS/AntigravityNeonLauncher"
fi

"$BIN" --no-splash
