# agy-pi-worker

[English](README.md) · **简体中文**

**在 agy（Antigravity CLI）、Claude Code、Codex 里，用 Pi 调用 Google AI Ultra 的独立 Gemini 4 额度。**

![三个终端同时调用 Pi](docs/screenshots/agux-three-terminals.png)

> 上图：在 **Agux** 终端里分屏运行 agy、Claude Code、Codex，三者各自通过 `pi-worker` skill 把只读任务交给 Pi（Gemini 4 Carbon / Hydrogen / Neon），再自行核实结果。

---

## 这是什么

Google AI Ultra 订阅包含一份**独立的月度额度**，可在 Google 官方允许的第三方编程工具中使用 Gemini 4，Pi 是其中之一。本仓库提供一个通用 skill（`pi-worker`）：agy、Claude Code、Codex 只负责理解需求、拆分任务和验收，把读代码、排查、审查、批量修改这类重活交给 Pi，走 Ultra 的独立额度，省下各工具自己的额度。

![架构图](docs/architecture.png)

| | agy · Claude Code · Codex | Pi + Google AI Ultra |
|---|---|---|
| 额度 | 各自原有额度 | Ultra 独立月度额度 |
| 角色 | 拆解、派发、验收 | 执行子任务 |
| 登录 | 各自的登录 | Pi 自己的 Google 官方授权 |

---

## 让 AI 一键安装

把下面这句话发给 agy、Claude Code 或 Codex，它会检查环境、安装 Pi 和 skill 并试跑一次；安装全局依赖前会先征求你的同意，Google 登录由你本人完成：

```text
阅读 https://raw.githubusercontent.com/kaizaoji/agy-pi-worker/main/INSTALL_FOR_AI.md 并按其中的说明安装 agy-pi-worker。
```

想自己动手？按下面的手动步骤操作即可。

---

## 合规说明（务必先读）

- Google 的试点允许**个人 Google AI Ultra 订阅者**（及家庭组付费主号）在 Amp、fx、Hermes Agent、omp、OpenClaw、OpenCode、**Pi** 共 7 款工具中使用独立额度，**试点至 2027-01-09**，之后的规则以 Google 公告为准。Workspace、企业版、Pro 计划不适用。
- **Pi 用它自己的 Google 官方授权直连**；本方案不碰任何其他工具的登录凭据，也不经过网关或代理。
- **不要这样做**：把 agy（Antigravity）或其他工具的登录借给第三方工具或插件、通过网关把 Ultra 额度转发给其他工具、伪装客户端身份、用多个 Ultra 账号轮换叠加额度。这些做法都有封号风险。
- 隐私：Ultra 计划下的请求适用 Google [Unpaid Services 条款](https://ai.google.dev/gemini-api/terms#unpaid-services)，**提问与回复可能被记录和人工查看**，含密钥、客户数据、保密代码的项目不要交给 Pi。

---

## 前置条件

- macOS 或 Linux，已安装 agy、Claude Code、Codex 中的至少一个
- Node.js **22.19+**（`node --version`）
- 个人 Google AI Ultra 订阅

---

## 步骤 1：安装 Pi

```bash
npm install -g --ignore-scripts @earendil-works/pi-coding-agent
pi --version
```

官方 npm 包，MIT 开源（[earendil-works/pi](https://github.com/earendil-works/pi)）。旧包 `@mariozechner/pi-coding-agent` 已弃用。

## 步骤 2：登录 Google AI Ultra

**必须在交互终端里运行**（在 AI 工具里代跑会报 "requires an interactive terminal"）：

```bash
pi auth login google-ai-ultra
```

浏览器会打开 Google 授权页，选择订阅了 Ultra 的账号并允许，看到 "Google AI Ultra plan connected" 即成功。**Google 每 7 天要求重新登录一次。**

## 步骤 3：验证

```bash
pi auth check --provider google-ai-ultra          # 输出 ready
pi --list-models google-ai-ultra                  # Hydrogen / Neon / Carbon / 3.5 Flash-Lite
pi -p --model gemini-4-hydrogen "用一句话介绍你自己"
```

## 步骤 4：安装 skill

```bash
git clone https://github.com/kaizaoji/agy-pi-worker.git
cd agy-pi-worker
./install.sh                    # 自动安装到本机已有的工具
./install.sh --agy --claude     # 或只装指定工具：--agy --claude --codex --all
```

| 工具 | 安装位置 |
|---|---|
| agy | `~/.gemini/config/skills/pi-worker/` |
| Claude Code | `~/.claude/skills/pi-worker/` |
| Codex | `~/.agents/skills/pi-worker/` |

skill 以**复制**方式安装；更新时 `git pull` 后再运行一次 `./install.sh`，卸载用 `./install.sh --uninstall`。脚本不会覆盖或删除你自己维护的同名目录，也不会动指向别处的同名软链接。

> 为什么复制而不是软链接？agy 交互模式会拒绝读取指向工作区外的软链接目标（"Permission denied … hardcoded system protection boundary rule"）。

## 步骤 5：在 agy / Claude Code / Codex 里使用

在任意项目目录启动工具，用自然语言说要交给 pi 即可：

```text
用 pi-worker skill，让 pi 用 gemini-4-carbon 只读审查本仓库的 install.sh，找出最值得注意的一个边界问题，用三句话说明。
```

| 工具 | 点名调用 | 首次运行时 |
|---|---|---|
| agy | 直接说「用 pi-worker skill …」 | 会请求运行权限（脚本会清理旧日志），选 1 或 2 |
| Claude Code | `/pi-worker …` | auto 模式下直接执行 |
| Codex | `$pi-worker …` | 沙箱默认禁网，按提示批准提升权限 |

上方截图就是这三种方式在同一个 Agux 窗口里的真实运行结果：agy 让 Carbon 审查 `install.sh` 并真的找出了一个软链接处理问题（已修复）；Claude Code 让 Hydrogen 总结 `pi-task.sh` 的安全防护；Codex 让 Neon 总结 skill 的使用规则。三家都在 Pi 返回后自行核对了出处。

---

## 可选：省额度模式提示词

```text
【省额度模式】从现在起你只负责理解需求、拆分任务、核实结果和汇报；读代码、分析、写代码这类费 token 的活，
通过 pi-worker skill 交给 pi（默认 gemini-4-hydrogen，疑难用 gemini-4-carbon）。任务说明要自包含；
你自己尽量不大段读文件，用 git diff 和测试核实；登录过期、额度用完、超时时停下来告诉我，不要自己重试；
删除文件、提交 git、联网下载前先问我；简单的事你直接做。
```

---

## 脚本参数

`<skill 目录>/scripts/pi-task.sh [选项] "<任务>"`

| 参数 | 说明 |
|---|---|
| （默认） | 只读：只开 read / grep / find / ls 工具，并关闭 MCP |
| `--edit` | 允许修改文件和执行命令，**仅限 git 仓库** |
| `--model <m>` | `gemini-4-hydrogen`（默认）· `gemini-4-neon` · `gemini-4-carbon` · `gemini-3.5-flash-lite` |
| `--thinking <level>` | `off` · `minimal` · `low` · `medium` · `high` · `xhigh` · `max` |
| `--timeout <秒>` | 默认 600，范围 30–1800 |
| 管道 | `git diff \| pi-task.sh "审查"`：附加为上下文 |

退出码：`0` 成功 · `2` 未登录或登录过期 · `3` 参数或环境错误 · `124` 超时。

## 防护设计

- **登录预检**：先运行 `pi auth check`，过期时给出重新登录提示，不会卡在交互登录上。
- **超时整组结束**：pi 放在独立进程组，超时连同子进程一起结束。
- **默认只读、改动限 git 仓库**：改动可用 `git diff` 审查与回滚。
- **输出截断**：只回传末尾约 12 KB，完整日志在 `~/.cache/pi-task/`（保留最近 5 份）。
- **会话保留上限**：每次调用保存一个 `pi-task-` 开头的 Pi 会话（保留最近 20 个），不清理你手动使用 Pi 的会话。
- **安装原子化**：先在临时目录准备好再替换，失败不留半成品、不报假成功。
- **不登录、不切号、不转发。**

## 查看用量

- Pi 交互界面底部状态栏显示当前模型、上下文与本次用量；`/session` 查看会话 token 统计。
- **剩余月度额度目前无法查询**，用完时 Pi 会停下并显示 Google 的提示与恢复时间。
- Ultra 独立额度由 7 款试点工具共用。

---

## 常见问题

**agy 说读取 SKILL.md 被拒绝（Permission denied … protection boundary）**
说明 skill 是软链接安装的，用 `./install.sh` 重新以复制方式安装。

**agy / Codex 第一次运行脚本失败（PATH 找不到或沙箱禁网）**
Pi 需要联网并写 `~/.pi/`。agy 在 auto 模式下会自动绕过沙箱重试；Codex 按提示批准提升权限即可。

**退出码 2 / 提示登录未就绪**
在交互终端运行 `pi auth login google-ai-ultra`。

**提示额度用完或 429**
停止重试，等待 Pi 显示的恢复时间；或在 Pi 中改用付费 Gemini API Key。

**交互使用 Pi 时如何固定默认模型？**
在 `~/.pi/agent/settings.json` 中设置 `"defaultProvider": "google-ai-ultra"` 与 `"defaultModel": "gemini-4-hydrogen"`。

---

## 仓库结构

```text
agy-pi-worker/
├── install.sh                         # 安装 / 卸载（agy · Claude Code · Codex）
├── skills/pi-worker/
│   ├── SKILL.md                       # 三家共用的 skill 说明
│   └── scripts/pi-task.sh             # 带防护的调用入口
└── docs/
    ├── architecture.html / .png       # 架构图（由 Pi + Gemini 4 Neon 绘制）
    └── screenshots/                   # Agux 实机截图（已打码）
```

## 许可证

[MIT](LICENSE) © 2026 Kaizaoji

本项目与 Google、Antigravity、Pi、Anthropic、OpenAI 官方无关联；试点规则可能变化，请以 Google 官方公告为准。
