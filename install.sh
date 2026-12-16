#!/usr/bin/env bash
# 安装 / 卸载 pi-worker skill 到 agy、Claude Code、Codex 的全局 skill 目录（复制安装）。
# Install / uninstall the pi-worker skill into the global skills folders of agy, Claude Code and Codex (copy install).
#
#   ./install.sh                       安装到本机已有的工具 / install for every tool found on this machine
#   ./install.sh --agy --claude        只装指定工具 / only the tools you name (--agy --claude --codex --all)
#   ./install.sh --uninstall [--all]   移除本脚本安装的副本 / remove copies installed by this script
#
# 目录 / Folders：agy ~/.gemini/config/skills · Claude Code ~/.claude/skills · Codex ~/.agents/skills
# 可用环境变量覆盖 / Override with AGY_SKILLS_DIR · CLAUDE_SKILLS_DIR · CODEX_SKILLS_DIR
# 为什么复制而不是软链接：agy 交互模式会拒绝读取工作区外的链接目标。
# Why copy, not symlink: agy's interactive mode refuses to read symlink targets outside the workspace.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${REPO_DIR}/skills/pi-worker"
MARKER=".installed-by-agy-pi-worker"

skills_dir() {
  case "$1" in
    agy) echo "${AGY_SKILLS_DIR:-${HOME}/.gemini/config/skills}" ;;
    claude) echo "${CLAUDE_SKILLS_DIR:-${HOME}/.claude/skills}" ;;
    codex) echo "${CODEX_SKILLS_DIR:-${HOME}/.agents/skills}" ;;
  esac
}
label() {
  case "$1" in agy) echo "agy" ;; claude) echo "Claude Code" ;; codex) echo "Codex" ;; esac
}
# 判断工具是否已在本机使用过（看它的配置目录），用于不带参数时自动选择
detected() {
  case "$1" in
    agy) [[ -d "${HOME}/.gemini" ]] ;;
    claude) [[ -d "${HOME}/.claude" ]] ;;
    codex) [[ -d "${HOME}/.codex" || -d "${HOME}/.agents" ]] ;;
  esac
}

ACTION="install"
TARGETS=()
for arg in "$@"; do
  case "$arg" in
    --agy) TARGETS+=(agy) ;;
    --claude) TARGETS+=(claude) ;;
    --codex) TARGETS+=(codex) ;;
    --all) TARGETS=(agy claude codex) ;;
    --uninstall) ACTION="uninstall" ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "未知参数 / Unknown option: $arg" >&2; exit 2 ;;
  esac
done
if [[ ${#TARGETS[@]} -eq 0 ]]; then
  for t in agy claude codex; do
    if [[ "$ACTION" == "uninstall" ]] || detected "$t"; then TARGETS+=("$t"); fi
  done
fi
if [[ ${#TARGETS[@]} -eq 0 ]]; then
  echo "未检测到 agy / Claude Code / Codex，请用 --agy / --claude / --codex 指定。" >&2
  echo "No agy / Claude Code / Codex found; name one with --agy / --claude / --codex." >&2
  exit 1
fi

# 软链接是否由本仓库安装（指向本仓库的 skills/pi-worker）；指向别处的视为用户自有，不删不覆盖
owned_link() {
  [[ -L "$1" ]] || return 1
  local target src
  target="$(cd "$1" 2>/dev/null && pwd -P)" || return 1
  src="$(cd "$SRC" && pwd -P)" || return 1
  [[ "$target" == "$src" ]]
}

install_one() {
  local t="$1" dir dest
  dir="$(skills_dir "$t")"
  dest="${dir}/pi-worker"
  # 不覆盖用户自己的同名目录 / never overwrite a folder the user created themselves
  if [[ -L "$dest" ]] && ! owned_link "$dest"; then
    echo "[$(label "$t")] 跳过：已存在指向别处的同名软链接（视为你自己维护的）/ skipped: $dest is your own symlink" >&2
    return 1
  fi
  if [[ -e "$dest" && ! -L "$dest" && ! -f "$dest/$MARKER" ]]; then
    echo "[$(label "$t")] 跳过：已存在同名目录且不是本脚本安装的 / skipped: $dest exists and was not installed by this script" >&2
    return 1
  fi
  # 注意：本函数以 `install_one ... || failed=1` 调用，Bash 会在其中关闭 set -e，
  # 所以每一步都显式检查；先在临时目录准备好，全部成功后再替换，失败不留半成品。
  local fail_msg="[$(label "$t")] 安装失败（无写权限或磁盘已满？）/ install failed: $dest"
  mkdir -p "$dir" || { echo "$fail_msg" >&2; return 1; }
  local tmp
  tmp="$(mktemp -d "${dir}/.pi-worker.tmp.XXXXXX")" || { echo "$fail_msg" >&2; return 1; }
  if ! { cp -R "$SRC/." "$tmp/" && chmod +x "$tmp/scripts/pi-task.sh" && touch "$tmp/$MARKER"; }; then
    rm -rf -- "$tmp"; echo "$fail_msg" >&2; return 1
  fi
  if [[ -L "$dest" ]]; then
    rm -- "$dest" || { rm -rf -- "$tmp"; echo "$fail_msg" >&2; return 1; }
  elif [[ -d "$dest" ]]; then
    rm -rf -- "$dest" || { rm -rf -- "$tmp"; echo "$fail_msg" >&2; return 1; }
  fi
  mv -- "$tmp" "$dest" || { rm -rf -- "$tmp"; echo "$fail_msg" >&2; return 1; }
  echo "[$(label "$t")] 已安装 / Installed: $dest"
}

uninstall_one() {
  local t="$1" dest
  dest="$(skills_dir "$t")/pi-worker"
  if owned_link "$dest"; then
    rm -- "$dest"; echo "[$(label "$t")] 已移除软链接 / Removed symlink: $dest"
  elif [[ -L "$dest" ]]; then
    echo "[$(label "$t")] 跳过：同名软链接指向别处，未改动 / skipped: $dest is your own symlink"
  elif [[ -d "$dest" && -f "$dest/$MARKER" ]]; then
    rm -rf -- "$dest"; echo "[$(label "$t")] 已移除 / Removed: $dest"
  else
    echo "[$(label "$t")] 未找到本脚本安装的副本 / nothing installed by this script"
  fi
}

failed=0
for t in "${TARGETS[@]}"; do
  if [[ "$ACTION" == "uninstall" ]]; then uninstall_one "$t"; else install_one "$t" || failed=1; fi
done
if [[ "$ACTION" == "uninstall" ]]; then exit 0; fi

echo
if ! command -v pi >/dev/null 2>&1; then
  echo "下一步：安装 Pi / Next: install Pi"
  echo "  npm install -g --ignore-scripts @earendil-works/pi-coding-agent"
elif ! pi auth check --provider google-ai-ultra </dev/null >/dev/null 2>&1; then
  echo "下一步：在交互终端登录 Google AI Ultra / Next: sign in from an interactive terminal"
  echo "  pi auth login google-ai-ultra"
else
  echo "Pi 已登录 Google AI Ultra，可以在上述工具里使用 pi-worker 了。"
  echo "Pi is signed in to Google AI Ultra. You can now use pi-worker in the tools above."
fi
exit "$failed"
