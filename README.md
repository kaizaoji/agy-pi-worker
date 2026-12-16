# agy-pi-worker

**在 Antigravity CLI（agy）里，用 Pi 调用 Google AI Ultra 的独立 Gemini 4 额度。**
**Use your Google AI Ultra plan's separate Gemini 4 allowance from inside Antigravity CLI (agy), through Pi.**

![架构图 / Architecture](docs/architecture.png)

> 中文在前，English follows each section.

---

## 这是什么 / What is this

agy 的周额度用完或吃紧时，Google AI Ultra 订阅还有一份**独立的月度额度**，可在 Google 官方允许的第三方编程工具中使用 Gemini 4，Pi 是其中之一。本仓库提供一个 agy skill（`pi-worker`）：agy 只负责理解需求、拆分任务和验收，把读代码、排查、审查、批量修改这类重活交给 Pi 去做，走的是 Ultra 的独立额度。

When agy's weekly quota runs low, a Google AI Ultra subscription also includes a **separate monthly allowance** for Gemini 4 in third-party coding tools that Google has approved — Pi is one of them. This repo provides an agy skill (`pi-worker`): agy only plans, delegates and verifies, while Pi does the heavy reading, investigation, review and batch edits on the Ultra allowance.

| | agy（Antigravity CLI） | Pi + Google AI Ultra |
|---|---|---|
| 额度 / Quota | agy 自身周额度 / agy's own weekly quota | Ultra 独立月度额度 / separate monthly allowance |
| 角色 / Role | 拆解、派发、验收 / plan, delegate, verify | 执行子任务 / execute subtasks |
| 登录 / Sign-in | agy 自己的登录 / agy's own | Pi 自己的 Google 官方授权 / Pi's own official Google OAuth |

---

## 合规说明（务必先读）/ Compliance (read first)

- Google 的试点允许**个人 Google AI Ultra 订阅者**（及家庭组付费主号）在 Amp、fx、Hermes Agent、omp、OpenClaw、OpenCode、**Pi** 共 7 款工具中使用独立额度，**试点至 2027-01-09**，之后的规则以 Google 公告为准。Workspace、企业版、Pro 计划不适用。
- **Pi 用它自己的 Google 官方授权直连**，本方案不碰 agy 的登录凭据，也不经过任何网关或代理。
- **不要这样做**：把 agy（Antigravity）的登录借给第三方工具或插件、通过网关转发 Ultra 额度给其他工具、伪装客户端身份、用多个 Ultra 账号轮换叠加额度。这些做法都有被封号的风险。
- 隐私：Ultra 计划下的请求适用 Google [Unpaid Services 条款](https://ai.google.dev/gemini-api/terms#unpaid-services)，**提问与回复可能被记录和人工查看**，含密钥、客户数据、保密代码的项目不要交给 Pi。

- Google's pilot lets **individual Google AI Ultra subscribers** (and family plan managers) use a separate allowance in 7 tools: Amp, fx, Hermes Agent, omp, OpenClaw, OpenCode and **Pi**. **The pilot runs until 2027-01-09**; after that, follow Google's announcements. Workspace, business and Pro plans are not eligible.
- **Pi signs in with its own official Google OAuth.** This setup never touches agy's credentials and never goes through a gateway or proxy.
- **Don't**: lend agy's (Antigravity's) sign-in to third-party tools or plugins, forward the Ultra allowance to other tools through a gateway, spoof client identities, or rotate several Ultra accounts to stack allowances. These risk account suspension.
- Privacy: requests on the Ultra plan follow Google's [Unpaid Services terms](https://ai.google.dev/gemini-api/terms#unpaid-services) — **prompts and responses may be logged and reviewed by humans.** Do not send projects containing secrets, customer data or confidential code.

---

## 前置条件 / Prerequisites

- macOS 或 Linux，已安装 agy（Antigravity CLI）/ macOS or Linux with agy installed
- Node.js **22.19+**（`node --version`）
- 个人 Google AI Ultra 订阅 / A personal Google AI Ultra subscription

---

## 步骤 1：安装 Pi / Step 1: Install Pi

```bash
npm install -g --ignore-scripts @earendil-works/pi-coding-agent
pi --version
```

官方 npm 包，MIT 开源（[earendil-works/pi](https://github.com/earendil-works/pi)）。旧包 `@mariozechner/pi-coding-agent` 已弃用。
The official npm package, MIT licensed ([earendil-works/pi](https://github.com/earendil-works/pi)). The old `@mariozechner/pi-coding-agent` package is deprecated.

## 步骤 2：登录 Google AI Ultra / Step 2: Sign in to Google AI Ultra

**必须在交互终端里运行**（例如「终端」App；在 AI 工具里代跑会报 "requires an interactive terminal"）：
**Run this in an interactive terminal** (e.g. Terminal.app; running it through an AI tool fails with "requires an interactive terminal"):

```bash
pi auth login google-ai-ultra
```

浏览器会打开 Google 授权页，选择订阅了 Ultra 的账号并允许。看到 "Google AI Ultra plan connected" 即成功。**Google 每 7 天要求重新登录一次。**
Your browser opens Google's consent page; pick the account with the Ultra plan and allow access. "Google AI Ultra plan connected" means success. **Google ends the sign-in every 7 days; sign in again when asked.**

## 步骤 3：验证 / Step 3: Verify

```bash
pi auth check --provider google-ai-ultra          # 输出 ready / prints ready
pi --list-models google-ai-ultra                  # Hydrogen / Neon / Carbon / 3.5 Flash-Lite
pi -p --model gemini-4-hydrogen "用一句话介绍你自己 / Introduce yourself in one sentence"
```

## 步骤 4：安装 skill / Step 4: Install the skill

```bash
git clone https://github.com/kaizaoji/agy-pi-worker.git
cd agy-pi-worker
./install.sh
```

skill 会被**复制**到 agy 的全局 skill 目录 `~/.gemini/config/skills/pi-worker/`。更新时 `git pull` 后再运行一次 `./install.sh`；卸载用 `./install.sh --uninstall`。
The skill is **copied** into agy's global skills folder `~/.gemini/config/skills/pi-worker/`. To update, `git pull` and run `./install.sh` again; to remove, `./install.sh --uninstall`.

> 为什么默认复制而不是软链接？agy 交互模式会拒绝读取指向工作区外的软链接目标（报 "Permission denied … hardcoded system protection boundary rule"）。
> Why copy instead of symlink? agy's interactive mode refuses to read symlink targets outside the workspace ("Permission denied … hardcoded system protection boundary rule").

## 步骤 5：在 agy 里使用 / Step 5: Use it inside agy

在任意项目目录启动 `agy`，直接用自然语言说要交给 pi：
Start `agy` in any project and just ask for Pi in plain language:

```text
用 pi-worker skill，让 pi 用 gemini-4-carbon 只读查看当前项目的根目录和 README，用三句话概括这个项目是做什么的。
Use the pi-worker skill: have Pi (gemini-4-carbon) review this project read-only and summarize it in three sentences.
```

**① agy 读取 skill 后请求运行权限**（脚本会清理超过 5 份的旧日志，所以 agy 会请你确认；选 2 可在本次对话内不再询问）：
**① After reading the skill, agy asks for permission** (the script prunes logs beyond the latest 5, so agy asks first; option 2 allows it for the rest of the conversation):

![agy 请求运行 pi-task.sh / agy asks to run pi-task.sh](docs/screenshots/agy-approve.png)

**② Pi（Gemini 4 Carbon，只读）完成任务，agy 核对后汇报**：
**② Pi (Gemini 4 Carbon, read-only) finishes; agy verifies and reports:**

![agy 汇报 Pi 的结果 / agy reports Pi's result](docs/screenshots/agy-result.png)

更多说法 / More examples:

```text
让 pi 审查一下这次的 git diff，指出潜在 bug，附文件:行号
Have Pi review the current git diff for bugs, citing file:line

交给 pi 把 src/utils 里的回调改成 async/await，改完你检查 diff 并跑测试
Hand Pi the refactor of callbacks in src/utils to async/await; then review the diff and run the tests yourself
```

---

## 可选：省额度模式提示词 / Optional: quota-saving prompt

把下面这段发给 agy，让它在本次对话里默认把重活交给 Pi：
Send this to agy to make delegation the default for the conversation:

```text
【省额度模式】从现在起你只负责理解需求、拆分任务、核实结果和汇报；读代码、分析、写代码这类费 token 的活，
通过 pi-worker skill 交给 pi（默认 gemini-4-hydrogen，疑难用 gemini-4-carbon）。任务说明要自包含；
你自己尽量不大段读文件，用 git diff 和测试核实；登录过期、额度用完、超时时停下来告诉我，不要自己重试；
删除文件、提交 git、联网下载前先问我；简单的事你直接做。

[Quota-saving mode] From now on you only plan, delegate, verify and report. Hand token-heavy reading, analysis and
coding to Pi via the pi-worker skill (gemini-4-hydrogen by default, gemini-4-carbon for hard problems). Write
self-contained briefs; avoid reading large files yourself and verify with git diff and tests; stop and tell me on
expired sign-in, exhausted quota or timeout instead of retrying; ask before deleting files, committing or
downloading; do tiny tasks yourself.
```

---

## 脚本参数 / Script options

`~/.gemini/config/skills/pi-worker/scripts/pi-task.sh [选项 / options] "<任务 / task>"`

| 参数 / Option | 说明 / Description |
|---|---|
| （默认 / default） | 只读：只开 read / grep / find / ls 工具，并关闭 MCP / Read-only: only read/grep/find/ls tools, MCP off |
| `--edit` | 允许修改文件和执行命令，**仅限 git 仓库** / Allow edits and commands, **git repos only** |
| `--model <m>` | `gemini-4-hydrogen`（默认 / default）· `gemini-4-neon` · `gemini-4-carbon` · `gemini-3.5-flash-lite` |
| `--thinking <level>` | `off` · `minimal` · `low` · `medium` · `high` · `xhigh` · `max` |
| `--timeout <秒/sec>` | 默认 600，范围 30–1800 / default 600, 30–1800 |
| 管道 / stdin | `git diff \| pi-task.sh "审查 / review"`：附加为上下文 / appended as context |

退出码 / Exit codes：`0` 成功 / success · `2` 未登录或登录过期 / not signed in or expired · `3` 参数或环境错误 / bad option or environment · `124` 超时 / timeout。

## 防护设计 / Safety design

- **登录预检**：先运行 `pi auth check`，过期时给出重新登录提示，不会卡在交互登录上。/ **Sign-in preflight**: runs `pi auth check` first and prints a re-login hint instead of hanging.
- **超时整组结束**：pi 放在独立进程组，超时连同子进程一起结束，不留残留进程。/ **Timeout kills the whole process group**, so nothing is left behind.
- **默认只读、改动限 git 仓库**：改动可用 `git diff` 审查与回滚。/ **Read-only by default; edits only inside git repos**, reviewable and revertible with `git diff`.
- **输出截断**：只回传末尾约 12 KB，完整日志在 `~/.cache/pi-task/`（保留最近 5 份）。/ **Output truncation**: only the last ~12 KB is returned; full logs live in `~/.cache/pi-task/` (last 5 kept).
- **会话保留上限**：每次调用保存一个 `pi-task-` 开头的 Pi 会话（保留最近 20 个），不会清理你手动使用 Pi 的会话。/ **Session retention**: each call saves a Pi session prefixed `pi-task-` (last 20 kept); your own interactive Pi sessions are never touched.
- **不登录、不切号、不转发**：脚本从不代替你登录，也不接触任何其他工具的凭据。/ **Never signs in, switches accounts or forwards requests**, and never touches other tools' credentials.

## 查看用量 / Checking usage

- Pi 交互界面底部状态栏显示当前模型、上下文与本次用量；`/session` 查看会话 token 统计。/ Pi's footer shows the model, context and usage; `/session` shows token stats.
- **剩余月度额度目前无法查询**：Google 未公开该数字；用完时 Pi 会停下并显示 Google 的提示与恢复时间。/ **The remaining monthly allowance is not exposed** by Google; Pi stops and shows Google's message and reset time when it runs out.
- Ultra 独立额度由 7 款试点工具共用。/ The allowance is shared by all 7 pilot tools.

---

## 常见问题 / FAQ

**agy 说读取 SKILL.md 被拒绝（Permission denied … protection boundary）**
用软链接安装导致，改用默认的复制安装：`./install.sh`。
**agy says reading SKILL.md is denied** — caused by a symlink install; reinstall with the default copy mode: `./install.sh`.

**agy 第一次运行脚本失败，提示 binary location is missing from the restricted environment PATH**
agy 的受限沙箱里 PATH 不含 npm 全局目录，而 Pi 还需要联网和写自己的配置。agy 在 auto 模式下会自动改用绕过沙箱重试；其他模式下按提示批准即可。
**The first run fails with "binary location is missing from the restricted environment PATH"** — agy's sandbox PATH lacks npm's global bin, and Pi also needs network access and its own config folder. In auto mode agy retries without the sandbox; in other modes, approve when asked.

**退出码 2 / 提示登录未就绪**：在交互终端运行 `pi auth login google-ai-ultra`。
**Exit code 2**: run `pi auth login google-ai-ultra` in an interactive terminal.

**提示额度用完或 429**：停止重试，等待 Pi 显示的恢复时间；或在 Pi 中改用付费 Gemini API Key（按量计费）。
**Quota exhausted / 429**: stop retrying and wait for the reset time Pi shows, or switch Pi to a paid Gemini API key.

**交互使用 Pi 时如何固定默认模型？** 在 `~/.pi/agent/settings.json` 中设置 `"defaultProvider": "google-ai-ultra"` 与 `"defaultModel": "gemini-4-hydrogen"`。
**Pin Pi's default model for interactive use**: set `"defaultProvider": "google-ai-ultra"` and `"defaultModel": "gemini-4-hydrogen"` in `~/.pi/agent/settings.json`.

---

## 仓库结构 / Repository layout

```text
agy-pi-worker/
├── install.sh                         # 安装 / 卸载 skill / install or remove the skill
├── skills/pi-worker/
│   ├── SKILL.md                       # agy 读取的 skill 说明 / the skill agy reads
│   └── scripts/pi-task.sh             # 带防护的调用入口 / guarded entry point
└── docs/
    ├── architecture.html / .png       # 架构图（由 Pi + Gemini 4 Neon 绘制）/ diagram drawn by Pi + Gemini 4 Neon
    └── screenshots/                   # agy 实机截图（已打码）/ real agy screenshots (redacted)
```

## 许可证 / License

[MIT](LICENSE) © 2026 Kaizaoji

本项目与 Google、Antigravity、Pi 官方无关联；试点规则可能变化，请以 Google 官方公告为准。
This project is not affiliated with Google, Antigravity or Pi. Pilot terms may change; Google's announcements take precedence.
