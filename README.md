# agy-pi-worker

**English** · [简体中文](README.zh-CN.md)

**Use your Google AI Ultra plan's separate Gemini 4 allowance from agy (Antigravity CLI), Claude Code and Codex — through Pi.**

![Three terminals delegating to Pi](docs/screenshots/agux-three-terminals.png)

> Above: agy, Claude Code and Codex side by side in an **Agux** split terminal, each handing a read-only task to Pi (Gemini 4 Carbon / Hydrogen / Neon) via the `pi-worker` skill and then verifying the result itself.

---

## What is this

A Google AI Ultra subscription includes a **separate monthly allowance** for Gemini 4 in third-party coding tools Google has approved — Pi is one of them. This repo provides one shared skill (`pi-worker`): agy, Claude Code or Codex only plan, delegate and verify, while Pi does the heavy reading, investigation, review and batch edits on the Ultra allowance, saving each tool's own quota.

![Architecture](docs/architecture.png)

> The diagram labels are in Chinese: ① your AI coding tool plans and verifies · ② `pi-worker` skill + guarded `pi-task.sh` · ③ the official Pi client · ④ local logs and sessions with retention limits · ⑤ Gemini 4 on the Ultra allowance, across the quota boundary.

| | agy · Claude Code · Codex | Pi + Google AI Ultra |
|---|---|---|
| Quota | Each tool's own quota | Separate monthly allowance |
| Role | Plan, delegate, verify | Execute subtasks |
| Sign-in | Their own | Pi's own official Google OAuth |

---

## Install with your AI agent

Paste this into agy, Claude Code or Codex and it will check your environment, install Pi and the skill, and run a smoke test — asking you before anything global and leaving the Google sign-in to you:

```text
Read https://raw.githubusercontent.com/kaizaoji/agy-pi-worker/main/INSTALL_FOR_AI.md and follow it to install agy-pi-worker.
```

Prefer to do it yourself? Follow the manual steps below.

---

## Compliance (read first)

- Google's pilot lets **individual Google AI Ultra subscribers** (and family plan managers) use a separate allowance in 7 tools: Amp, fx, Hermes Agent, omp, OpenClaw, OpenCode and **Pi**. **The pilot runs until 2027-01-09**; after that, follow Google's announcements. Workspace, business and Pro plans are not eligible.
- **Pi signs in with its own official Google OAuth.** This setup never touches any other tool's credentials and never goes through a gateway or proxy.
- **Don't** lend agy's (Antigravity's) or any other tool's sign-in to third-party tools or plugins, forward the Ultra allowance to other tools through a gateway, spoof client identities, or rotate several Ultra accounts to stack allowances. These risk account suspension.
- Privacy: requests on the Ultra plan follow Google's [Unpaid Services terms](https://ai.google.dev/gemini-api/terms#unpaid-services) — **prompts and responses may be logged and reviewed by humans.** Do not send projects containing secrets, customer data or confidential code.

---

## Prerequisites

- macOS or Linux with at least one of agy, Claude Code or Codex
- Node.js **22.19+** (`node --version`)
- A personal Google AI Ultra subscription

---

## Step 1: Install Pi

```bash
npm install -g --ignore-scripts @earendil-works/pi-coding-agent
pi --version
```

The official npm package, MIT licensed ([earendil-works/pi](https://github.com/earendil-works/pi)). The old `@mariozechner/pi-coding-agent` package is deprecated.

## Step 2: Sign in to Google AI Ultra

**Run this in an interactive terminal** (running it through an AI tool fails with "requires an interactive terminal"):

```bash
pi auth login google-ai-ultra
```

Your browser opens Google's consent page; pick the account with the Ultra plan and allow access. "Google AI Ultra plan connected" means success. **Google ends the sign-in every 7 days; sign in again when asked.**

## Step 3: Verify

```bash
pi auth check --provider google-ai-ultra          # prints ready
pi --list-models google-ai-ultra                  # Hydrogen / Neon / Carbon / 3.5 Flash-Lite
pi -p --model gemini-4-hydrogen "Introduce yourself in one sentence"
```

## Step 4: Install the skill

```bash
git clone https://github.com/kaizaoji/agy-pi-worker.git
cd agy-pi-worker
./install.sh                    # installs for every tool found on this machine
./install.sh --agy --claude     # or name tools: --agy --claude --codex --all
```

| Tool | Installed to |
|---|---|
| agy | `~/.gemini/config/skills/pi-worker/` |
| Claude Code | `~/.claude/skills/pi-worker/` |
| Codex | `~/.agents/skills/pi-worker/` |

The skill is **copied**. To update, `git pull` and run `./install.sh` again; to remove, `./install.sh --uninstall`. The script never overwrites or deletes a same-named folder you created, or a same-named symlink that points elsewhere.

> Why copy instead of symlink? agy's interactive mode refuses to read symlink targets outside the workspace ("Permission denied … hardcoded system protection boundary rule").

## Step 5: Use it in agy / Claude Code / Codex

Start any of the tools in a project and just ask for Pi in plain language:

```text
Use the pi-worker skill: have Pi (gemini-4-carbon) review install.sh read-only and explain the most important edge case in three sentences.
```

| Tool | Invoke explicitly | On first run |
|---|---|---|
| agy | Say "use the pi-worker skill …" | Asks permission to run the script (it prunes old logs); choose 1 or 2 |
| Claude Code | `/pi-worker …` | Runs directly in auto mode |
| Codex | `$pi-worker …` | The sandbox blocks network by default; approve the elevation request |

The screenshot above shows all three running for real in one Agux window: agy had Carbon review `install.sh`, and it found a genuine symlink-handling bug (since fixed); Claude Code had Hydrogen summarize `pi-task.sh`'s safeguards; Codex had Neon summarize the skill's rules. Each tool verified Pi's output itself.

---

## Optional: quota-saving prompt

```text
[Quota-saving mode] From now on you only plan, delegate, verify and report. Hand token-heavy reading, analysis and
coding to Pi via the pi-worker skill (gemini-4-hydrogen by default, gemini-4-carbon for hard problems). Write
self-contained briefs; avoid reading large files yourself and verify with git diff and tests; stop and tell me on
expired sign-in, exhausted quota or timeout instead of retrying; ask before deleting files, committing or
downloading; do tiny tasks yourself.
```

---

## Script options

`<skill folder>/scripts/pi-task.sh [options] "<task>"`

| Option | Description |
|---|---|
| (default) | Read-only: only read / grep / find / ls tools, MCP off |
| `--edit` | Allow edits and commands, **git repos only** |
| `--model <m>` | `gemini-4-hydrogen` (default) · `gemini-4-neon` · `gemini-4-carbon` · `gemini-3.5-flash-lite` |
| `--thinking <level>` | `off` · `minimal` · `low` · `medium` · `high` · `xhigh` · `max` |
| `--timeout <sec>` | Default 600, range 30–1800 |
| stdin | `git diff \| pi-task.sh "review"`: appended as context |

Exit codes: `0` success · `2` not signed in or expired · `3` bad option or environment · `124` timeout.

## Safety design

- **Sign-in preflight**: runs `pi auth check` first and prints a re-login hint instead of hanging.
- **Timeout kills the whole process group**, so nothing is left behind.
- **Read-only by default; edits only inside git repos**, reviewable and revertible with `git diff`.
- **Output truncation**: only the last ~12 KB is returned; full logs live in `~/.cache/pi-task/` (last 5 kept).
- **Session retention**: each call saves a Pi session prefixed `pi-task-` (last 20 kept); your own interactive Pi sessions are never touched.
- **Atomic install**: staged in a temp folder, so failures leave nothing half-done and never report false success.
- **Never signs in, switches accounts or forwards requests.**

## Checking usage

- Pi's footer shows the model, context and usage; `/session` shows token stats.
- **The remaining monthly allowance is not exposed** by Google; Pi stops and shows Google's message and reset time when it runs out.
- The allowance is shared by all 7 pilot tools.

---

## FAQ

**agy says reading SKILL.md is denied (Permission denied … protection boundary)**
The skill was installed as a symlink; reinstall with `./install.sh` (copy mode).

**The first run fails in agy / Codex (PATH not found or sandbox blocks network)**
Pi needs network access and writes to `~/.pi/`. agy retries without the sandbox in auto mode; in Codex, approve the elevation request.

**Exit code 2 / sign-in not ready**
Run `pi auth login google-ai-ultra` in an interactive terminal.

**Quota exhausted / 429**
Stop retrying and wait for the reset time Pi shows, or switch Pi to a paid Gemini API key.

**How do I pin Pi's default model for interactive use?**
Set `"defaultProvider": "google-ai-ultra"` and `"defaultModel": "gemini-4-hydrogen"` in `~/.pi/agent/settings.json`.

---

## Repository layout

```text
agy-pi-worker/
├── install.sh                         # install or remove (agy · Claude Code · Codex)
├── skills/pi-worker/
│   ├── SKILL.md                       # the shared skill
│   └── scripts/pi-task.sh             # guarded entry point
└── docs/
    ├── architecture.html / .png       # diagram drawn by Pi + Gemini 4 Neon
    └── screenshots/                   # real screenshots in Agux (redacted)
```

## License

[MIT](LICENSE) © 2026 Kaizaoji

This project is not affiliated with Google, Antigravity, Pi, Anthropic or OpenAI. Pilot terms may change; Google's announcements take precedence.
