---
name: pi-worker
description: Delegate a self-contained coding subtask to the local Pi coding agent signed in with a Google AI Ultra plan (Gemini 4 on a separate monthly allowance), to save the calling tool's own quota (agy, Claude Code or Codex). Use when the user asks to hand work to Pi, use the Ultra allowance or save quota — or when quota is tight and the task is broad read-only analysis, long log or code investigation, code review, or rule-based batch edits. Also triggers on 让 pi 做, 用 Ultra 额度, 省额度.
---

# pi-worker

Pi is the official Pi coding agent installed on this machine and signed in with a Google AI Ultra plan. Its allowance is separate from that of agy, Claude Code and Codex.

**Always call Pi through the bundled script, never run `pi -p` directly.** The script adds a sign-in preflight, a timeout, read-only mode by default and output truncation.

The script is `scripts/pi-task.sh` inside this skill's own folder (referred to as `PI_TASK` below). Default locations:

| Tool | Path |
|---|---|
| agy | `~/.gemini/config/skills/pi-worker/scripts/pi-task.sh` |
| Claude Code | `~/.claude/skills/pi-worker/scripts/pi-task.sh` |
| Codex | `~/.agents/skills/pi-worker/scripts/pi-task.sh` |

Pi needs network access and writes to `~/.pi/` and `~/.cache/pi-task/`. If your tool runs commands in a sandbox (for example Codex or agy), the first attempt may fail; request elevated or sandbox-bypass permission and let the user approve it.

## When to use

- **Use** when the user explicitly asks for Pi, or when quota is tight and the task is broad read-only analysis, long log or code investigation, code review, or rule-based batch edits.
- **Don't use** for projects with secrets, customer data or confidential code (the Ultra plan follows Google's Unpaid Services terms, so prompts and responses may be logged and reviewed), for tiny tasks, or for tasks that still need back-and-forth with the user.

## Steps

1. **Write a self-contained brief.** Pi cannot see this conversation. State the background, the files or folders involved, the goal, the constraints (which files may change, never delete files, never commit) and the expected output, such as "only a change summary" or "list issues as file:line". Hand over one complete subtask; do not use Pi as a back-and-forth text API.
2. **Run it inside the project, read-only by default:**
   ```bash
   cd <project> && PI_TASK "Read src/auth/ and list edge cases in token-expiry handling as file:line plus one sentence"
   git diff | PI_TASK "Review this diff for bugs and edge cases, citing file:line"
   ```
3. **Add `--edit` only when the user asked for changes** (git repositories only):
   ```bash
   PI_TASK --edit "Fix the out-of-bounds access on empty arrays in src/parser.ts, touch only that file, then print a change summary"
   ```
4. **Pick a model.** `gemini-4-hydrogen` is the default for everyday work; use `--model gemini-4-carbon` for hard problems and `--model gemini-4-neon` for fast, light reasoning. `--thinking high` is optional. Do not switch models mid-task. The timeout defaults to 600 seconds; use `--timeout 1200` for long tasks (maximum 1800).
5. **Run one `--edit` task per folder at a time**, and never edit the same file as Pi concurrently.

## After it returns

- Treat Pi's output as a draft. Verify key claims against the code yourself; after `--edit`, review `git diff` and run the project's tests before calling the work done. Tell the user which parts Pi did and what you verified.
- **Exit code 2** (sign-in missing or expired): stop and ask the user to run `pi auth login google-ai-ultra` in an interactive terminal. Never sign in on their behalf.
- **Quota exhausted or rate-limited:** stop retrying and report the reset time.
- **Exit code 124** (timeout): split the task or raise `--timeout`; do not rerun it unchanged.
- Long output is truncated to its tail; the full log is in `~/.cache/pi-task/` (the latest 5 are kept). Each call saves a Pi session whose ID starts with `pi-task-` (the latest 20 are kept).

## Red lines

- Never route Pi through a gateway or proxy, never install plugins that reuse agy's (Antigravity's) sign-in, and never hand any tool's credentials to Pi.
- Never run `pi auth login` or `pi auth logout` for the user.
- Deleting files, committing or downloading from the network still needs the user's approval, even when Pi does it.
