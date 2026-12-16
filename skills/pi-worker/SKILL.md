---
name: pi-worker
description: Delegate a self-contained coding subtask to the local Pi coding agent signed in with a Google AI Ultra plan (Gemini 4, a separate monthly allowance), to save the calling tool's own quota (agy, Claude Code or Codex). 把完整的编码子任务交给本机已用 Google AI Ultra 登录的 Pi（Gemini 4 独立月度额度）执行，节省当前工具（agy / Claude Code / Codex）自身额度。Use when the user says "let pi do it", "use the Ultra allowance", "save quota", or when quota is tight and the task is broad read-only analysis, long log/code investigation, code review, or rule-based batch edits.
---

# pi-worker

Pi is the official Pi coding agent installed on this machine and signed in with a Google AI Ultra plan. Its allowance is separate from agy's, Claude Code's and Codex's.
**Always call Pi through the bundled script, never run `pi -p` directly** — the script adds a sign-in preflight, a timeout, read-only by default, and output truncation.

pi 是本机安装的官方 Pi 编程代理，已用 Google AI Ultra 计划登录，额度与 agy、Claude Code、Codex 互不相干。
**一律通过本 skill 自带的脚本调用，不要直接运行 `pi -p`**（脚本负责登录预检、超时、默认只读、输出截断）。

Script / 脚本：`scripts/pi-task.sh` inside this skill's own folder（本 skill 目录下的 `scripts/pi-task.sh`，下文记作 `PI_TASK`）. Default locations / 默认位置：

| Tool / 工具 | Path / 路径 |
|---|---|
| agy | `~/.gemini/config/skills/pi-worker/scripts/pi-task.sh` |
| Claude Code | `~/.claude/skills/pi-worker/scripts/pi-task.sh` |
| Codex | `~/.agents/skills/pi-worker/scripts/pi-task.sh` |

Pi needs network access and writes to `~/.pi/` and `~/.cache/pi-task/`. If your tool runs commands in a sandbox (e.g. Codex, agy), the first attempt may fail; request elevated / sandbox-bypass permission and let the user approve.
Pi 需要联网，并会写入 `~/.pi/` 与 `~/.cache/pi-task/`。若当前工具在沙箱里执行命令（如 Codex、agy），首次调用可能失败，此时申请提升权限或绕过沙箱，由用户批准。

## When to use / 何时用
- Use: the user explicitly asks for Pi; or quota is tight and the task is broad read-only analysis, long log/code investigation, code review, or rule-based batch edits.
  用：用户明确要求交给 pi；或额度紧张，而任务是大范围只读分析、长日志/长代码排查、代码审查、按明确规则批量改写。
- Don't: projects with secrets, customer data or confidential code (the Ultra plan follows Google's Unpaid Services terms; prompts and responses may be logged and reviewed); tiny tasks; tasks that still need back-and-forth with the user.
  不用：含密钥、客户数据、保密代码的项目（Ultra 计划适用 Google 免费服务条款，提问与回复可能被记录和人工查看）；三两步就能做完的小事；需求还要和用户来回确认的任务。

## Steps / 步骤
1. **Write a self-contained brief / 写自包含的任务说明**：Pi cannot see this conversation. State the background, files or folders, goal, constraints (which files may change, never delete files, never commit), and the expected output ("only a change summary", or "list issues as file:line"). Hand over one complete subtask — do not use Pi as a back-and-forth text API.
   pi 看不到当前对话。写清背景、相关文件或目录、目标、约束（只改哪些文件、不删文件、不提交 git）和期望输出。一次交出一个完整子任务，不要把 pi 当一问一答的文本接口反复调用。
2. **Run inside the project, read-only by default / 在项目目录运行，默认只读**：
   ```bash
   cd <project> && PI_TASK "Read src/auth/ and list edge cases in token-expiry handling as file:line + one sentence"
   git diff | PI_TASK "Review this diff for bugs and edge cases, cite file:line"
   ```
3. **Add `--edit` only when the user asked for changes (git repos only) / 用户明确要求改代码时才加 `--edit`（仅限 git 仓库）**：
   ```bash
   PI_TASK --edit "Fix the out-of-bounds on empty arrays in src/parser.ts, touch only that file, then print a change summary"
   ```
4. **Model / 模型**：default `gemini-4-hydrogen` (everyday); `--model gemini-4-carbon` for hard problems; `--model gemini-4-neon` for fast light reasoning; optional `--thinking high`. Do not switch models mid-task. Timeout defaults to 600 s; use `--timeout 1200` for long tasks (max 1800).
   默认 Hydrogen（日常）；疑难用 Carbon；快速轻推理用 Neon；可加 `--thinking high`。同一任务不要中途换模型。超时默认 600 秒，长任务可设 1200（上限 1800）。
5. **One `--edit` task per folder at a time / 同一目录同时只跑一个 `--edit` 任务**，and never edit the same file as Pi concurrently. 不要和 pi 同时改同一文件。

## After it returns / 结果处理
- Treat Pi's output as a draft: verify key claims in the code yourself; after `--edit`, review `git diff` and run the project's tests before calling it done. Tell the user which parts Pi did and what you verified.
  pi 的结论只是参考：关键结论自己核实；`--edit` 之后必须自己看 `git diff`、跑测试，通过才算完成；汇报时说明哪些是 pi 做的、你核实了什么。
- Exit code 2 (sign-in missing or expired) → stop and ask the user to run `pi auth login google-ai-ultra` in an interactive terminal. Never sign in on their behalf.
  退出码 2：登录过期 → 停下，请用户在交互终端运行 `pi auth login google-ai-ultra`，不得代为登录。
- Quota exhausted or rate-limited → stop retrying and report the reset time. 额度用完或限流 → 停止重试，告知恢复时间。
- Exit code 124 (timeout) → split the task or raise `--timeout`; do not rerun unchanged. 超时 → 拆小任务或调大超时，不要原样重跑。
- Long output is truncated to the tail; the full log is in `~/.cache/pi-task/` (last 5 kept). Each call saves a Pi session whose ID starts with `pi-task-` (last 20 kept).
  输出过长时只回传末尾，完整日志在 `~/.cache/pi-task/`（保留 5 份）；每次调用保存一个以 `pi-task-` 开头的会话（保留 20 个）。

## Red lines / 红线
- Never route Pi through any gateway or proxy, and never install plugins that reuse agy's (Antigravity's) sign-in. Never hand any tool's credentials to Pi.
  不让任何网关或代理接管 pi，不安装借用 agy（Antigravity）登录的插件，不把任何工具的凭据交给 pi。
- Never run `pi auth login` / `logout` for the user. 不替用户执行 `pi auth login/logout`。
- Deleting files, committing, or downloading from the network still needs the user's approval, even when Pi does it.
  删除文件、提交 git、联网下载等操作，即使交给 pi，也要先征得用户同意。
