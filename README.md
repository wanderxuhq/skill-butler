# Agent 懒人包（2026 GitHub 50 精选 11 项）

把 `已选项目清单.md` 里的 11 个项目整理成一个目录：**该装 skill 的装 skill，该装软件/CLI 的装软件**，并提供一个幂等的一键安装脚本。

> 来源：`2026年GitHub50大开源项目盘点.html` 中选出的 11 项：
> #3、#5、#8、#9、#44（技能包与方法论）；#16、#25、#34、#45、#49（上下文工程）；#31（数据与内容）。
> 安装方式以各项目官方仓库 2026-12 的 README/安装脚本为准。

## 一键安装

```bash
cd /root/projects/lab/agent-lazy-pack
chmod +x install.sh
./install.sh
```

默认会检测本机已安装的 Agent（Claude Code / Codex / OpenCode，兼顾 Gemini CLI / Cursor / GitHub Copilot）并把 11 项 + **内置元技能 `skill-butler`（技能管家）** 全部装好。**不需要 sudo**，所有内容都装在当前用户目录下。

常用参数：

```bash
./install.sh --list                 # 查看 11 个项目的 id / 分类 / 仓库
./install.sh --dry-run              # 只打印将执行的命令，不改系统
./install.sh --only matt-skills,ponytail,graphify
./install.sh --only skills          # 只装 6 个技能/插件类 + 内置 skill-butler
./install.sh --only tools           # 只装 5 个软件/CLI 类
./install.sh --only skill-butler    # 只装内置元技能（别名 meta / router）
./install.sh --only skill-butler --no-hooks   # 只装元技能，不写启动刷新钩子
./install.sh --only ecc --project /path/to/project   # 给指定项目安装 OpenCode 版 ECC（写入 <项目>/.opencode）
./install.sh --only ecc             # 在项目目录内执行时，自动识别当前项目并安装 OpenCode 版 ECC
./install.sh --status               # 查看组件/运行时/钩子/catalog/日志状态（别名 --doctor）
./install.sh --uninstall            # 卸载 skill-butler（保留其它插件配置与备份）
./install.sh --uninstall --purge    # 连 .bak-skill-butler 备份和自定义 rules.md 一起删
./install.sh --skip skill-butler    # 不装内置元技能
./install.sh --skip ecc,archify
./install.sh --agents claude-code,codex,opencode   # 显式 --agents 时启动钩子只装选中的 Claude/Codex/OpenCode
./install.sh -v                     # 实时显示安装输出（默认写日志）
```

运行要求：macOS / Linux / WSL，`git`、`curl`、**Node.js >= 22.13**（含 npm/npx）。`uv` 缺失时脚本会自动安装。

脚本可重复运行：已安装的会走官方更新/覆盖逻辑，不会重复堆叠配置。每次运行的日志在 `logs/run-<时间>/`，`logs/latest` 指向最近一次；每个项目一份 `<id>.log`，汇总在 `results.tsv`。

## 目录结构

```text
agent-lazy-pack/
├── install.sh                 # 一键安装入口（支持 --only / --skip / --dry-run 等）
├── manifest.tsv               # 11 项清单：id、排名、类型、分类、仓库、安装函数
├── README.md                  # 本文件
├── scripts/
│   └── install-ecc-opencode.sh  # 项目级安装 ECC 的 OpenCode 适配（克隆/构建/写入项目 .opencode）
├── lib/
│   ├── common.sh              # Agent 探测、环境检查、uv 安装、skills CLI 封装
│   ├── skills.sh              # 6 个技能/插件类项目的安装逻辑
│   ├── tools.sh               # 5 个软件/CLI 类项目的安装逻辑
│   └── router.sh              # 内置元技能 skill-butler 的安装/刷新逻辑
├── router/                    # 自建元技能源码
│   ├── SKILL.md               # 精简路由协议（不含全量技能列表）
│   ├── references/
│   │   └── flows.md           # 常见任务的有序 skill 链参考
│   ├── scripts/
│   │   ├── refresh-common.mjs    # launcher/worker 共用的小工具（readJson / 日志）
│   │   ├── refresh-launcher.mjs  # 启动刷新启动器：去抖 + 锁 + detached 拉起 worker
│   │   ├── refresh-worker.mjs    # 扫描已安装懒人包技能，生成各 Agent catalog
│   │   ├── install-hooks.mjs     # 写入/合并/移除 Claude/Codex/OpenCode/Pi/DSH 启动钩子
│   │   ├── find.mjs              # 候选检索：按任务描述给当前 Agent catalog 打分取 Top N
│   │   ├── status.mjs            # 只读状态检查（doctor）
│   │   ├── uninstall.mjs         # 卸载 skill-butler（--purge 连备份/规则一起删）
│   │   ├── agent-install.sh      # Agent 内按需安装/更新组件（ecc/graphify/...）
│   │   └── selftest.mjs          # 离线自测
│   └── hooks/                 # OpenCode / Pi / DSH 钩子模板
├── templates/
│   └── karpathy-CLAUDE.md     # Karpathy Skills 的单文件 CLAUDE.md 模板
├── .cache/                    # 运行中缓存的官方安装脚本（自动生成）
└── logs/                      # 每次运行的日志与结果（自动生成）
```

## 11 个项目装了什么、怎么装

| 排名 | id | 项目 | 类型 | 官方安装方式（脚本使用） |
|---|---|---|---|---|
| #3 | `matt-skills` | Matt 的 skills | skill | `npx skills add mattpocock/skills`，装到检测到的 Agent |
| #5 | `ecc` | ECC（Everything Claude Code） | 插件/配置 | Claude/Codex marketplace 插件 `ecc@ecc`；OpenCode 在项目内安装项目级适配到 `<项目>/.opencode/` |
| #8 | `karpathy-skills` | Karpathy Skills | skill | `npx skills add multica-ai/andrej-karpathy-skills`（Claude 已装同名插件时跳过 Claude） |
| #9 | `ponytail` | Ponytail | 插件 | Claude / Codex marketplace 插件；OpenCode `opencode plugin add @dietrichgebert/ponytail` |
| #44 | `spec-kit` | Spec Kit | CLI | `uv tool install --upgrade specify-cli` |
| #16 | `graphify` | Graphify | CLI + skill | `uv tool install --upgrade graphifyy`，再 `graphify install --platform <agent>` |
| #25 | `caveman` | Caveman | CLI + skill + 代理 | `npx @caveman-ai/cli@5.1.0 setup --yes`（官方安装器，装 CLI/技能/hooks/本地代理） |
| #34 | `archify` | Archify | skill | `npx skills add https://archify.si --skill archify --skill archify-pr` |
| #45 | `understand-anything` | Understand-Anything | 插件/skill | Claude：marketplace 插件；Codex/OpenCode/Gemini/VS Code Copilot：官方 `install.sh <platform>` |
| #49 | `rtk` | RTK | CLI + hooks | 官方 `install.sh` 装到 `~/.local/bin`，再 `rtk init -g ...` |
| #31 | `agent-reach` | Agent-Reach | CLI + skill | `uv tool install --force` 官方 release zip，再 `agent-reach setup` |

## 安装后怎么用（速查）

| 项目 | 触发方式 / 常用命令 |
|---|---|
| skill-butler（元技能） | 拿不准用哪个 skill 时直接说“用 skill-butler 看看该用哪个 skill”，或点 `/skill-butler`（Codex/Pi 为 `$skill-butler`）；它读当前 Agent 的 catalog 后自动选 1 主 + 最多 2 后续 |
| Matt 的 skills | 在每个项目里先运行一次 `/setup-matt-pocock-skills`；之后用 `/grill-me`、`/grill-with-docs`、`/to-spec`、`/to-tickets`、`/tdd`、`/retro` 等（Codex 用 `$` 前缀） |
| ECC | 重启 Agent；Claude Code 里 `/plugin list` 应看到 `ecc@ecc`，可用 `/ecc:configure-ecc`；Codex 可用 `$configure-ecc`；OpenCode 在安装过 ECC 的项目里打开，读取 `<项目>/.opencode/opencode.json`（含 commands/agents/skills/插件） |
| Karpathy Skills | 直接用 `/karpathy-guidelines`（Codex 为 `$karpathy-guidelines`）或让 Agent 按该 skill 编码；也可把 `templates/karpathy-CLAUDE.md` 内容追加到项目的 `CLAUDE.md` / `AGENTS.md` |
| Ponytail | `/ponytail`（`lite` / `full` / `ultra` / `off`）、`/ponytail-review`、`/ponytail-audit`、`/ponytail-debt`、`/ponytail-gain`、`/ponytail-task-to-pr`；Codex 用 `$ponytail...` |
| Spec Kit | 进入项目目录运行 `specify init <目录> --integration <你的 Agent>`（如 `claude` / `codex` / `copilot`，完整选项见 `specify init --help`），然后在 Agent 里 `/speckit-constitution`、`/speckit-specify`、`/speckit-plan`、`/speckit-tasks`、`/speckit-implement` |
| Graphify | 在项目里 `/graphify .`（Codex 为 `$graphify .`），之后用 `graphify query "问题"`、`graphify path A B`、`graphify explain 符号`；查看 `GRAPH_REPORT.md` |
| Caveman | 安装后自动生效；`caveman status` 查看模块，`stop caveman` 关闭；`caveman login` 可选开启 Auto 路由 |
| Archify | 对 Agent 说：`Use Archify to draw: Browser -> API -> Redis -> PostgreSQL`；或调用 `archify` / `archify-pr` skill 做架构图、流程图、时序图、架构诊断 |
| Understand-Anything | `/understand`、`/understand-dashboard`、`/understand-chat 问题`、`/understand-explain 文件`、`/understand-diff`；Codex 用 `$understand` |
| RTK | 重启 Agent 后自动拦截命令输出；`rtk gain` 看节省统计，`rtk discover` 找遗漏，`rtk bypass <命令>` 绕过压缩 |
| Agent-Reach | 直接让 Agent 去搜/读各平台（如“搜一下小红书上大家对 XX 的避坑评价”）；`agent-reach channels` 看渠道，`agent-reach add <channel>` 开启可选渠道（小红书、Reddit 等） |

## 内置元技能 skill-butler（技能管家）

解决“装了太多 skill，不知道该用哪个”的入口。工作名 `skill-butler`；它是懒人包内置组件（不计入 11 个项目清单）。

- **作用域**：只路由懒人包 11 个项目带来的、**已安装且当前 Agent 可见**的技能；不含 Superpowers、`novel-control-station`、`svg-logo-designer`、`skill-creator` 等非懒人包技能，也不列未安装项。
- **SKILL.md 只放协议**：判断当前 Agent → 读取 `references/catalog.<agent>.md` → 按“用户点名 > 项目 `AGENTS.md`/`CLAUDE.md` 约定 > 自定义 `rules.md` > 任务专用 skill > 通用流程 skill > 行为准则基线”选择 1 个主 skill + 最多 2 个有序后续；明确任务直接执行，2–3 个相近候选时列候选问一句，没有匹配就按普通对话处理。Ponytail / Karpathy guidelines 默认作编码基线叠加，不占主 skill 名额。
- **自定义路由规则**：安装时在 `~/.config/skill-butler/rules.md`（或 `$XDG_CONFIG_HOME`）生成模板（已存在不覆盖）。写“优先用 X 不用 Y”等长期偏好，路由前读取；`--uninstall` 默认保留，`--purge` 删除。
- **常见任务链**：`references/flows.md` 提供有序链参考（需求澄清 → spec → tickets → implement → tdd → review → pr；理解代码库；画图；审查；交接等），只按当前 catalog 实际存在项取用。
- **候选检索**：`node "$HOME/.local/share/agent-lazy-pack/find.mjs" --agent <当前Agent> "<任务描述>"`（`--limit N` 可调，默认 5）按关键词/中英提示词给 catalog 打分，catalog 大时省 token；只读本地文件，不需要模型。
- **状态检查**：`./install.sh --status`（或 `--doctor`）只读输出：11 个组件安装状态、runtime 文件、wrapper、catalog 数量（opencode/claude-code/codex）、Claude/Codex/OpenCode/Pi/DSH 钩子、rules 文件、最近刷新日志与需要关注项。
- **卸载**：`./install.sh --uninstall` 只移除 skill-butler 自己的钩子、skill 目录、runtime；保留用户其它 hooks/插件配置、备份和 rules。`--uninstall --purge` 再删 `.bak-skill-butler` 备份和 rules.md；支持配合 `--dry-run` 预览。
- **Agent 内按需安装组件**：安装 skill-butler 后 runtime 里会有 `agent-install.sh`。在 Agent 里说“安装 ECC”“装一下 Graphify”时，Agent 会直接运行：
  ```bash
  bash "$HOME/.local/share/agent-lazy-pack/agent-install.sh" ecc
  bash "$HOME/.local/share/agent-lazy-pack/agent-install.sh" graphify archify
  bash "$HOME/.local/share/agent-lazy-pack/agent-install.sh" ecc --project /path/to/project
  ```
  支持所有懒人包 id / 组（`skills`、`tools`、`all`）与常用别名（`understand`、`karpathy`、`matt`、`spec`、`reach`、`meta`）；它只是把调用转成 `install.sh --only ...`，支持 `--dry-run`、`--agents`、`--no-hooks`、`-v`。`config.json` 会记录 `packDir` 供脚本定位懒人包。
- **catalog 随时重读**：主 SKILL.md 每次路由都重新读取 catalog 文件，不依赖上下文里缓存的旧列表；技能简介超过 320 字会截断，避免索引过大。
- **安装落点**：
  - 技能本体：`~/.agents/skills/skill-butler/`（Codex / OpenCode / Pi / DSH / Gemini / Copilot 共享读取）+ `~/.claude/skills/skill-butler/`（Claude Code）；检测到 Cursor 时另装 `~/.cursor/skills/skill-butler/`。
  - 刷新运行时：`~/.local/share/agent-lazy-pack/`（`refresh-common.mjs`、`refresh-launcher.mjs`、`refresh-worker.mjs`、`install-hooks.mjs`、`find.mjs`、`status.mjs`、`uninstall.mjs`、`agent-install.sh`、`hooks/`、`config.json`、`state.json`、`refresh-hook.sh`、`dsh-plugin.mjs`、`logs/refresh.log`）。
  - 每个目录下的 `references/` 包含 `catalog.claude-code.md`、`catalog.codex.md`、`catalog.opencode.md`、`catalog.pi.md`、`catalog.dsh.md`、`catalog.gemini.md`、`catalog.cursor.md`、`catalog.github-copilot.md` 和兜底 `catalog.md`。
- **索引怎么生成**：`refresh-worker.mjs` 扫描已安装的懒人包技能；来源识别用 `~/.agents/.skill-lock.json` 的 source、插件缓存（Claude/Codex marketplace 插件、OpenCode Ponytail 插件）和懒人包独有技能名模式（Archify / Karpathy / Ponytail / Understand-Anything / Graphify / Agent-Reach 等）；Matt / ECC 只认锁文件来源或插件路径，避免第三方同名技能（如 `research`、`tdd`）混入。Claude/Codex 中被 `enabledPlugins` 或 `[plugins."id"] enabled=false` 禁用的插件不会进入 catalog。同一 Agent 内同名 skill 去重，优先原生插件来源（插件 > Agent 专属目录 > 共享 `.agents/skills`）。
- **启动异步刷新（旧索引兜底）**：
  - 默认给 Claude/Codex/OpenCode/Pi/DSH 五家装启动钩子。`--no-hooks` 不装（并移除已有的 skill-butler 钩子，仅靠安装时/手动刷新）；显式 `--agents claude-code,codex,opencode` 等时只给选中的 Claude/Codex/OpenCode 装钩子，不再预置 Pi/DSH。
  - Claude Code：`~/.claude/settings.json` 合并 `hooks.SessionStart`，`async: true`，不阻塞启动。
  - Codex：`~/.codex/hooks.json` 合并 `SessionStart`，`async: true`；**需要进 Codex `/hooks` 信任一次**（钩子命令只引用固定路径 `~/.local/share/agent-lazy-pack/refresh-hook.sh`，路径不变则信任长期有效）。
  - Claude/Codex 的钩子调用固定 wrapper `refresh-hook.sh`，里面写死安装时的 node 绝对路径（不依赖非交互 shell 的 PATH）；node 升级后重跑 `./install.sh` 更新 wrapper 即可，Codex 信任不会失效。
  - OpenCode：`~/.config/opencode/plugins/skill-butler.js`，在插件 `setup` 和 `session.created` 事件里 detached 启动刷新。
  - Pi：`~/.pi/agent/extensions/skill-butler-refresh.ts`（`PI_CODING_AGENT_DIR` 可覆盖），监听 `session_start`；Pi 本机未装也可预置，将来首次启动即生效。
  - DSH：`~/.dsh/cordis.patch.yml`（`DSH_HOME` 可覆盖）插入插件条目，`~/.local/share/agent-lazy-pack/dsh-plugin.mjs` 在 `apply` 和 `agent/created` 时刷新；不触碰 `~/.dsh1`。
  - Gemini / Cursor / Copilot：不接启动钩子，只在安装/更新时同步刷新。
  - 启动器有 2 分钟去抖和 `mkdir` 锁；同一时间只跑一个 worker；worker 用临时文件 + rename 原子替换 catalog，失败保留旧索引并写 `logs/refresh.log`。安装/更新时还会同步刷新一次作为首份索引。
- **手动刷新**：`node "$HOME/.local/share/agent-lazy-pack/refresh-launcher.mjs" manual &`（后台，不等待）；直接同步刷新可运行 `node "$HOME/.local/share/agent-lazy-pack/refresh-worker.mjs"`。
- **自测**：`node router/scripts/selftest.mjs`（全在临时目录里跑，不联网、不碰真实 HOME；覆盖 frontmatter 解析、去重、禁用插件过滤、非懒人包排除、hook 幂等/按 Agent 选择/移除、wrapper 脱离 PATH、worker 失败保留旧索引、launcher 去抖与锁、find 候选检索、status、uninstall/--purge；当前 76 项断言）。
- **限制**：Pi 启动时扫描技能目录，新索引可在下一次路由读到，但**新装的 skill 本身**仍需 `/reload` 或下次启动才被 Pi 识别；DSH 有文件 watcher，新索引下一步即可见；Codex 若重置/更改钩子路径需重新 `/hooks` 信任。安装器会把 skill-butler 的钩子合并进现有配置并保留其它插件（Ponytail / Caveman / RTK 等）的条目，写入前生成 `.bak-skill-butler` 备份。

## 各项目落点与注意点

### 技能包 / 插件类

- **Matt 的 skills**（`mattpocock/skills`）  
  通过 `skills.sh` CLI 安装到 `~/.claude/skills/`、`~/.agents/skills/`（Codex/OpenCode 等共用）并写入 `.skill-lock.json`。官方也提供 Claude/Codex 自动更新插件；本包走更通用的 skills CLI 路线，所有 Agent 都能用。
- **ECC**（`affaan-m/ECC`）  
  Claude Code 与 Codex 通过官方 marketplace 装 `ecc@ecc`（含 329 skills、72 agents、hooks 等）；插件有未设置的 userConfig 选项，可按需在 Claude Code 里执行 `/plugin configure ecc@ecc`。
  **OpenCode 版**：官方只提供项目级适配，脚本通过 `scripts/install-ecc-opencode.sh` 安装到当前项目的 `.opencode/`：
  - 自动识别项目：当前目录在 git 仓库内（取仓库根）或当前目录有 `package.json` / `pyproject.toml` / `Cargo.toml` / `go.mod` / `Makefile` / `AGENTS.md` / `CLAUDE.md` 等项目标记；否则需要 `--project <目录>`。
  - 首次会把 ECC 克隆到 `~/.cache/agent-lazy-pack/ecc`（可用 `AGENT_LAZY_PACK_ECC_DIR` 覆盖），`npm install` + `npm run build:opencode`（首次约需几分钟，需要网络与 git/node/npm），然后以 `OPENCODE_CONFIG_DIR=<项目>/.opencode` 调官方 `install-apply.js --target opencode --profile full --enable-hooks`。项目里会生成 `.opencode/opencode.json`、`commands/`、`agents/`、`skills/`、`dist/`、`ecc-install-state.json` 等（完整 profile 约 15MB）。
  - 在 OpenCode 中打开该项目即会读取 `.opencode/opencode.json`；没装 OpenCode 或 `--agents` 显式排除 opencode 时不会触发项目安装。
- **Karpathy Skills**（`multica-ai/andrej-karpathy-skills`）  
  实际 skill 名为 `karpathy-guidelines`。若 Claude Code 已装过同名插件（如 `andrej-karpathy-skills@karpathy-skills`），脚本会跳过 Claude 的重复安装，只补其它 Agent。`templates/karpathy-CLAUDE.md` 是官方 `CLAUDE.md` 快照，可手动追加到任意项目。
- **Ponytail**（`DietrichGebert/ponytail`）  
  Claude/Codex/OpenCode 走官方插件，带常驻规则与 hooks；其它 Agent 用 skills CLI 只装 skills。**Codex 安装后需在 Codex 里执行 `/hooks` 并信任 ponytail 的两个 hooks**，否则 hooks 不生效（skills 本身仍可用）。
- **Archify**（`tt-a1i/archify`）  
  通过官方 skills 源 `https://archify.si` 安装 `archify` 与 `archify-pr`（复制模式，不依赖在线符号链接）。
- **Understand-Anything**（`KnowifyLab/Understand-Anything`）  
  Claude Code 用官方 marketplace 插件；Codex/OpenCode/Gemini/VS Code Copilot 用官方 `install.sh`，仓库克隆到 `~/.understand-anything/repo`，skills 软链到 `~/.agents/skills/understand*`。Cursor 未自动配置（官方说明：clone 仓库后由 Cursor 自动发现）。

### 软件 / CLI 类

- **Spec Kit**（`github/spec-kit`）  
  只装 CLI（`~/.local/bin/specify`），不会改动现有项目。`specify init` 是**按项目**初始化模板与 Agent 命令的，需要时自己在项目里运行。`uv tool upgrade specify-cli` 更新。
- **Graphify**（`Graphify-Labs/graphify`，PyPI 包名是双 y 的 `graphifyy`）  
  装 CLI `~/.local/bin/graphify` 并把 `/graphify` 技能注册到各 Agent；不会自动为项目建图。首次在项目里用 `/graphify .` 建图（输出到 `graphify-out/`、`GRAPH_REPORT.md`）。Codex 若要并行抽取可在 `~/.codex/config.toml` 的 `[features]` 加 `multi_agent = true`（官方可选项）。
- **Caveman**（`JuliusBrussee/caveman`，版本固定 v5.1.0）  
  官方 `setup --yes` 会：全局 npm 安装 `caveman`/`cave`，下载签名二进制到 `~/.caveman/bin/`，写入各 Agent 配置与 `~/.config/opencode/plugins/caveman-native.js`，并启动本地代理；无需登录即可用压缩/skills，`caveman login` 才启用 Auto 模型路由。想只装 skill 不装代理可用官方 `npx skills add JuliusBrussee/caveman -g`。
- **RTK**（`rtk-ai/rtk`）  
  官方脚本装 `~/.local/bin/rtk`，然后按 Agent 执行 `rtk init -g ...`：Claude 写 `PreToolUse` hook + `~/.claude/RTK.md`，Codex 写 `~/.codex/hooks.json` + `AGENTS.md`，OpenCode 写全局插件 `~/.config/opencode/plugins/rtk.ts`。Codex 首次需要信任 hooks；官方提到的沙箱 SQLite 权限问题（`~/.local/share/rtk`）如遇到按日志提示处理。**如果 `~/.local/bin` 不在你的 PATH 中，请把它加入 shell 配置**，否则 hook 找不到 `rtk`。
- **Agent-Reach**（`Panniantong/Agent-Reach`）  
  只从官方 GitHub Release zip 安装（**不要装 PyPI 的同名包**），`agent-reach setup` 会启用默认渠道（GitHub、YouTube、B站、V2EX、网页）并把 `agent-reach` skill 安装到各 Agent。小红书/Reddit/Twitter 等为可选渠道，需要时 `agent-reach add xiaohongshu` 并按其提示登录；登录态只留本机。安装报告在 `~/.agent-reach/installation-report.md`。个别渠道可能因网络/上游问题安装失败，不影响其它渠道，重跑 `agent-reach setup` 或 `agent-reach update` 可修复。

## 常见问题

- **`command not found`：`specify` / `graphify` / `agent-reach` / `rtk` / `caveman`**  
  前四个安装在 `~/.local/bin`，`caveman` 在 npm 全局 bin。脚本运行时会自动把这两个目录加到当前进程的 PATH；新开的终端如果找不到，请把下面两行加入 `~/.bashrc` / `~/.zshrc`：
  ```bash
  export PATH="$HOME/.local/bin:$PATH"
  export PATH="$(npm config get prefix)/bin:$PATH"
  ```
- **只想装一部分 / 重装某一个**  
  `./install.sh --only graphify -v`；id 可用 `./install.sh --list` 查看。
- **Codex 里 hooks 不生效**  
  Ponytail / Caveman / RTK / skill-butler 等安装后，在 Codex 里执行 `/hooks` 并信任对应 hooks（Codex 要求显式信任）；skill-butler 的刷新钩子若不信任，只会退化为安装时刷新，不影响已有索引使用。
- **Claude Code / Codex / OpenCode 需要重启**  
  安装完成后重启对应 Agent（或开新会话），再使用上表中的斜杠命令。
- **安全与卸载**  
  所有项目均从各自 GitHub 官方仓库/官方 npm 包安装，安装过程基本都使用官方安装器或官方 skills CLI；安装前可先 `--dry-run` 查看将执行的命令。卸载按各项目官方方式：
  - Claude Code 插件：`claude plugin uninstall <plugin>`
  - Codex 插件：`codex plugin remove <plugin>`
  - OpenCode 插件：`opencode plugin remove <package>`
  - skills CLI 装的 skills：`npx skills@latest remove <skill...> [-g]`
  - uv 工具：`uv tool uninstall specify-cli` / `graphifyy` / `agent-reach`
  - 全局 npm 工具：`npm uninstall -g @caveman-ai/cli`
  - RTK：`rtk init -g --uninstall`（按 Agent 分别执行）
