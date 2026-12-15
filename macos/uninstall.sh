#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Antigravity Neon.app"
CONFIG_DIR="$HOME/.config/antigravity-neon"
CACHE_DIR="$HOME/Library/Caches/antigravity-neon"
CONFIG_MODE="ask" # ask | purge | keep

while [ $# -gt 0 ]; do
  case "$1" in
    --purge)
      CONFIG_MODE="purge"
      shift
      ;;
    --keep-config)
      CONFIG_MODE="keep"
      shift
      ;;
    -h|--help)
      cat <<'EOF'
用法: bash uninstall.sh [选项]
  --purge         彻底卸载（同时删除 ~/.config/antigravity-neon 配置文件）
  --keep-config   卸载应用与缓存，但保留 ~/.config/antigravity-neon/config.ini
EOF
      exit 0
      ;;
    *)
      echo "[警告] 忽略未知参数: $1" >&2
      shift
      ;;
  esac
done

echo "正在卸载 Antigravity Neon (macOS)..."

# 仅结束启动器自身，绝不影响正在运行的 Antigravity.app
pkill -f "AntigravityNeonLauncher" >/dev/null 2>&1 || true

REMOVED=0
for app_path in "/Applications/$APP_NAME" "$HOME/Applications/$APP_NAME"; do
  if [ -d "$app_path" ]; then
    rm -rf "$app_path"
    echo "  [已删除] $app_path"
    REMOVED=$((REMOVED + 1))
  fi
done

if [ -d "$CACHE_DIR" ]; then
  rm -rf "$CACHE_DIR"
  echo "  [已删除] ${CACHE_DIR}（运行缓存与日志）"
  REMOVED=$((REMOVED + 1))
fi

if [ -d "$CONFIG_DIR" ]; then
  if [ "$CONFIG_MODE" = "ask" ]; then
    if [ -t 0 ]; then
      printf "是否同时删除用户配置目录 %s ？[y/N]: " "$CONFIG_DIR"
      read -r reply
      case "${reply:-}" in
        y|Y|yes|YES) CONFIG_MODE="purge" ;;
        *) CONFIG_MODE="keep" ;;
      esac
    else
      CONFIG_MODE="keep"
    fi
  fi

  if [ "$CONFIG_MODE" = "purge" ]; then
    rm -rf "$CONFIG_DIR"
    echo "  [已删除] ${CONFIG_DIR}（用户配置）"
    REMOVED=$((REMOVED + 1))
  else
    echo "  [已保留] ${CONFIG_DIR}（如需清除请加 --purge 参数或手动删除）"
  fi
fi

if [ "$REMOVED" -eq 0 ]; then
  echo "未发现已安装的 Antigravity Neon 文件。"
else
  echo ""
  echo "[完成] 卸载干净！原版 Antigravity.app 未受任何影响。"
  echo "提示：如果你曾把「Antigravity Neon」固定到 Dock，手动将其拖出 Dock 即可。"
fi
