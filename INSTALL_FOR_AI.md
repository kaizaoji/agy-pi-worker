# Install agy-pi-worker — instructions for an AI agent

You are an AI coding agent (agy, Claude Code, Codex or similar) and the user has asked you to install **agy-pi-worker** by following this file. Work through the steps in order. The procedure is idempotent: if a step is already done, verify it and move on.

## Ground rules

- **Talk to the user in the language they use with you.** Keep updates short and plain.
- **Ask before installing anything global.** Step 3 installs an npm package globally; get an explicit yes first.
- **Never sign in on the user's behalf.** `pi auth login` must be run by the user in an interactive terminal. Do not try to automate it, and never read, print or copy credential files (`~/.pi/agent/auth.json`).
- **Do not overwrite anything the user owns.** If the installer reports that it skipped a folder or symlink, report it; do not delete or force anything.
- **Change nothing outside this procedure.** Do not edit shell profiles, other skills, tool settings or unrelated files.
- **If your commands run in a sandbox,** network access and writes to `~/.pi/`, `~/.cache/` and the skills folders may be blocked. Request elevated or sandbox-bypass permission and let the user approve it; do not look for workarounds.
- **Stop and report** if a check fails in a way this file does not cover.

## Step 1 — Check the environment

Run these read-only checks and keep the results:

```bash
uname -s
node --version 2>/dev/null || echo "node: missing"
command -v git >/dev/null && echo "git: ok" || echo "git: missing"
command -v pi >/dev/null && pi --version || echo "pi: missing"
for d in ~/.gemini ~/.claude ~/.codex ~/.agents; do [ -d "$d" ] && echo "found: $d"; done
```

- The OS must be macOS (`Darwin`) or Linux. Otherwise stop and tell the user it is not supported.
- Node.js must be **22.19 or newer** and `git` must exist. If not, stop and tell the user what to install; do not install Node or git yourself.
- `~/.gemini` means agy is present, `~/.claude` means Claude Code, and `~/.codex` or `~/.agents` means Codex. If none is found, ask the user which tools they want the skill installed for.

## Step 2 — Explain the plan and get consent

Before changing anything, tell the user in two or three sentences:

- Pi will use their **personal Google AI Ultra** allowance through Pi's own official Google sign-in. It is a pilot that runs until **2027-01-09**, and Workspace, business and Pro plans are not eligible.
- Requests on that plan follow Google's Unpaid Services terms, so **prompts and responses may be logged and reviewed by humans**; projects with secrets or confidential code should not be sent to Pi.
- What you are about to install: the npm package `@earendil-works/pi-coding-agent` (only if `pi` is missing) and the `pi-worker` skill for the tools found in Step 1.

Continue only after the user agrees.

## Step 3 — Install Pi (skip if `pi --version` already works)

```bash
npm install -g --ignore-scripts @earendil-works/pi-coding-agent
pi --version
```

If the install fails with a permissions error, stop and show the user the error. Do not use `sudo` unless the user explicitly asks you to.

## Step 4 — Get the repository

Use `~/.local/share/agy-pi-worker` unless the user names another folder:

```bash
REPO="${XDG_DATA_HOME:-$HOME/.local/share}/agy-pi-worker"
if [ -d "$REPO/.git" ]; then
  git -C "$REPO" pull --ff-only
else
  mkdir -p "$(dirname "$REPO")" && git clone https://github.com/kaizaoji/agy-pi-worker.git "$REPO"
fi
```

If `git pull --ff-only` fails because the folder has local changes, stop and ask the user; do not discard their changes.

## Step 5 — Install the skill

```bash
cd "$REPO" && ./install.sh
```

With no options, the installer copies the skill into every tool it detects:

| Tool | Location |
|---|---|
| agy | `~/.gemini/config/skills/pi-worker/` |
| Claude Code | `~/.claude/skills/pi-worker/` |
| Codex | `~/.agents/skills/pi-worker/` |

To limit it, pass `--agy`, `--claude`, `--codex` or `--all`. Read the output: every tool should say **Installed**. A **Skipped** line means a same-named folder or symlink already belongs to the user; report it and leave it alone. A non-zero exit code with a **failed** line means the folder is not writable; report the message.

## Step 6 — Make sure Pi is signed in

```bash
pi auth check --provider google-ai-ultra
```

- `ready`: continue to Step 7.
- Anything else: ask the user to open an interactive terminal and run the command below, choose the Google account that has the Ultra plan in the browser, and tell you when they see "Google AI Ultra plan connected". Then run the check again.

  ```bash
  pi auth login google-ai-ultra
  ```

## Step 7 — Smoke test

Run one short read-only task through the installed script for the tool you are running in (pick the matching path from the table in Step 5):

```bash
cd "$REPO" && ~/.claude/skills/pi-worker/scripts/pi-task.sh --timeout 300 "Read README.md and reply with one sentence describing what this repository does."
```

It should print one sentence followed by a closing line that starts with `---- pi-task` and shows the model, the mode, the elapsed time and exit code `0` (the closing line is in Chinese, for example `退出码 0` means exit code 0). Exit code `2` means the sign-in is not ready (go back to Step 6); `124` means a timeout; a quota or 429 message means the allowance is used up, so report the reset time and stop.

A timeout here does **not** mean the installation failed: Steps 3–6 already completed it. Google's side is sometimes slow or quietly throttled (requests hang without an error). Tell the user the skill is installed, that the smoke test timed out, and that they can try again later; do not retry in a loop.

## Step 8 — Report to the user

Tell the user, briefly:

1. What was installed and where (Pi version, skill locations, repository folder).
2. The smoke-test result.
3. **Start a new session in agy, Claude Code or Codex** so the skill is loaded, then ask for Pi in plain language, for example: "Use the pi-worker skill to have Pi review this diff read-only."
4. Reminders: Google asks for a new sign-in every 7 days (`pi auth login google-ai-ultra`); the remaining Ultra allowance cannot be queried; the pilot ends on 2027-01-09.

## Updating and uninstalling

- **Update:** `git -C "$REPO" pull --ff-only && "$REPO/install.sh"`
- **Uninstall the skill:** `"$REPO/install.sh" --uninstall` removes only the copies this installer created. Removing Pi itself (`npm uninstall -g @earendil-works/pi-coding-agent`) and the repository folder needs the user's explicit approval.
