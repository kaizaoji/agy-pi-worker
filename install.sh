#!/usr/bin/env bash
# 安装 / 卸载 pi-worker skill 到 agy、Claude Code、Codex 的全局 skill 目录（复制安装）。
# 为什么复制而不是软链接：agy 交互模式会拒绝读取工作区外的链接目标。
# 终端提示按系统语言显示：中文环境显示中文，其他环境显示英文。
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${REPO_DIR}/skills/pi-worker"
MARKER=".installed-by-agy-pi-worker"

# 按 LC_ALL / LC_MESSAGES / LANG 判断语言，避免中英文混排输出
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in
  zh*) UI_LANG="zh" ;;
  *) UI_LANG="en" ;;
esac
msg() { if [[ "$UI_LANG" == "zh" ]]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }

usage() {
  if [[ "$UI_LANG" == "zh" ]]; then
    cat <<'EOF'
用法：
  ./install.sh                       安装到本机已有的工具
  ./install.sh --agy --claude        只装指定工具（--agy --claude --codex --all）
  ./install.sh --uninstall [--all]   移除本脚本安装的副本

安装位置：agy ~/.gemini/config/skills · Claude Code ~/.claude/skills · Codex ~/.agents/skills
可用环境变量覆盖：AGY_SKILLS_DIR · CLAUDE_SKILLS_DIR · CODEX_SKILLS_DIR
EOF
  else
    cat <<'EOF'
Usage:
  ./install.sh                       Install for every tool found on this machine
  ./install.sh --agy --claude        Install only for the tools you name (--agy --claude --codex --all)
  ./install.sh --uninstall [--all]   Remove copies installed by this script

Install locations: agy ~/.gemini/config/skills · Claude Code ~/.claude/skills · Codex ~/.agents/skills
Override with: AGY_SKILLS_DIR · CLAUDE_SKILLS_DIR · CODEX_SKILLS_DIR
EOF
  fi
}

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
  case "${arg}" in
    --agy) TARGETS+=(agy) ;;
    --claude) TARGETS+=(claude) ;;
    --codex) TARGETS+=(codex) ;;
    --all) TARGETS=(agy claude codex) ;;
    --uninstall) ACTION="uninstall" ;;
    -h|--help) usage; exit 0 ;;
    *) msg "未知参数：${arg}" "Unknown option: ${arg}" >&2; usage >&2; exit 2 ;;
  esac
done
if [[ ${#TARGETS[@]} -eq 0 ]]; then
  for t in agy claude codex; do
    if [[ "$ACTION" == "uninstall" ]] || detected "$t"; then TARGETS+=("$t"); fi
  done
fi
if [[ ${#TARGETS[@]} -eq 0 ]]; then
  msg "未检测到 agy、Claude Code 或 Codex，请用 --agy、--claude 或 --codex 指定。" \
      "No agy, Claude Code or Codex found. Name one with --agy, --claude or --codex." >&2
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
  local t="$1" dir dest name
  dir="$(skills_dir "$t")"
  dest="${dir}/pi-worker"
  name="$(label "$t")"
  # 不覆盖用户自己的同名目录或指向别处的同名软链接
  if [[ -L "${dest}" ]] && ! owned_link "${dest}"; then
    msg "[${name}] 已跳过：${dest} 是指向别处的软链接，视为你自己维护的，未改动。" \
        "[${name}] Skipped: ${dest} is a symlink to somewhere else; treating it as yours and leaving it alone." >&2
    return 1
  fi
  if [[ -e "${dest}" && ! -L "${dest}" && ! -f "${dest}/$MARKER" ]]; then
    msg "[${name}] 已跳过：${dest} 已存在，且不是本脚本安装的。" \
        "[${name}] Skipped: ${dest} already exists and was not installed by this script." >&2
    return 1
  fi
  # 注意：本函数以 `install_one ... || failed=1` 调用，Bash 会在其中关闭 set -e，
  # 所以每一步都显式检查；先在临时目录准备好，全部成功后再替换，失败不留半成品。
  local fail_zh="[${name}] 安装失败：无法写入 ${dest}（权限不足或磁盘已满？）"
  local fail_en="[${name}] Install failed: could not write ${dest} (no permission or disk full?)"
  mkdir -p "${dir}" || { msg "$fail_zh" "$fail_en" >&2; return 1; }
  local tmp
  tmp="$(mktemp -d "${dir}/.pi-worker.tmp.XXXXXX")" || { msg "$fail_zh" "$fail_en" >&2; return 1; }
  if ! { cp -R "$SRC/." "${tmp}/" && chmod +x "${tmp}/scripts/pi-task.sh" && touch "${tmp}/$MARKER"; }; then
    rm -rf -- "${tmp}"; msg "$fail_zh" "$fail_en" >&2; return 1
  fi
  if [[ -L "${dest}" ]]; then
    rm -- "${dest}" || { rm -rf -- "${tmp}"; msg "$fail_zh" "$fail_en" >&2; return 1; }
  elif [[ -d "${dest}" ]]; then
    rm -rf -- "${dest}" || { rm -rf -- "${tmp}"; msg "$fail_zh" "$fail_en" >&2; return 1; }
  fi
  mv -- "${tmp}" "${dest}" || { rm -rf -- "${tmp}"; msg "$fail_zh" "$fail_en" >&2; return 1; }
  msg "[${name}] 已安装：${dest}" "[${name}] Installed: ${dest}"
}

uninstall_one() {
  local t="$1" dest name
  dest="$(skills_dir "$t")/pi-worker"
  name="$(label "$t")"
  if owned_link "${dest}"; then
    rm -- "${dest}"; msg "[${name}] 已移除软链接：${dest}" "[${name}] Removed symlink: ${dest}"
  elif [[ -L "${dest}" ]]; then
    msg "[${name}] 已跳过：${dest} 是指向别处的软链接，未改动。" "[${name}] Skipped: ${dest} is a symlink to somewhere else; left unchanged."
  elif [[ -d "${dest}" && -f "${dest}/$MARKER" ]]; then
    rm -rf -- "${dest}"; msg "[${name}] 已移除：${dest}" "[${name}] Removed: ${dest}"
  else
    msg "[${name}] 没有找到本脚本安装的副本。" "[${name}] Nothing installed by this script."
  fi
}

failed=0
for t in "${TARGETS[@]}"; do
  if [[ "$ACTION" == "uninstall" ]]; then uninstall_one "$t"; else install_one "$t" || failed=1; fi
done
if [[ "$ACTION" == "uninstall" ]]; then exit 0; fi

echo
if ! command -v pi >/dev/null 2>&1; then
  msg "下一步：安装 Pi" "Next: install Pi"
  echo "  npm install -g --ignore-scripts @earendil-works/pi-coding-agent"
elif ! pi auth check --provider google-ai-ultra </dev/null >/dev/null 2>&1; then
  msg "下一步：在交互终端里登录 Google AI Ultra" "Next: sign in to Google AI Ultra from an interactive terminal"
  echo "  pi auth login google-ai-ultra"
else
  msg "Pi 已登录 Google AI Ultra，可以在上述工具里使用 pi-worker 了。" \
      "Pi is signed in to Google AI Ultra. You can now use pi-worker in the tools above."
fi
exit "$failed"
