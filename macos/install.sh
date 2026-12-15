#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="Antigravity Neon.app"
BUILT_APP="$SCRIPT_DIR/$APP_NAME"
CONFIG_DIR="$HOME/.config/antigravity-neon"
CONFIG_FILE="$CONFIG_DIR/config.ini"

INSTALL_DIR=""
REBUILD=false

while [ $# -gt 0 ]; do
  case "$1" in
    --dir)
      INSTALL_DIR="${2:-}"
      shift 2
      ;;
    --dir=*)
      INSTALL_DIR="${1#--dir=}"
      shift
      ;;
    --rebuild)
      REBUILD=true
      shift
      ;;
    -h|--help)
      cat <<'EOF'
用法: bash install.sh [选项]
  --dir <目录>    指定安装目录（默认自动选择 /Applications，若无权限则回退到 ~/Applications）
  --rebuild       强制重新编译 Antigravity Neon.app
EOF
      exit 0
      ;;
    *)
      echo "[警告] 忽略未知参数: $1" >&2
      shift
      ;;
  esac
done

if [ -z "$INSTALL_DIR" ]; then
  if [ -w "/Applications" ]; then
    INSTALL_DIR="/Applications"
  else
    INSTALL_DIR="$HOME/Applications"
  fi
fi

if [ "$REBUILD" = true ] || [ ! -d "$BUILT_APP" ]; then
  bash "$SCRIPT_DIR/build.sh"
fi

mkdir -p "$INSTALL_DIR"
TARGET_APP="$INSTALL_DIR/$APP_NAME"

echo "[1/2] 正在安装到 $TARGET_APP..."
rm -rf "$TARGET_APP"
ditto "$BUILT_APP" "$TARGET_APP"
xattr -dr com.apple.quarantine "$TARGET_APP" >/dev/null 2>&1 || true

echo "[2/2] 正在检查用户配置文件..."
mkdir -p "$CONFIG_DIR"
if [ ! -f "$CONFIG_FILE" ]; then
  cp "$REPO_ROOT/config.ini" "$CONFIG_FILE"
  cat >> "$CONFIG_FILE" <<'EOF'

# -------------------- 5. macOS 专属可选配置 --------------------
# Antigravity.app 路径（留空自动探测 /Applications/Antigravity.app 与 ~/Applications/Antigravity.app）
antigravity_app =

# 动画开始后提前拉起客户端的延迟（秒，默认 0.35 秒以利用开场动画隐藏冷启动时间；如需与 Windows 一致可改为 5.45）
launch_delay_sec = 0.35
EOF
  echo "  已初始化配置: $CONFIG_FILE"
else
  echo "  保留已有配置（未覆盖）: $CONFIG_FILE"
fi

echo ""
echo "============================================================"
echo "  Antigravity Neon (macOS) 安装完成！"
echo "============================================================"
echo "  · 应用程序: $TARGET_APP"
echo "  · 配置文件: $CONFIG_FILE"
echo "  · 零系统污染: 未安装任何开机自启项、未安装系统字体、未修改 Antigravity.app"
echo ""
echo "下一步："
echo "  1. 编辑个性化称呼与代理: open -e \"$CONFIG_FILE\""
echo "  2. 在「应用程序」/ 启动台 / Spotlight 中打开「Antigravity Neon」（也可拖到 Dock）"
echo "  3. 仅预览开场动画: \"$TARGET_APP/Contents/MacOS/AntigravityNeonLauncher\" --preview"
echo "  4. 如需彻底卸载: bash \"$SCRIPT_DIR/uninstall.sh\"（或直接把 App 拖入废纸篓）"
