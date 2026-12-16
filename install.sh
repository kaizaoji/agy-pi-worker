#!/usr/bin/env bash
# 安装 / 卸载 pi-worker skill 到 agy（Antigravity CLI）的全局 skill 目录。
# Install / uninstall the pi-worker skill into agy's (Antigravity CLI) global skills folder.
#
#   ./install.sh              复制安装（推荐；更新时 git pull 后再运行一次）/ copy install (recommended; rerun after git pull)
#   ./install.sh --link       软链接安装（agy 交互模式会拒绝读取工作区外的链接目标，不推荐）
#                             symlink install (agy's interactive mode refuses to read link targets outside the workspace; not recommended)
#   ./install.sh --uninstall  移除本脚本安装的 skill / remove what this script installed
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${REPO_DIR}/skills/pi-worker"
SKILLS_DIR="${AGY_SKILLS_DIR:-${HOME}/.gemini/config/skills}"
DEST="${SKILLS_DIR}/pi-worker"
MARKER=".installed-by-agy-pi-worker"
MODE="copy"

case "${1:-}" in
  ""|--copy) MODE="copy" ;;
  --link) MODE="link" ;;
  --uninstall) MODE="uninstall" ;;
  -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
  *) echo "未知参数 / Unknown option: $1" >&2; exit 2 ;;
esac

if [[ "$MODE" == "uninstall" ]]; then
  if [[ -L "$DEST" ]]; then
    rm -- "$DEST"
    echo "已移除软链接 / Removed symlink: $DEST"
  elif [[ -d "$DEST" && -f "$DEST/$MARKER" ]]; then
    rm -rf -- "$DEST"
    echo "已移除复制的 skill / Removed copied skill: $DEST"
  else
    echo "未找到本脚本安装的 pi-worker，未做任何改动 / Nothing installed by this script at $DEST" >&2
  fi
  exit 0
fi

# 不覆盖用户自己的同名目录 / never overwrite a user's own folder with the same name
if [[ -e "$DEST" && ! -L "$DEST" && ! -f "$DEST/$MARKER" ]]; then
  echo "已存在同名目录且不是本脚本安装的，请先自行处理 / $DEST already exists and was not installed by this script." >&2
  exit 1
fi

mkdir -p "$SKILLS_DIR"
chmod +x "$SRC/scripts/pi-task.sh"
if [[ -L "$DEST" ]]; then rm -- "$DEST"; fi
if [[ -d "$DEST" && -f "$DEST/$MARKER" ]]; then rm -rf -- "$DEST"; fi

if [[ "$MODE" == "copy" ]]; then
  cp -R "$SRC" "$DEST"
  touch "$DEST/$MARKER"
  echo "已复制到 / Copied to: $DEST"
else
  ln -s "$SRC" "$DEST"
  echo "已链接 / Linked: $DEST -> $SRC"
fi

echo
if ! command -v pi >/dev/null 2>&1; then
  echo "下一步：安装 Pi / Next: install Pi"
  echo "  npm install -g --ignore-scripts @earendil-works/pi-coding-agent"
elif ! pi auth check --provider google-ai-ultra </dev/null >/dev/null 2>&1; then
  echo "下一步：在交互终端登录 Google AI Ultra / Next: sign in from an interactive terminal"
  echo "  pi auth login google-ai-ultra"
else
  echo "Pi 已登录 Google AI Ultra，可在 agy 里使用 pi-worker 了。"
  echo "Pi is signed in to Google AI Ultra. You can now use pi-worker inside agy."
fi
