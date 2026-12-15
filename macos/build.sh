#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SRC_DIR="$SCRIPT_DIR/src"
APP_NAME="Antigravity Neon.app"
APP_BUNDLE="$SCRIPT_DIR/$APP_NAME"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"
BIN_PATH="$MACOS_DIR/AntigravityNeonLauncher"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "[错误] 未找到 swiftc（Xcode Command Line Tools）。" >&2
  echo "请先运行以下命令安装，然后重试：" >&2
  echo "  xcode-select --install" >&2
  exit 1
fi

if ! command -v iconutil >/dev/null 2>&1; then
  echo "[错误] 未找到系统工具 iconutil。" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/antigravity-neon-build.XXXXXX")"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

echo "[1/4] 正在编译并生成星云流光图标 AppIcon.icns..."
swiftc -O \
  -framework AppKit \
  -framework CoreGraphics \
  "$SRC_DIR/IconGen.swift" \
  -o "$TMP_DIR/IconGen"
"$TMP_DIR/IconGen" "$TMP_DIR/AppIcon.icns"

echo "[2/4] 正在编译原生 macOS 启动器与无损流光注入器..."
swiftc -O \
  -framework Cocoa \
  -framework QuartzCore \
  -framework CoreText \
  -framework CoreGraphics \
  "$SRC_DIR/Config.swift" \
  "$SRC_DIR/NebulaInjector.swift" \
  "$SRC_DIR/AppLauncher.swift" \
  "$SRC_DIR/NeonStageView.swift" \
  "$SRC_DIR/SplashWindow.swift" \
  "$SRC_DIR/main.swift" \
  -o "$TMP_DIR/AntigravityNeonLauncher"

echo "[3/4] 正在组装标准应用包 $APP_NAME..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

cp "$TMP_DIR/AntigravityNeonLauncher" "$BIN_PATH"
chmod +x "$BIN_PATH"
cp "$TMP_DIR/AppIcon.icns" "$RES_DIR/AppIcon.icns"

# 自包含打包内置字体与默认配置，拖到 /Applications 后也能独立运行
if [ -d "$REPO_ROOT/fonts" ]; then
  mkdir -p "$RES_DIR/fonts"
  cp "$REPO_ROOT"/fonts/*.ttf "$RES_DIR/fonts/" 2>/dev/null || true
fi
if [ -f "$REPO_ROOT/config.ini" ]; then
  cp "$REPO_ROOT/config.ini" "$RES_DIR/config.ini"
fi

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleDisplayName</key>
  <string>Antigravity Neon</string>
  <key>CFBundleExecutable</key>
  <string>AntigravityNeonLauncher</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.antigravity-neon-launcher</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Antigravity Neon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>12.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
</dict>
</plist>
PLIST

echo "[4/4] 正在执行本地 ad-hoc 签名..."
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
fi

echo ""
echo "[完成] 已生成: $APP_BUNDLE"
echo "  · 纯预览动画: \"$BIN_PATH\" --preview"
echo "  · 安装到应用程序: bash \"$SCRIPT_DIR/install.sh\""
