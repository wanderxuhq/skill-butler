# skill-butler

把 2026 年 GitHub 热门开源盘点中选出的 **11 个 Agent 相关项目**整理成一套可重复执行的一键安装脚本，并附带一个内置元技能 **`skill-butler`（技能管家）**：自动扫描已安装的内置技能、生成各 Agent 的索引，在任务开始时帮你选对 skill；也可以在 Agent 里按需安装/更新任意skill-butler 组件（包括在项目内安装 OpenCode 版 ECC）。

- 仓库：`git@github.com:wanderxuhq/skill-butler.git`
- 内容来源：B 站视频《盘点 2026 年 GitHub 50 大开源项目》所选出的 11 项（#3、#5、#8、#9、#44、#16、#25、#34、#45、#49、#31）
- 设计原则：幂等可重跑、不需要 sudo、所有改动都可说明来源/可回退、只装官方渠道发布的内容

## 目录

- [特性](#特性)
- [环境要求](#环境要求)
- [快速开始](#快速开始)
- [交互式安装](#交互式安装)
- [命令行参数](#命令行参数)
- [目录结构](#目录结构)
- [包含的 11 个项目](#包含的-11-个项目)
- [安装后怎么用](#安装后怎么用)
- [内置元技能 skill-butler](#内置元技能-skill-butler)
  - [路由规则](#路由规则)
  - [索引与 catalog](#索引与-catalog)
  - [启动异步刷新](#启动异步刷新)
  - [自定义规则、常见流程与候选检索](#自定义规则常见流程与候选检索)
  - [Agent 内按需安装组件](#agent-内按需安装组件)
  - [项目级 ECC（OpenCode）](#项目级-eccopencode)
  - [状态检查与卸载](#状态检查与卸载)
- [各项目安装方式与落点](#各项目安装方式与落点)
- [常见问题与排错](#常见问题与排错)
- [安全说明](#安全说明)
- [开发与自测](#开发与自测)
- [已知边界](#已知边界)

## 特性

- **一键安装 11 个精选项目**：自动识别已安装的 Agent（Claude Code / Codex / OpenCode，兼顾 Gemini CLI / Cursor / GitHub Copilot），按各项目官方方式安装。
- **内置 `skill-butler` 元技能**：解决“装了太多 skill，不知道该用哪个”。按当前 Agent 读取已安装内置技能索引，自动选择 1 个主 skill + 最多 2 个有序后续；明确任务直接执行，有歧义才列候选追问。
- **索引启动时异步刷新**：Claude Code / Codex / OpenCode / Pi / DSH 启动时后台刷新，旧索引兜底、不阻塞；每个 Agent 独立 catalog，只列当前真正可见的已安装内置技能。
- **按需安装**：`agent-install.sh` 让 Agent 在对话里直接安装/更新任意内置项目（`ecc`、`graphify`、`archify`……），支持别名与分组。
- **OpenCode 版 ECC 项目级安装**：在项目内执行时自动识别项目并把 ECC 的 OpenCode 适配装到 `<项目>/.opencode/`，也支持 `--project <目录>` 指定。
- **可配置、可诊断、可卸载**：自定义路由规则文件、常见流程参考、本地候选检索、`--status` 状态检查、`--uninstall [--purge]` 精确清理。
- **交互式安装向导**：在终端直接运行 `./install.sh` 会依次询问安装到哪些 Agent、装哪些组件、是否装启动钩子、ECC 项目目录，确认后执行；脚本/Agent 环境仍保持非交互。

## 环境要求

- macOS / Linux / WSL（不支持原生 Windows shell；WSL/Git Bash 可用）
- `git`、`curl`
- **Node.js >= 22.13**（含 `npm` / `npx`；仅旧安装器/旧 skill-butler 运行时需要；自有 skill 套件开发用 `bin/skb`，不需要 Node 或 Rust）
- **Rust**：仅修改 `tools/skb/` 时需要；仓库里的 `bin/skb` 是预编译的 Linux aarch64 二进制，其他平台/架构用 `cargo build --release --manifest-path tools/skb/Cargo.toml` 重新生成并替换
- `uv`：缺失时安装脚本会自动安装（也可以用已有的 uv）
- OpenCode 版 ECC 首次安装还需要 `git`、`npm`、网络（会 `npm install` 并构建 ECC 插件；首次可能几分钟）
- 其余各项目所需的运行条件（如 `cargo`、浏览器等）见各项目官方说明

脚本不需要 `sudo`，所有内容都安装在当前用户目录下（`~/.agents`、`~/.claude`、`~/.codex`、`~/.config/opencode`、`~/.local`、各项目目录的 `.opencode/` 等）。

## 快速开始

```bash
git clone git@github.com:wanderxuhq/skill-butler.git
cd skill-butler
./install.sh
```

在交互式终端里直接运行 `./install.sh` 会进入**交互式安装向导**（见下一节）。带参数（`--only`、`--dry-run`、`--status` 等）或在非交互环境（管道、CI、Agent 调用）下，脚本不会提问：没有参数时直接安装 11 个项目 + 内置 `skill-butler`（共 12 个步骤），已安装的项目走官方更新/覆盖逻辑，可重复运行。

```bash
./install.sh -y        # 终端里也想跳过向导，直接默认安装全部
./install.sh -i        # 强制进入交互向导（支持从管道输入答案）
./install.sh --dry-run # 只看计划，不实际修改
./install.sh --list
```

**最小化开始**（例如只装 ECC + 元技能，并在当前项目里安装 OpenCode 版 ECC）：

```bash
# 在某个项目目录内执行
/path/to/skill-butler/install.sh --only ecc,skill-butler
```

运行产物不会写入仓库目录：

- 安装日志：`${XDG_STATE_HOME:-~/.local/state}/skill-butler/logs/run-<时间>/`（`latest` 指向最近一次；每个组件一份 `<id>.log`，汇总在 `results.tsv`）
- 安装缓存：仓库目录的 `.cache/`（下载的官方安装脚本 / uv 安装脚本等；已 gitignore）
- ECC 源码缓存：仓库目录的 `.cache/ecc/`（仅 OpenCode 版 ECC 首次安装时生成；可用 `SKILL_BUTLER_ECC_DIR` 覆盖）
- skill-butler runtime：`~/.local/share/skill-butler/`（刷新/检索/安装脚本与配置）

## 交互式安装

在终端运行 `./install.sh`（或 `./install.sh -i`）进入向导。每一步直接回车接受默认值，Ctrl-C 可随时取消：

1. **安装到哪些 Agent？**  
   默认使用检测到的 Agent（如 `claude-code,codex,opencode`）；也可以输入逗号分隔的列表：`claude-code,codex,opencode,gemini,cursor,github-copilot`。
2. **安装哪些组件？**  
   - `1` 全部（11 个项目 + skill-butler）[默认]
   - `2` 只装技能/插件（6 个技能/插件项目 + skill-butler）
   - `3` 只装软件/CLI（5 个工具/CLI 项目）
   - `4` 自定义：输入 id / `#排名` / 分组，如 `ecc,graphify,skill-butler`
3. **skill-butler 启动刷新钩子？**  
   默认安装（Claude/Codex/OpenCode/Pi/DSH；Codex 之后需在 `/hooks` 信任一次）。输入 `n` 则不装（等价 `--no-hooks`）。
4. **OpenCode 版 ECC 项目目录？**  
   当选择了 ECC 且包含 OpenCode 时出现。在项目目录内会默认使用当前项目；不在项目内则输入项目目录路径；输入 `skip`（或直接回车跳过）则不安装 OpenCode 版 ECC。
5. **汇总确认**：显示 Agent、组件、钩子、ECC 项目路径与模式，确认后执行；输入 `n` 取消。

管道/自动化场景可用 `printf` 喂答案（配合 `-i`）：

```bash
# 默认 Agent + 全部组件 + 装钩子 + 当前项目 + 确认
printf '\n\n\n\n\n' | ./install.sh -i
# 只装 skill-butler、不装钩子
printf 'opencode\n4\nskill-butler\nn\n\n' | ./install.sh -i
```

`-y/--yes` 会跳过向导（等价于非交互模式）。

## 命令行参数

```text
./install.sh [options]
```

### 安装与选择

| 参数 | 说明 |
|---|---|
| （无参数） | 交互式终端里进入交互向导；非交互环境直接安装 11 个项目 + 内置 `skill-butler` |
| `-i`, `--interactive` | 强制进入交互式安装向导（支持从管道输入答案；需要输入时按提示逐项回答） |
| `-y`, `--yes` | 跳过交互向导，直接按参数/默认全部安装（适合脚本与 Agent） |
| `--only <列表>` | 只安装指定项目；支持 id、`#排名`、排名、`skill`/`tool`、`skills`/`tools`；`--only skills` 会同时带上 `skill-butler`；内置元技能可用 `skill-butler`（别名 `meta`、`router`）单独指定 |
| `--skip <列表>` | 跳过指定项目；`--skip skill-butler` 不装元技能；`--skip all` 全部跳过 |
| `--agents <列表>` | 限定要安装到的 Agent：`claude-code`、`codex`、`opencode`、`gemini`、`cursor`、`github-copilot`（别名 `claude`、`copilot`）。显式指定时，skill-butler 启动钩子只装选中的 Claude/Codex/OpenCode，不再预置 Pi/DSH |
| `--project <目录>` | 指定项目目录，用于项目级组件（当前用于 OpenCode 版 ECC，写入 `<目录>/.opencode`）；不传时自动识别当前项目 |
| `--no-hooks` | 安装 `skill-butler` 但不写启动刷新钩子（并移除已有的 skill-butler 钩子），只靠安装时/手动刷新 |
| `--dry-run` | 只打印将执行的命令，不做任何修改 |
| `-v`, `--verbose` | 实时显示安装输出（默认只写日志） |

### 检查、卸载与帮助

| 参数 | 说明 |
|---|---|
| `--list` | 列出 11 个项目的 id、排名、类型、分类、仓库 |
| `--status`, `--doctor` | 只读状态检查：组件是否已装、skill-butler runtime、wrapper、catalog 数量、启动钩子、rules、最近刷新日志与待关注项 |
| `--uninstall` | 卸载 skill-butler：移除它的钩子、skill 目录和 runtime，保留用户其它配置、备份与 rules.md |
| `--purge` | 配合 `--uninstall`：同时删除 `.bak-skill-butler` 备份与 `rules.md` |
| `-h`, `--help` | 显示帮助 |

### 常用示例

```bash
./install.sh -i                            # 交互式向导
./install.sh -y                            # 不询问，直接装全部
./install.sh --only matt-skills,ponytail,graphify
./install.sh --only skills                 # 6 个技能/插件类 + 内置 skill-butler
./install.sh --only tools                  # 5 个软件/CLI 类
./install.sh --only skill-butler           # 只装/更新元技能
./install.sh --only skill-butler --no-hooks
./install.sh --only ecc                    # 在项目目录内执行 → 自动安装项目级 OpenCode 版 ECC
./install.sh --only ecc --project ./my-app # 指定项目目录
./install.sh --skip ecc,archify
./install.sh --skip skill-butler
./install.sh --agents claude-code,codex,opencode
./install.sh --uninstall --dry-run
./install.sh --uninstall --purge
```

## 目录结构

```text
skill-butler/
├── install.sh                       # 一键安装入口（11 个上游项目 + 旧版扫描式路由）
├── manifest.tsv                     # 11 项清单：id / 排名 / 类型 / 分类 / 仓库 / 安装函数
├── README.md                        # 本文件
├── bin/skb                          # Rust 开发 CLI 二进制（单文件；skill 开发不需要 Node/Rust）
├── tools/skb/                       # skb 的 Rust 源码 + cargo 测试（仅修改 skb 本身时需要）
├── skills/                          # 自有 skill 套件唯一手写真源（9 个核心 skill）
│   ├── skill-butler/SKILL.md        # 唯一路由入口（catalog 由 skb build 生成）
│   ├── coding-baseline/ clarify/ plan/ implement/
│   ├── diagnose/ review/ understand/ merge/
├── shared/                          # 跨 skill 共用的规则真源（编码基线 / 测试 / review 标准 / 深模块 / 领域建模）
├── dist/                            # build 产物（自包含技能目录 + 生成的 catalog；已忽略）
├── scripts/
│   ├── dev-link.sh                  # 开发模式：调用 bin/skb build 后软链 dist 技能到 Agent 目录
│   └── install-ecc-opencode.sh      # 项目级安装 ECC 的 OpenCode 适配
├── lib/
│   ├── common.sh                    # Agent 探测、环境检查、uv 安装、项目根识别、skills CLI 封装
│   ├── interactive.sh               # 交互式安装向导（Agent/组件/钩子/ECC 项目选择）
│   ├── skills.sh                    # 6 个技能/插件类项目的安装逻辑
│   ├── tools.sh                     # 5 个软件/CLI 类项目的安装逻辑
│   └── router.sh                    # skill-butler 的安装/刷新逻辑
├── router/                          # 元技能 skill-butler 源码
│   ├── SKILL.md                     # 精简路由协议（英文；要求用用户语言回复）
│   ├── references/
│   │   └── flows.md                 # 常见任务的有序 skill 链参考
│   ├── scripts/
│   │   ├── refresh-common.mjs       # launcher/worker 共用工具（readJson / 日志）
│   │   ├── refresh-launcher.mjs     # 启动启动器：去抖 + mkdir 锁 + detached 拉起 worker
│   │   ├── refresh-worker.mjs       # 扫描已安装内置技能，生成各 Agent catalog
│   │   ├── install-hooks.mjs        # 写入/合并/移除 Claude/Codex/OpenCode/Pi/DSH 启动钩子
│   │   ├── find.mjs                 # 本地候选检索
│   │   ├── status.mjs               # 状态检查
│   │   ├── uninstall.mjs            # 卸载
│   │   ├── agent-install.sh         # Agent 内按需安装入口
│   │   └── selftest.mjs             # 离线自测
│   └── hooks/                       # OpenCode / Pi / DSH 钩子模板
├── templates/
│   └── karpathy-CLAUDE.md           # Karpathy Skills 的单文件 CLAUDE.md 模板
├── .cache/                          # 安装脚本与 ECC 源码缓存（自动生成，已忽略）
└── .gitignore                       # 忽略本地产物（.cache/、logs/、.opencode/ 等）
```

> 安装日志写入 `~/.local/state/skill-butler/`，不再往仓库目录里的 `logs/` 写文件；缓存统一放在仓库的 `.cache/`（已忽略），不会进入 git。

## 自有 skill 套件（整合版）

把上游 59 个技能按工作阶段收敛成 9 个核心 skill（7 个业务 + `skill-butler` + 维护用 `merge`），源文件在 `skills/`，跨 skill 共用规则在 `shared/`。`tdd` 并入 `implement` 的 `test-first` 模式，原 `tdd` 名称保留为 alias。上游原文不做快照，版本变化交给 git；需要时可从 Git 历史或上游仓库回溯。

| skill | 模式 | 合并自（旧名作为 `aliases` 保留在 catalog 里） |
|---|---|---|
| `skill-butler` | 唯一路由入口 | 原 skill-butler；不再使用 `ask-matt` |
| `coding-baseline` | lite / full / ultra / off | `ponytail`、`karpathy-guidelines` |
| `clarify` | interview / docs / workflow | `grilling`（design-tree + frontier 整轮提问）、`grill-me`、`grill-with-docs`（+ domain-modeling）、`loop-me`（+ workflow 词汇） |
| `plan` | spec / tickets / wayfinder / triage | `to-spec`、`to-tickets`、`wayfinder`、`triage`（含状态机与 agent brief） |
| `implement` | task / spec / test-first（alias `tdd`） | `implement`、`implement-spec`、`tdd`（测试规则在 `shared/testing.md`） |
| `diagnose` | — | `diagnosing-bugs`（含 feedback loop / 假设 / 清理） |
| `review` | change / senior / repo / architecture | `code-review`、`ponytail-review`、`ponytail-audit`、`improve-codebase-architecture`；`codebase-design`/`domain-modeling` 并入 `shared/`，架构报告改用 Markdown |
| `understand` | graph / ask / explain / diff / domain / onboard | 轻量 prompt-only；dashboard/figma/knowledge/publish 因依赖脚本/API/云端已剔除 |
| `merge` | propose / apply（维护流程） | 无上游；只读检查外部 skill 后按“交付物”对比套件（分类规则见 `skills/merge/references/classification.md`），用 `clarify` interview（frontier 轮次）和用户讨论分类，确认后改 `skills/`、`shared/`、`tests`，并用 `review` change 模式以 proposal 为 Spec 轴自查 |

未进入这套核心集的上游 skill（archify、handoff、docs/写作、setup/脚本类等）仍保留在旧安装链路里，但不再进入自有 catalog；需要时可再加回。

### 维护流程（改 skill 后）

```bash
bin/skb lint                          # 静态校验：frontmatter、引用文件、孤立文件、别名/trigger 冲突
bin/skb build                         # 生成 dist/：自包含技能 + skill-butler/references/catalog.md
bin/skb doctor                        # 体检：lint、dist 是否最新、Agent 目录软链状态
./scripts/dev-link.sh                 # 可选：调用 skb build 并把 dist 技能软链到 Agent 目录
cargo test --manifest-path tools/skb/Cargo.toml   # 仅修改 skb 本身时跑 Rust 测试
```

- **唯一真源**：只改 `skills/` 和 `shared/`；`dist/`、`skill-butler/references/catalog.md` 都由 `bin/skb build` 生成，不手改。
- **模式不拆 skill**：新增模式写进对应 skill 的 `references/`，并在 `SKILL.md` 的 `modes` 里登记；跨 skill 共用的规则放 `shared/`，正文用 `references/shared/<file>` 引用，build 会把它复制进每个引用它的技能目录。
- **重命名兼容**：合并/改名时把旧名写进 `aliases`，catalog 会展示 `(aliases: ...)`；`bin/skb lint` 会检查别名与名称/trigger 的冲突。
- **吸收新 skill 用 `merge`**：不要直接把外部 skill 装成第二个重叠 skill；`skills/merge/SKILL.md` 规定先只读检查，按交付物套用 suite-fit 规则（流程约束并入 mode/shared、一次性工具/可视化默认拒收、新建 skill 必须证明独立交付物），用 `clarify` interview 的 frontier 轮次和你讨论分类；你确认方案后才改 `skills/`、`shared/`，改完跑 `bin/skb lint`、`bin/skb build`（已链接环境再跑 `bin/skb doctor`）并用 `review` change 模式（proposal 作为 Spec 轴）自查；不做上游快照（git 管版本），不自动提交或推送。
- **dev-link 安全**：只替换/创建本脚本自己指向 `dist/` 的软链；遇到同名真实目录或其它软链默认整体拒绝，加 `--force` 才先备份到 `<target>/.skill-butler-dev-backup/<时间戳>/` 再替换；重跑时会移除指向 `dist/` 但已不存在的旧软链（例如删掉的 skill）。脚本只负责 shell 文件操作，构建交给 `bin/skb`。
- **与旧版运行时的冲突**：旧版 `skill-butler` 运行时（`~/.local/share/skill-butler/`）的启动刷新会把扫描到旧 catalog 写回 `~/.agents/skills/skill-butler/references/catalog.md`。在正式切换到自有套件前，先卸掉旧运行时（`./install.sh --uninstall`，会保留上游已装技能；或至少移除 OpenCode 插件等刷新钩子），再执行 `dev-link.sh --force`；`install.sh` 目前尚未改成直接安装 `dist/`。

## 包含的 11 个项目

| 排名 | id | 项目 | 分类 | 类型 | 安装方式（脚本使用） |
|---|---|---|---|---|---|
| #3 | `matt-skills` | Matt 的 skills | 技能包与方法论 | skill | `npx skills add mattpocock/skills`，装到检测到的 Agent |
| #5 | `ecc` | ECC（Everything Claude Code） | 技能包与方法论 | 插件/配置 | Claude/Codex marketplace 插件 `ecc@ecc`；OpenCode 在项目内装到 `<项目>/.opencode/` |
| #8 | `karpathy-skills` | Karpathy Skills | 技能包与方法论 | skill | `npx skills add multica-ai/andrej-karpathy-skills`（Claude 已有同名插件时跳过 Claude） |
| #9 | `ponytail` | Ponytail | 技能包与方法论 | 插件 | Claude/Codex marketplace 插件；OpenCode `opencode plugin add @dietrichgebert/ponytail` |
| #44 | `spec-kit` | Spec Kit | 技能包与方法论 | CLI | `uv tool install --upgrade specify-cli` |
| #16 | `graphify` | Graphify | 上下文工程 | CLI + skill | `uv tool install --upgrade graphifyy`，再 `graphify install --platform <agent>` |
| #25 | `caveman` | Caveman | 上下文工程 | CLI + skill + 代理 | `npx @caveman-ai/cli@5.1.0 setup --yes`（官方安装器） |
| #34 | `archify` | Archify | 上下文工程 | skill | `npx skills add https://archify.si --skill archify --skill archify-pr` |
| #45 | `understand-anything` | Understand-Anything | 上下文工程 | 插件/skill | Claude：marketplace 插件；Codex/OpenCode/Gemini/VS Code Copilot：官方 `install.sh <platform>` |
| #49 | `rtk` | RTK | 上下文工程 | CLI + hooks | 官方 `install.sh` 安装到 `~/.local/bin`，再 `rtk init -g ...` |
| #31 | `agent-reach` | Agent-Reach | 数据与内容 | CLI + skill | `uv tool install --force` 官方 release zip，再 `agent-reach setup` |

> 另有内置组件 `skill-butler`（不计入 11 项）。

## 安装后怎么用

| 项目 | 触发方式 / 常用命令 |
|---|---|
| **skill-butler**（元技能） | 拿不准用哪个 skill 时说“用 skill-butler 看看该用哪个 skill”，或 `/skill-butler`（Codex/Pi 为 `$skill-butler`）；它读当前 Agent 的 catalog 后自动选 1 主 + 最多 2 后续 |
| Matt 的 skills | 在每个项目里先运行一次 `/setup-matt-pocock-skills`；之后用 `/grill-me`、`/grill-with-docs`、`/to-spec`、`/to-tickets`、`/tdd`、`/retro` 等（Codex 用 `$` 前缀） |
| ECC | 重启 Agent；Claude Code `/plugin list` 应看到 `ecc@ecc`，可用 `/ecc:configure-ecc`；Codex 可用 `$configure-ecc`；OpenCode 在安装过 ECC 的项目里打开，读取 `<项目>/.opencode/opencode.json` |
| Karpathy Skills | `/karpathy-guidelines`（Codex 为 `$karpathy-guidelines`）；也可把 `templates/karpathy-CLAUDE.md` 内容追加到项目的 `CLAUDE.md` / `AGENTS.md` |
| Ponytail | `/ponytail`（`lite`/`full`/`ultra`/`off`）、`/ponytail-review`、`/ponytail-audit`、`/ponytail-debt`、`/ponytail-gain`、`/ponytail-task-to-pr`；Codex 用 `$ponytail...` |
| Spec Kit | 项目目录内运行 `specify init <目录> --integration <你的 Agent>`（如 `claude` / `codex` / `copilot`，完整选项见 `specify init --help`），之后在 Agent 里 `/speckit-constitution`、`/speckit-specify`、`/speckit-plan`、`/speckit-tasks`、`/speckit-implement` |
| Graphify | 在项目里 `/graphify .`（Codex 为 `$graphify .`），之后用 `graphify query "问题"`、`graphify path A B`、`graphify explain 符号`；查看 `GRAPH_REPORT.md` |
| Caveman | 安装后自动生效；`caveman status` 查看模块，`stop caveman` 关闭；`caveman login` 可选开启 Auto 路由 |
| Archify | 对 Agent 说 `Use Archify to draw: Browser -> API -> Redis -> PostgreSQL`；或调用 `archify` / `archify-pr` skill 做架构图、流程图、时序图、架构诊断 |
| Understand-Anything | `/understand`、`/understand-dashboard`、`/understand-chat 问题`、`/understand-explain 文件`、`/understand-diff`；Codex 用 `$understand` |
| RTK | 重启 Agent 后自动拦截命令输出；`rtk gain` 看节省统计，`rtk discover` 找遗漏，`rtk bypass <命令>` 绕过压缩 |
| Agent-Reach | 直接让 Agent 去搜/读各平台（如“搜一下小红书上大家对 XX 的避坑评价”）；`agent-reach channels` 看渠道，`agent-reach add <channel>` 开启可选渠道 |

## 内置元技能 skill-butler

`skill-butler` 是skill-butler 内置的元技能（不计入 11 项），解决“skill 太多，不知道该用哪个”。它只路由**内置项目中、当前 Agent 可见且已安装**的技能；Superpowers、`novel-control-station`、`svg-logo-designer`、`skill-creator` 等非内置技能不会进入索引。

`SKILL.md` 及各参考文件用英文编写，但包含明确的 **Response language** 规则：**Agent 始终用用户使用的语言回复**（用户说中文就回中文，说英文就回英文）；候选列表、澄清问题、进度说明和最终回答都遵循用户语言，skill 名、命令、路径保持原样。

### 路由规则

优先级从高到低：

1. **用户点名**：明确说出 skill 或命令（如 `/tdd`、`$ponytail`）→ 直接用。
2. **项目约定**：项目 `AGENTS.md` / `CLAUDE.md` 的规定。
3. **自定义规则**：`~/.config/skill-butler/rules.md`（或 `$XDG_CONFIG_HOME/skill-butler/rules.md`）里的长期偏好。
4. **任务专用 skill > 通用流程 skill**：优先直接产出交付物的 skill（如画图用 `archify`、理解代码库用 `understand` / `graphify`）；同层只保留 1 个主 skill，并写一行“未选 X 的原因”。
5. **行为准则基线**：`ponytail` / `karpathy-guidelines` 对编码/修改/重构任务作为基线叠加，不占主 skill 名额。
6. **组合**：默认 1 个主 skill；任务明显分阶段时最多附加 2 个有序后续（参考 `references/flows.md`）。
7. **明确 vs 歧义**：明确任务直接执行；2–3 个相近候选无法区分时列候选和理由，只问一个澄清问题。
8. **不匹配**：说明没有匹配的内置技能，按普通对话继续。

### 索引与 catalog

- **作用域**：只列内置的 11 个项目带来的、**已安装且当前 Agent 可见**的技能；未安装项不进索引。
- **按 Agent 分开**：`catalog.claude-code.md`、`catalog.codex.md`、`catalog.opencode.md`、`catalog.pi.md`、`catalog.dsh.md`、`catalog.gemini.md`、`catalog.cursor.md`、`catalog.github-copilot.md`，以及无法识别 Agent 时的去重兜底 `catalog.md`。
- **每次重读**：`SKILL.md` 要求每次路由都重新读取当前 Agent 的 catalog，不复用上下文里的旧列表；简介超过 320 字会截断。
- **来源识别**：`refresh-worker.mjs` 使用 `~/.agents/.skill-lock.json` 的 source、插件缓存（Claude/Codex marketplace 插件、OpenCode Ponytail 插件）和内置项目独有技能名前缀；Matt / ECC 只认锁文件来源或明确插件路径，避免第三方同名 skill（如 `research`、`tdd`）混入。
- **禁用插件过滤**：Claude `settings.json` / `settings.local.json` 的 `enabledPlugins` 为 `false` 的插件、Codex `config.toml` 中 `[plugins."id"] enabled = false` 的插件不会进入 catalog。
- **去重**：同一 Agent 内同名 skill 只保留一个，优先级为插件 > Agent 专属目录 > 共享 `~/.agents/skills`。

### 启动异步刷新

安装/更新时同步生成一次索引；Agent 启动时在后台刷新，刷新期间继续用旧索引，新索引原子替换后下一次路由读取即生效：

| Agent | 刷新机制 |
|---|---|
| Claude Code | `~/.claude/settings.json` 合并 `hooks.SessionStart`（`async: true`） |
| Codex | `~/.codex/hooks.json` 合并 `SessionStart`（`async: true`）；**需在 Codex `/hooks` 信任一次** |
| OpenCode | `~/.config/opencode/plugins/skill-butler.js`，`setup` + `session.created` 时 detached 启动刷新 |
| Pi | `~/.pi/agent/extensions/skill-butler-refresh.ts`（`PI_CODING_AGENT_DIR` 可覆盖），监听 `session_start` |
| DSH | `$DSH_HOME/cordis.patch.yml`（默认 `~/.dsh/cordis.patch.yml`）追加插件条目，`apply` / `agent/created` 时刷新；不触碰 `~/.dsh1` |
| Gemini / Cursor / Copilot | 不接启动钩子，只在安装/更新时同步刷新 |

- Claude/Codex 钩子调用固定 wrapper `~/.local/share/skill-butler/refresh-hook.sh`，里面写死安装时的 node 绝对路径（不依赖非交互 shell 的 PATH）；node 升级后重跑 `./install.sh --only skill-butler` 更新 wrapper 即可，Codex 信任不会因 node 路径变化失效。
- 默认给五家装钩子；`--no-hooks` 跳过并移除 skill-butler 钩子；显式 `--agents claude-code,opencode` 只给选中的 Claude/Codex/OpenCode 装钩子并移除其余。
- 启动器有 2 分钟去抖和 `mkdir` 锁，同一时间只跑一个 worker；worker 用临时文件 + rename 原子替换，失败保留旧索引并写 `~/.local/share/skill-butler/logs/refresh.log`。

手动后台刷新（不等待）：

```bash
node "$HOME/.local/share/skill-butler/refresh-launcher.mjs" manual >/dev/null 2>&1 &
```

同步刷新：

```bash
node "$HOME/.local/share/skill-butler/refresh-worker.mjs"
```

### 自定义规则、常见流程与候选检索

**自定义规则**：安装时在 `~/.config/skill-butler/rules.md`（或 `$XDG_CONFIG_HOME`）生成模板（已存在不覆盖）。写入长期偏好，例如：

```markdown
# skill-butler custom routing rules
# - Prefer ponytail-review for code review (unless the user explicitly names code-review)
# - Always use archify for architecture diagrams; do not hand-write Mermaid
# - Use grill-with-docs first for ambiguous requirements
```

`--uninstall` 默认保留它，`--purge` 才会删除。

**常见流程**：安装后的 `references/flows.md` 提供参考链（只取当前 catalog 实际存在项）：需求澄清 → spec → tickets → implement → tdd → review → pr；bug 修复；跨会话任务；理解代码库；画图；审查；文档；交接；外部信息；等。

**候选检索**：catalog 很大（>120 个技能）或任务关键词明确时，可先跑 `find.mjs` 取 Top N 候选，节省 token：

```bash
node "$HOME/.local/share/skill-butler/find.mjs" --agent opencode "帮我画系统架构图"
node "$HOME/.local/share/skill-butler/find.mjs" --agent claude-code --limit 8 "review this PR"
```

支持英文关键词、中文二元切分和常见任务的中英提示词扩展；默认返回 5 条，只读本地文件，不调用模型。

### Agent 内按需安装组件

安装 skill-butler 后，runtime 中有 `agent-install.sh`。在 Agent 里说“安装 ECC / 装一下 Graphify / 更新 Agent-Reach”时，Agent 会直接运行：

```bash
bash "$HOME/.local/share/skill-butler/agent-install.sh" ecc
bash "$HOME/.local/share/skill-butler/agent-install.sh" graphify archify
bash "$HOME/.local/share/skill-butler/agent-install.sh" ecc --project /path/to/project
```

- 支持所有组件 id 与组：`skills`、`tools`、`all`。
- 常用别名：`understand` → `understand-anything`，`karpathy` → `karpathy-skills`，`matt` → `matt-skills`，`spec` → `spec-kit`，`reach` → `agent-reach`，`meta` → `skill-butler`。
- 透传选项：`--project <目录>`、`--dry-run`、`--agents`、`--no-hooks`、`-v/--verbose`。
- 本质是 → `install.sh --only <ids> [options]`；安装完成后会自动刷新 skill-butler 索引。
- 脚本通过 runtime `config.json` 里的 `packDir` 定位 skill-butler 仓库；也支持 `SKILL_BUTLER_PACK_DIR` 环境变量覆盖。

### 项目级 ECC（OpenCode）

ECC 在 OpenCode 中采用**项目级安装**：脚本把 ECC 的 OpenCode 适配装到当前项目的 `.opencode/`（不改全局 OpenCode 配置）。

```bash
# 方式 1：在项目目录内执行（自动识别 git 根 / 项目根）
cd /path/to/project
/path/to/skill-butler/install.sh --only ecc

# 方式 2：显式指定项目
/path/to/skill-butler/install.sh --only ecc --project /path/to/project

# 方式 3：让 Agent 安装
bash "$HOME/.local/share/skill-butler/agent-install.sh" ecc --project /path/to/project
```

- **项目识别**：当前目录在 git 仓库内时取仓库根；非 git 项目在当前目录有 `package.json` / `pyproject.toml` / `Cargo.toml` / `go.mod` / `Makefile` / `AGENTS.md` / `CLAUDE.md` 时取当前目录；否则需 `--project <目录>`。
- **过程**：`scripts/install-ecc-opencode.sh` 首次把 ECC 克隆到 `skill-butler/.cache/ecc`（即仓库 `.cache/ecc`，可用 `SKILL_BUTLER_ECC_DIR` 覆盖），执行 `npm install` 与 `npm run build:opencode`（首次可能几分钟，需要网络/git/node/npm），再以 `OPENCODE_CONFIG_DIR=<项目>/.opencode` 调官方 `install-apply.js --target opencode --profile full --enable-hooks`。
- **产物**：`<项目>/.opencode/opencode.json`、`commands/`、`agents/`、`skills/`、`dist/`、`ecc-install-state.json` 等（完整 profile 约 15MB）；OpenCode 在该项目打开时读取 `.opencode/opencode.json`。
- **不会触发**：没有检测到 OpenCode，或 `--agents` 显式排除了 `opencode` 时跳过；同时会照常安装 Claude Code / Codex 的全局 ECC 插件（如果检测到它们）。
- **说明**：官方 ECC 安装器可能在 `~/.claude/ecc/state.db` 写入状态库；这是上游行为。

### 状态检查与卸载

```bash
./install.sh --status              # 别名 --doctor
```

只读输出：11 个组件是否已装、skill-butler runtime 文件、wrapper、catalog 数量、Claude/Codex/OpenCode/Pi/DSH 钩子状态、rules 文件、最近刷新日志和需要关注项。

```bash
./install.sh --uninstall           # 移除 skill-butler 的钩子、skill 目录、runtime
./install.sh --uninstall --purge   # 同时删除 .bak-skill-butler 备份和 rules.md
./install.sh --uninstall --dry-run # 预览
```

卸载只移除 skill-butler 自己的条目，保留用户其它 hooks/插件配置（Ponytail / Caveman / RTK 等）。`--uninstall` 默认不删备份和 rules；`--purge` 才删。

## 各项目安装方式与落点

### 技能包 / 插件类

- **Matt 的 skills**（`mattpocock/skills`）  
  通过 `skills.sh` CLI 安装到 `~/.claude/skills/`、`~/.agents/skills/`（Codex/OpenCode 等共用）并写入 `.skill-lock.json`。官方也提供 Claude/Codex 自动更新插件；本包走更通用的 skills CLI 路线。
- **Karpathy Skills**（`multica-ai/andrej-karpathy-skills`）  
  实际 skill 名为 `karpathy-guidelines`。Claude Code 已装同名插件（如 `andrej-karpathy-skills@karpathy-skills`）时脚本跳过 Claude 的重复安装，只补其它 Agent。`templates/karpathy-CLAUDE.md` 是官方 `CLAUDE.md` 快照，可手动追加到项目。
- **Ponytail**（`DietrichGebert/ponytail`）  
  Claude/Codex/OpenCode 走官方插件，带常驻规则与 hooks；其它 Agent 用 skills CLI 只装 skills。**Codex 安装后需在 Codex 里执行 `/hooks` 并信任 ponytail 的 hooks**。
- **Archify**（`tt-a1i/archify`）  
  通过官方 skills 源 `https://archify.si` 安装 `archify` 与 `archify-pr`（复制模式）。
- **Understand-Anything**（`KnowifyLab/Understand-Anything`）  
  Claude Code 用官方 marketplace 插件；Codex/OpenCode/Gemini/VS Code Copilot 用官方 `install.sh`，仓库克隆到 `~/.understand-anything/repo`，skills 软链到 `~/.agents/skills/understand*`。Cursor 未自动配置（可 clone 仓库后由 Cursor 自动发现）。

### 软件 / CLI 类

- **Spec Kit**（`github/spec-kit`）  
  安装 CLI `~/.local/bin/specify`，不改现有项目。`specify init` 按项目初始化模板与 Agent 命令。`uv tool upgrade specify-cli` 更新。
- **Graphify**（`Graphify-Labs/graphify`，PyPI 包名双 y：`graphifyy`）  
  安装 `~/.local/bin/graphify` 并注册 `/graphify` 技能；首次在项目里 `/graphify .` 建图（输出 `graphify-out/`、`GRAPH_REPORT.md`）。Codex 并行抽取可选在 `~/.codex/config.toml` 的 `[features]` 加 `multi_agent = true`。
- **Caveman**（`JuliusBrussee/caveman`，固定 v5.1.0）  
  官方 `setup --yes`：全局 npm 安装 `caveman`/`cave`，下载签名二进制到 `~/.caveman/bin/`，写入各 Agent 配置与 `~/.config/opencode/plugins/caveman-native.js`，并启动本地代理；无需登录即可用压缩/skills，`caveman login` 启用 Auto 模型路由。只装 skill：`npx skills add JuliusBrussee/caveman -g`。
- **RTK**（`rtk-ai/rtk`）  
  安装 `~/.local/bin/rtk`，按 Agent 执行 `rtk init -g ...`：Claude 写 `PreToolUse` hook + `~/.claude/RTK.md`，Codex 写 `~/.codex/hooks.json` + `AGENTS.md`，OpenCode 写 `~/.config/opencode/plugins/rtk.ts`。Codex 首次需信任 hooks；官方沙箱 SQLite 权限问题（`~/.local/share/rtk`）若遇到按日志处理；确保 `~/.local/bin` 在 PATH 中。
- **Agent-Reach**（`Panniantong/Agent-Reach`）  
  只从官方 GitHub Release zip 安装（**不要装 PyPI 的同名包**），`agent-reach setup` 启用默认渠道（GitHub、YouTube、B站、V2EX、网页）并安装 `agent-reach` skill；小红书/Reddit/Twitter 等可选，`agent-reach add xiaohongshu` 按提示登录，登录态只留本机。安装报告在 `~/.agent-reach/installation-report.md`。个别渠道可能因网络/上游失败，重跑 `agent-reach setup` 或 `agent-reach update`。

## 常见问题与排错

- **新终端里 `specify` / `graphify` / `agent-reach` / `rtk` / `caveman` 找不到**  
  前四者在 `~/.local/bin`，`caveman` 在 npm 全局 bin。脚本运行时会自动把它们加到当前进程 PATH；新终端找不到时把下面两行加入 `~/.bashrc` / `~/.zshrc`：
  ```bash
  export PATH="$HOME/.local/bin:$PATH"
  export PATH="$(npm config get prefix)/bin:$PATH"
  ```
- **只想装一部分 / 重装某一个**  
  `./install.sh --only graphify -v`；id 用 `./install.sh --list` 查看。
- **Codex 里 hooks 不生效**  
  Ponytail / Caveman / RTK / skill-butler 等安装后，在 Codex 里执行 `/hooks` 并信任对应 hooks（Codex 要求显式信任）。skill-butler 的刷新钩子不信任时只会退化为安装时刷新，不影响已有索引。
- **ECC 在 OpenCode 里没生效**  
  必须在项目目录内安装（生成 `<项目>/.opencode/`），在该项目里启动 OpenCode；首次安装需要网络和几分钟构建；确认 `./install.sh --status` 或 `ls <项目>/.opencode/opencode.json`。不在项目内时用 `--project <目录>`。
- **skill-butler 索引没更新**  
  运行 `./install.sh --only skill-butler` 会同步重建索引；或后台触发 `refresh-launcher.mjs`；查看 `~/.local/share/skill-butler/logs/refresh.log` 与 `./install.sh --status`。
- **Claude Code / Codex / OpenCode 需要重启**  
  安装完成后重启对应 Agent（或开新会话）再使用斜杠命令。
- **各项目卸载**  
  - Claude Code 插件：`claude plugin uninstall <plugin>`
  - Codex 插件：`codex plugin remove <plugin>`
  - OpenCode 插件：`opencode plugin remove <package>`
  - skills CLI 装的 skills：`npx skills@latest remove <skill...> [-g]`
  - uv 工具：`uv tool uninstall specify-cli` / `graphifyy` / `agent-reach`
  - 全局 npm 工具：`npm uninstall -g @caveman-ai/cli`
  - RTK：`rtk init -g --uninstall`（按 Agent 分别执行）

## 安全说明

- 所有项目均从各自 GitHub 官方仓库 / 官方 npm 包 / 官方安装器安装；安装前可先 `--dry-run` 查看将执行的命令。
- 脚本**不需要也不应使用 sudo**；默认安装到当前用户目录。
- 安装脚本会修改各 Agent 的全局配置（插件、hooks、settings）；skill-butler 在改写 Claude/Codex/DSH 配置文件前会生成 `.bak-skill-butler` 备份，且合并时保留其它插件条目。
- ECC 的 OpenCode 安装会执行上游 `npm install` 与构建脚本；请确认信任 `affaan-m/ECC` 上游仓库。首次安装会在仓库 `.cache/ecc` 保留一份源码缓存（已 gitignore）。
- Agent-Reach 登录态只保存在本机；建议按需使用小号登录。
- 本仓库的安装脚本只做编排和索引，不收集数据；`skill-butler` 索引全部保存在本机。

## 开发与自测

```bash
# 自有 skill 套件（不需要 Node/Rust）
bin/skb lint
bin/skb build
bin/skb doctor

# 修改 skb 本身时（Rust 源码在 tools/skb/）
cargo test --manifest-path tools/skb/Cargo.toml
cargo build --release --manifest-path tools/skb/Cargo.toml
cp tools/skb/target/release/skb bin/skb

# shell 语法检查
bash -n install.sh lib/*.sh scripts/install-ecc-opencode.sh scripts/dev-link.sh router/scripts/agent-install.sh

# 旧安装链路（遗留，仍用 Node）：语法检查 + 离线自测
for f in router/scripts/*.mjs; do node --check "$f"; done
node router/scripts/selftest.mjs
# => selftest ok: 82 checks
```

旧安装链路自测覆盖：frontmatter 解析、去重、禁用插件过滤、非内置排除、hook 幂等/按 Agent 选择/移除、wrapper 脱离 PATH、worker 失败保留旧索引、launcher 去抖与锁、find 候选检索、status、uninstall/--purge、交互式向导（管道输入 + dry-run 不写文件）。`skb` 的 Rust 测试覆盖 frontmatter 解析、lint 冲突/引用/孤儿、build 递归 shared 复制与 drift 检查、inspect 重叠候选、list/show、doctor 软链检测。

## 已知边界

- **Pi / DSH 未真机启动验证**：本仓库测试环境没有 Pi、DSH 可执行文件；钩子按官方文档机制预置并做了静态/语法检查，首次在真机使用若遇版本差异需复核。DSH 的 `~/.dsh1` 不会被修改（只处理 `$DSH_HOME` 或 `~/.dsh`）。
- **Pi 本次会话技能扫描**：Pi 启动时扫描技能目录，新索引可在下一次路由读取，但**新装的 skill 本身**仍需 `/reload` 或下次启动才被 Pi 识别；DSH 有 watcher，新索引下一步即可见。
- **Codex hooks 信任**：hooks 定义变更后需重新 `/hooks` 信任；另外 Codex 版本过旧可能不支持相关事件。
- **Gemini / Cursor / GitHub Copilot**：不接启动刷新钩子，只在安装/更新时同步生成索引。
- **ECC OpenCode 首次安装**：依赖网络、`git`、`npm`，首次 `npm install` 可能数分钟；安装结果包含上游完整 profile（约 15MB），并可能在 `~/.claude/ecc/state.db` 写入状态。
- **上游版本漂移**：安装方式以各项目官方仓库 2026-12 的 README / 安装脚本为准；上游更新后命令或默认行为可能变化，遇到失败先看 `~/.local/state/skill-butler/logs/run-<时间>/<id>.log` 与各项目官方文档。
- **未包含**：本仓库只包含skill-butler 安装器与 skill-butler，不包含原视频 HTML、项目源码或各上游项目的许可证文件；各上游项目遵循各自协议。
