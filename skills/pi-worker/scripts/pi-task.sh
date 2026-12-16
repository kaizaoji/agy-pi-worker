#!/usr/bin/env bash
# pi-task.sh — 让 agy / Claude Code / Codex 把一个完整子任务交给 pi（Google AI Ultra 独立额度）执行。
# pi-task.sh — Lets agy / Claude Code / Codex hand a self-contained subtask to Pi on the Google AI Ultra allowance.
# 职责：统一入口 + 防护（登录预检、超时、只读默认、改动范围限定在 git 仓库、输出截断、日志保留上限）。
# 为什么要包一层：直接 `pi -p` 没有超时，卡住会让调用方无限等待；输出过长会反吃调用方上下文；
# pi 默认写文件/执行命令不弹确认，需要在入口处收紧。
set -euo pipefail

usage() {
  cat <<'EOF'
用法：pi-task.sh [--edit] [--model <模型>] [--timeout <秒>] [--] "<自包含的完整任务说明>"
      也可从标准输入追加上下文：git diff | pi-task.sh "审查这份改动"

  --edit           允许 pi 修改文件、执行命令（默认只读：只开 read/grep/find/ls 工具）
  --model <模型>   gemini-4-hydrogen（默认，日常）| gemini-4-neon | gemini-4-carbon（疑难）| gemini-3.5-flash-lite
  --timeout <秒>   默认 600，最大 1800
  --thinking <档>  思考深度：off|minimal|low|medium|high|xhigh|max（默认用 pi 自己的设置）

退出码：0 成功；2 未登录或登录过期；3 参数或环境错误；124 超时；其他为 pi 自身退出码
EOF
}

MODE="read"
MODEL="gemini-4-hydrogen"
TIMEOUT_SEC=600
THINKING=""
MAX_OUTPUT_CHARS=12000
LOG_DIR="${HOME}/.cache/pi-task"
LOG_KEEP=5

while [[ $# -gt 0 ]]; do
  case "$1" in
    --edit) MODE="edit"; shift ;;
    --model) MODEL="${2:-}"; shift 2 ;;
    --timeout) TIMEOUT_SEC="${2:-}"; shift 2 ;;
    --thinking) THINKING="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    --) shift; break ;;
    -*) echo "未知参数：$1" >&2; usage >&2; exit 3 ;;
    *) break ;;
  esac
done
PROMPT="${*:-}"

case "$MODEL" in
  gemini-4-hydrogen|gemini-4-neon|gemini-4-carbon|gemini-3.5-flash-lite) ;;
  *) echo "不支持的模型：${MODEL}" >&2; exit 3 ;;
esac
case "$THINKING" in
  ""|off|minimal|low|medium|high|xhigh|max) ;;
  *) echo "不支持的思考深度：${THINKING}" >&2; exit 3 ;;
esac
if ! [[ "$TIMEOUT_SEC" =~ ^[0-9]+$ ]] || (( TIMEOUT_SEC < 30 || TIMEOUT_SEC > 1800 )); then
  echo "超时需在 30–1800 秒之间" >&2; exit 3
fi

# 标准输入有内容（管道）时，附在任务说明后面作为上下文
if [[ ! -t 0 ]]; then
  STDIN_TEXT="$(cat)"
  if [[ -n "$STDIN_TEXT" ]]; then
    PROMPT="${PROMPT}"$'\n\n--- 以下为附带的上下文 ---\n'"${STDIN_TEXT}"
  fi
fi
if [[ -z "${PROMPT// /}" ]]; then
  echo "缺少任务说明" >&2; usage >&2; exit 3
fi

if ! command -v pi >/dev/null 2>&1; then
  echo "未找到 pi 命令，请先安装：npm install -g --ignore-scripts @earendil-works/pi-coding-agent" >&2
  exit 3
fi

# 登录预检：Google 授权 7 天过期，过期时给出人能看懂的提示，而不是让 pi 卡在交互登录上
if ! pi auth check --provider google-ai-ultra </dev/null >/dev/null 2>&1; then
  echo "pi 的 Google AI Ultra 登录未就绪或已过期（Google 每 7 天要求重新登录）。" >&2
  echo "请在「终端」App 里手动运行：pi auth login google-ai-ultra" >&2
  exit 2
fi

# 修改模式只允许在 git 仓库内，改动可用 git diff 审查与回滚
if [[ "$MODE" == "edit" ]]; then
  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "修改模式只能在 git 仓库内使用（便于审查与回滚），当前目录：$(pwd)" >&2
    exit 3
  fi
fi
if [[ "$(pwd -P)" == "$(cd "$HOME" && pwd -P)" || "$(pwd -P)" == "/" ]]; then
  echo "不要在主目录或根目录直接运行，请先 cd 到具体项目目录" >&2
  exit 3
fi

# 保存会话（不用 --no-session），便于事后用 pi --session 回看，也便于读取会话文件的用量统计工具统计；
# 会话 ID 带固定前缀，清理时只动本脚本产生的会话，不碰用户交互使用 pi 的会话
SESSION_PREFIX="pi-task-"
SESSION_ROOT="${HOME}/.pi/agent/sessions"
SESSION_KEEP=20
SESSION_ID="${SESSION_PREFIX}$(date +%Y%m%d-%H%M%S)-$$"
PI_ARGS=(-p --provider google-ai-ultra --model "$MODEL" --session-id "$SESSION_ID")
if [[ -n "$THINKING" ]]; then
  PI_ARGS+=(--thinking "$THINKING")
fi
if [[ "$MODE" == "read" ]]; then
  # --tools 白名单默认仍保留 MCP 工具，只读模式一并关掉，确保无任何写入途径
  PI_ARGS+=(--tools "read,grep,find,ls" --no-mcp)
fi

mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"
LOG_FILE="${LOG_DIR}/$(date +%Y%m%d-%H%M%S)-$$.log"
: >"$LOG_FILE"
chmod 600 "$LOG_FILE"

# 日志保留上限：只留最近 LOG_KEEP 份
prune_logs() {
  local old
  old="$(ls -1t "$LOG_DIR"/*.log 2>/dev/null | tail -n +$((LOG_KEEP + 1)) || true)"
  if [[ -n "$old" ]]; then
    while IFS= read -r f; do rm -f -- "$f"; done <<<"$old"
  fi
}

# 会话保留上限：只清理文件名含 _pi-task- 的会话，保留最近 SESSION_KEEP 个
prune_sessions() {
  [[ -d "$SESSION_ROOT" ]] || return 0
  local files=() f old
  while IFS= read -r -d '' f; do files+=("$f"); done \
    < <(find "$SESSION_ROOT" -type f -name "*_${SESSION_PREFIX}*.jsonl" -print0 2>/dev/null)
  # 没有文件时不调用 ls，避免对当前目录误操作
  (( ${#files[@]} > SESSION_KEEP )) || return 0
  old="$(ls -1t -- "${files[@]}" | tail -n +$((SESSION_KEEP + 1)))"
  while IFS= read -r f; do
    [[ "$f" == "$SESSION_ROOT"/* && "$f" == *"_${SESSION_PREFIX}"*.jsonl ]] && rm -f -- "$f"
  done <<<"$old"
}

BEFORE_STATUS=""
if [[ "$MODE" == "edit" ]]; then
  BEFORE_STATUS="$(git status --short 2>/dev/null || true)"
fi

# 超时控制：pi 放进独立进程组，超时整组结束，避免残留子进程占住管道
START_TS=$(date +%s)
set +e
perl -e '
  my ($timeout, @cmd) = @ARGV;
  my $pid = fork();
  die "fork 失败\n" unless defined $pid;
  if ($pid == 0) { setpgrp(0, 0); open(STDIN, "<", "/dev/null"); exec(@cmd) or exit 127; }
  local $SIG{ALRM} = sub { kill("TERM", -$pid); sleep 3; kill("KILL", -$pid); exit 124; };
  alarm($timeout);
  waitpid($pid, 0);
  my $st = $?;
  exit($st & 127 ? 128 + ($st & 127) : $st >> 8);
' "$TIMEOUT_SEC" pi "${PI_ARGS[@]}" "$PROMPT" >"$LOG_FILE" 2>&1
CODE=$?
set -e
ELAPSED=$(( $(date +%s) - START_TS ))

# 去掉 pi 首次使用自定义会话 ID 时的英文提示（正常现象，对人无用）
sed -i '' '/^Warning: No project session found with id /d' "$LOG_FILE"

# 输出截断：只回传末尾部分，完整内容留在日志文件
OUT_CHARS=$(wc -c <"$LOG_FILE" | tr -d ' ')
if (( OUT_CHARS > MAX_OUTPUT_CHARS )); then
  echo "（输出较长，仅显示末尾约 ${MAX_OUTPUT_CHARS} 字节，完整内容见 ${LOG_FILE}）"
  tail -c "$MAX_OUTPUT_CHARS" "$LOG_FILE"
else
  cat "$LOG_FILE"
fi
echo
echo "---- pi-task 结束：模型 ${MODEL}${THINKING:+ (${THINKING})} · 模式 $([[ $MODE == edit ]] && echo 修改 || echo 只读) · 用时 ${ELAPSED}s · 退出码 ${CODE} ----"

if [[ "$MODE" == "edit" ]]; then
  AFTER_STATUS="$(git status --short 2>/dev/null || true)"
  if [[ "$AFTER_STATUS" != "$BEFORE_STATUS" ]]; then
    echo "工作区变化（调用方必须审查 git diff 并跑测试后才算完成）："
    git diff --stat 2>/dev/null | tail -n 20 || true
    git status --short 2>/dev/null | head -n 30 || true
  else
    echo "工作区没有变化。"
  fi
fi

if (( CODE == 124 )); then
  echo "pi 在 ${TIMEOUT_SEC} 秒内未完成，已强制结束。可拆小任务或调大 --timeout 后重试。" >&2
elif (( CODE != 0 )) && grep -qiE "quota|resource.?exhausted|rate.?limit|429" "$LOG_FILE"; then
  echo "看起来 Ultra 独立额度已用完或被限流，请停止重试，按上方提示的恢复时间再用。" >&2
fi

prune_logs
prune_sessions
exit "$CODE"
