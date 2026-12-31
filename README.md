# skill-butler

> 个人 Agent skill 套件：把常用的工程工作流收敛成 **10 个核心 skill**，由入口路由 `ss` 统一调度；配套一个单文件 Rust CLI `skb` 负责新建、校验、构建、体检和软链。  
> skill 本体全部是 Markdown，不依赖 Node 运行时。

## 目录

- [为什么是这套结构](#为什么是这套结构)
- [快速开始](#快速开始)
- [入口路由 ss](#入口路由-ss)
- [Skill 参考](#skill-参考)
- [常用流程](#常用流程)
- [共享规则 shared](#共享规则-shared)
- [自定义规则](#自定义规则)
- [目录结构](#目录结构)
- [skb CLI 参考](#skb-cli-参考)
- [开发流程](#开发流程)
- [Frontmatter 规范](#frontmatter-规范)
- [从源码构建 skb](#从源码构建-skb)
- [测试](#测试)
- [故障排查](#故障排查)
- [已知边界与设计取舍](#已知边界与设计取舍)

## 为什么是这套结构

- **按交付物分 skill，不按流程步骤分**：每个顶层 skill 负责一类明确的产出或决策；流程约束（如 test-first）作为已有 skill 的 mode 或 `shared/` 规则存在，不单独占一个 skill。
- **唯一入口**：`ss` 读 `catalog.md` 后只选一个主 skill，最多再带两个有序后续。
- **唯一手写真源**：只改 `skills/` 和 `shared/`；`dist/` 与 catalog 全部由 `skb build` 生成。
- **可维护**：`skb` 是零外部依赖的 Rust 单二进制，开发 skill 不需要 Node 或 Rust 工具链；`shared/` 跨 skill 复用规则，不靠复制粘贴。
- **可追溯**：比手动维护更可靠——校验引用、别名/触发词冲突、共享依赖、安装软链；需要改变行为时用 git 记录历史，不做上游快照。

## 快速开始

本机已经把 `dist/skills/*` 软链到 Agent 技能目录。确认环境健康：

```bash
bin/skb lint
bin/skb build
bin/skb doctor
```

日常使用：

- 让入口路由帮你选 skill：对 Agent 说“用 `ss` 看看该用哪个 skill”，或直接说明任务（如“审查这个 PR”）。
- 直接点名 skill 或别名也可以，例如 `clarify`、`plan`、`implement`、`review`；旧名字（如 `grilling`、`code-review`、`tdd`）作为 alias 保留。
- 修改 skill 后重新 `bin/skb build` 即可生效（已建立的软链指向 `dist/`，不需要重新链接）。

## 入口路由 ss

`ss` 的职责只有一个：把任务交给合适的 skill。

1. **读 catalog**：每次路由先读 `references/catalog.md`（由 `skb build` 生成，不要手改），不依赖上下文里旧的缓存。
2. **按优先级选择**：
   1. 用户明确点名 skill/命令 → 直接用；旧名称别名视为同一 skill。
   2. 项目约定：`AGENTS.md` / `CLAUDE.md`。
   3. 自定义规则：`~/.config/skill-butler/rules.md`（或 `$XDG_CONFIG_HOME/skill-butler/rules.md`）。
   4. 任务型 skill 优先于通用流程型 skill，只选 **1 个主 skill**。
   5. 编码/编辑/重构/评审任务叠加 `coding-baseline` 作为行为基线（不占主位）。
   6. 任务明显有后续阶段时，最多追加 **2 个有序后续**（见 `references/flows.md`）。
   7. 任务清晰 → 直接执行；2–3 个候选无法区分 → 列候选和理由，只问一个问题；没有匹配 → 按普通对话处理。
3. **读选中 skill 的 `SKILL.md` 再执行**；只有用户明确指定模式时才传 mode（如“review 这个 PR” → `review` 的 `change` 模式）。

入口 skill 名为 `ss`，旧名 `skill-butler` 保留为 alias/触发词；catalog 位于 `dist/skills/ss/references/catalog.md`。

## Skill 参考

| skill | 一句话职责 | 模式 | 别名（aliases） |
|---|---|---|---|
| `ss` | 套件入口路由 | — | `skill-butler` |
| `coding-baseline` | 编码行为基线（最小完整改动、可验证目标、外科手术式修改） | lite / full / ultra / off（可选档位） | `ponytail`、`karpathy-guidelines` |
| `clarify` | 写代码前把方案/需求/工作流问清楚 | interview（默认）/ docs / workflow | `grilling`、`grill-me`、`grill-with-docs`、`loop-me` |
| `plan` | 把讨论变成可执行计划或分诊结果 | spec（默认）/ tickets / wayfinder / triage | `to-spec`、`to-tickets`、`wayfinder`、`triage` |
| `implement` | 按任务、spec 或测试驱动实现代码 | task（默认）/ spec / test-first | `implement-spec`、`tdd` |
| `diagnose` | 用证据优先的循环诊断难 bug/性能回归 | — | `diagnosing-bugs` |
| `review` | 审查改动、仓库质量或架构深化机会 | change（默认）/ senior / repo / architecture | `code-review`、`ponytail-review`、`ponytail-audit`、`improve-codebase-architecture`、`codebase-design`、`domain-modeling` |
| `understand` | 只读地理解/解释/分析代码库影响 | graph（默认）/ ask / explain / diff / domain / onboard | `understand-chat`、`understand-explain`、`understand-diff`、`understand-domain`、`understand-onboard` |
| `merge` | 把外部 skill 吸收进本套件，避免重复 | propose（默认）/ apply | — |
| `docs` | 写、重构、校验给人或 Agent 读的文档 | —（无 mode） | `writing-for-agents`、`perfect-docs` |

### ss

- **何时用**：不确定该用哪个 skill、开始一个非平凡任务、或用户说“用 ss 看看”。
- **行为**：读取 catalog，输出 1 个主 skill + 最多 2 个后续；输出语言跟随用户。

### coding-baseline

- **何时用**：任何写代码、修 bug、重构、评审代码的任务；作为叠加基线，不替代主 skill。
- **内容**：先读代码和影响范围、显式声明假设、把需求转成可验证目标、最小完整改动、只清理自己产生的孤儿代码、保留安全/数据/可访问性底线、短回复并在结尾说明未检查项和风险。
- **档位**：`lite`（只做要求的，指出更小选项）/ `full`（默认）/ `ultra`（还质疑需求本身）/ `off`（不强制风格）。
- 详细规则：`shared/coding-principles.md`。

### clarify

- **何时用**：需求/设计/方案还没想清楚，需要先追问或做设计决策。
- **模式**：
  - `interview`（默认）：沿着设计树，一轮问完当前 frontier（可立即决定的问题），每个问题附推荐答案，等回答后推进下一轮；事实自己查，决策交给用户。
  - `docs`：同一套追问，同时随决策落定更新 `GLOSSARY.md` 与 ADRs（规则在 `shared/domain-modeling.md`）。
  - `workflow`：为反复出现的工作流写规格（`workflows/*.md`、`NOTES.md`），使用 trigger / checkpoint / push-right / brief 词汇，完成标准是“实现者无需再问问题”。
- **参考**：`references/questioning.md`、`references/workflow.md`。

### plan

- **何时用**：讨论已经明确，需要产出计划/规格/票据/分诊结果；不写实现代码。
- **模式**：
  - `spec`（默认）：把当前讨论综合成规格（Problem Statement / Solution / User Stories / Implementation Decisions / Testing Decisions / Out of Scope / Further Notes），先确认测试 seams；发布到 issue tracker 或写入 `docs/specs/<slug>.md`。
  - `tickets`：拆成垂直切片 tracer-bullet tickets，带阻塞关系；宽重构用 expand–contract；先和用户确认粒度，再一票一文件写到 `.scratch/<feature-slug>/issues/<NN>-<slug>.md`（或 tracker）。
  - `wayfinder`：跨多个会话的大任务，建立决策地图（Destination / Decisions so far / Not yet specified / Out of scope / Tickets），一次解决一个决策；本地地图在 `docs/wayfinder/<slug>.md`。
  - `triage`：按状态机处理 issue/PR（`bug`/`enhancement` + `needs-triage`/`needs-info`/`ready-for-agent`/`ready-for-human`/`wontfix`），产出 agent brief、needs-info 说明或 wontfix 处理；详细规则在 `references/triage.md`。
- **参考**：`references/templates.md`、`references/wayfinder.md`、`references/triage.md`。

### implement

- **何时用**：需要落地代码改动；可接在 `plan` 之后，也可直接处理单个任务。
- **模式**：
  - `task`（默认）：实现单个任务/票据；行为改动走 test-first；定期跑类型检查和聚焦测试，结束跑全量测试；结束前 review diff；不自动 commit/push。
  - `spec`：按 spec 的票据依赖图（task graph / frontier）推进；有子 agent/worktree 时并行；结束跑 `review` change 模式并清理 worktree。
  - `test-first`（别名 `tdd`）：red → green 循环；先和用户确认公共 seam，再写失败测试；重构放到 review 阶段而不是循环内。
- **参考**：`shared/testing.md`、`shared/coding-principles.md`。

### diagnose

- **何时用**：复杂 bug、崩溃、失败测试、性能回归，尤其是原因不明、需要先建立复现循环时。
- **流程**：先脱敏 → 构造 tight feedback loop（失败测试、HTTP/CLI/浏览器脚本、trace 回放、harness、fuzz/bisect/differential 等）→ 复现并最小化 → 列 3–5 个可证伪假设并排优先级 → 一次只变一个变量做插桩/基线测量 → 在正确 seam 先写回归测试再修复 → 清理调试代码。
- **边界**：无法构造复现循环时停下来要环境/产物/临时插桩权限，不盲猜。
- **参考**：`references/feedback-loop.md`、`shared/testing.md`、`shared/coding-principles.md`。

### review

- **何时用**：审查 change、单次改动质量、整仓质量或架构深化机会；默认只报告，不改代码。
- **模式**：
  - `change`（默认）：两轴审查 —— **Standards**（仓库规范 + 12 项代码坏味道基线）与 **Spec**（是否实现需求/spec）；固定点要可解析、diff 非空；有子 agent 时并行跑两轴，分别报告，不跨轴重排。
  - `senior`：像会被叫起来救火的资深开发一样审一次改动；读 diff 及关联调用方/测试；按 correctness → safety → scale → missing tests → speed → lean 排序，用通俗语言输出。
  - `repo`：整仓体检；先读 README/构建部署配置/依赖/入口/测试，再按严重度列最多 20 条具体发现，说明假设负载和未读部分。
  - `architecture`：找深化机会（浅模块、泄漏 seam、分散规则、难测试边界）；输出 Markdown 候选报告（Files/Problem/Solution/Benefits/Recommendation strength + Top recommendation），选中后用 `clarify` + domain modeling 继续讨论；不改代码。
- **参考**：`references/modes.md`、`shared/review-standards.md`、`shared/deep-module-vocab.md`、`shared/domain-modeling.md`。

### understand

- **何时用**：不熟悉代码库、需要解释模块/影响范围/业务领域，或在改动前先建立证据。
- **模式**：
  - `graph`（默认）：扫描并维护 `knowledge-graph.json`（优先复用已有 `.understand-anything/`，否则 `.ua/`），记录组件/依赖/入口/证据与 commit 元数据；有图且 commit 未变时询问重建/增量/不动。
  - `ask`：先用图检索再回源码验证，给文件/行号证据。
  - `explain`：解释文件/函数/模块/流程/设计组件：职责、层、内外关系、输入输出、设计决策。
  - `diff`：分析 staged/unstaged/未跟踪、分支基线或 PR 文件列表的改动；映射到图组件及其一跳影响，报告风险与未映射文件。
  - `domain`：提取业务域、流程、规则、术语并引用证据。
  - `onboard`：生成新人生成导读（架构、关键概念、阅读顺序、热点，必要时写 `docs/UA_ONBOARDING.md`）。
- **边界**：纯 prompt-only，不引脚本、外部 API 或云端发布；这是有意的轻量实现。
- **参考**：`references/modes.md`。

### docs

- **何时用**：写/更新/重构/审查 README、项目文档、文档站、`AGENTS.md`、`CLAUDE.md`、skill 文档等；不区分 mode，按读者选择参考文件。
- **流程**：先读代码/导出/命令/配置/术语表作为事实来源 → 每个事实只保留一个归属（其他地方链接）→ 写或重构 → 验证（示例可编译/来自已测代码、导出与 Reference 双向覆盖、链接锚点、redirect/alias、style review）→ 报告缺失与未验证项。
- **参考**：
  - 给人看的文档：`references/project-docs.md`（Quick start / Learn / Guides / Reference、one home per fact、learning graph、examples/coverage/links/redirects 检查）
  - 给 Agent 读的文档：`references/agent-docs.md`（context pointer、两种 load、信息层级、步骤完成标准、拆分时机、leading words、pruning/no-op、正向表述）

### merge

- **何时用**：发现外部好 skill，想吸收进本套件而不是并列安装第二个重叠 skill。
- **流程**：
  1. `propose`（默认，只读）：完整读上游 skill（`SKILL.md`、引用文件、脚本），比较现有 `skills/` 与 `shared/`。
  2. 用 `clarify` 的 interview 模式（frontier 轮次）与用户讨论分类：duplicate / extend existing / mode of existing / shared rule / new skill / reference-only 或 reject；按“交付物”判断，流程约束归 mode/shared。
  3. 产出合并方案（`references/proposal-template.md`），说明保留/丢弃、trigger/alias/mode/shared/文件/文档变化、验证计划。
  4. 用户明确确认后才进入 `apply`：改 `skills/`、`shared/`，不做上游快照（git 管版本），不自动 commit/push；脚本默认不引入，确需脚本先征得同意并用 `implement` test-first。
  5. 运行 `bin/skb lint`、`bin/skb build`、`bin/skb doctor`，用 `review` change 模式（proposal 作为 Spec 轴）审查 diff。
- **工具**：`bin/skb inspect <路径或已安装名>` 可快速列出外部 skill 元数据与重叠候选；它只读、不替你做决定。
- **参考**：`references/classification.md`、`references/proposal-template.md`。

## 常用流程

参考 `skills/ss/references/flows.md`（只选 catalog 中实际存在且已安装的 skill）：

| 场景 | 建议链路 |
|---|---|
| 模糊需求到实现 | `clarify`（需要 ADR/术语表时 docs 模式）→ `plan`（spec 或 tickets）→ `implement` → `review`（change 模式） |
| 小 bug | `diagnose` → `implement`（test-first）→ `review` |
| 跨会话大任务 | `plan`（wayfinder）→ 按决策 `clarify` / `plan` → `implement` |
| 陌生代码库 | `understand`（graph）→ `understand`（ask/explain/diff）→ `plan` 或 `review` |
| 架构/重构评审 | `understand`（domain/explain）→ `review`（architecture）→ `plan`（spec）→ `implement` |
| 测试先行功能 | `implement`（test-first）→ `review` |
| 吸收外部 skill | `merge`（propose → clarify 讨论 → 确认 → apply → review） |
| 写/整理文档 | `docs` |

`ss` 每次只选 1 个主 skill + 最多 2 个后续，不会一次把所有链上的 skill 都调用。

## 共享规则 shared

| 文件 | 用途 | 主要使用方 |
|---|---|---|
| `coding-principles.md` | 编码基线（Ponytail + Karpathy 综合）：最小完整改动、可验证目标、外科手术式 diff、分级档位 | `coding-baseline`、`implement`、`diagnose` |
| `testing.md` | 好测试标准、seam、四类反模式、mock 边界、red → green 循环规则 | `implement`（test-first）、`diagnose` |
| `review-standards.md` | review 通用优先级、证据要求、输出分组；单轴与双轴区别 | `review` |
| `deep-module-vocab.md` | 深模块词汇（module/interface/depth/seam/adapter/leverage/locality）、删除测试、依赖分类、design-it-twice | `review`（architecture）、`implement`、`diagnose` |
| `domain-modeling.md` | GLOSSARY.md / GLOSSARY-MAP.md / ADR 格式与使用时机、术语打磨方法 | `clarify`（docs）、`review`（architecture） |

skill 通过 `references/shared/<file>` 引用 shared 文件；`skb build` 会递归复制被引用到的 shared 文件，使 `dist/skills/<skill>/` 自包含。

## 自定义规则

长期路由偏好在 `~/.config/skill-butler/rules.md`（或 `$XDG_CONFIG_HOME/skill-butler/rules.md`）：

```markdown
# 一行一条，`#` 开头是注释
# 例：
- 代码审查默认用 review 的 change 模式，除非我明确点名 senior
- 需求不明确时先用 clarify 的 workflow 模式
```

规则优先级低于用户明确指令和项目 `AGENTS.md`/`CLAUDE.md`，高于 `ss` 的默认选择。文件不存在或只有注释时忽略。

## 目录结构

```text
skill-butler/
├── bin/skb                      # 预编译 Rust CLI（Linux aarch64；开发 skill 不需要 Node/Rust）
├── tools/skb/                   # Rust 源码、Cargo 配置、cargo 测试
│   ├── src/
│   │   ├── main.rs              # 参数解析 + 子命令
│   │   ├── frontmatter.rs       # 严格 frontmatter 子集解析/序列化
│   │   ├── model.rs             # Skill/Suite 模型、引用扫描、shared 收集
│   │   ├── lint.rs              # 全量静态校验
│   │   ├── build.rs             # 原子构建 dist + catalog + drift 检查
│   │   ├── inspect.rs           # 外部 skill 解析 + 重叠候选
│   │   └── doctor.rs            # lint + dist + 软链体检
│   └── tests/cli.rs             # std-only 集成测试
├── skills/                      # 唯一手写真源
│   ├── ss/SKILL.md              # 入口路由
│   │   └── references/flows.md
│   ├── coding-baseline/SKILL.md
│   ├── clarify/SKILL.md         # references/questioning.md、workflow.md
│   ├── plan/SKILL.md            # references/templates.md、wayfinder.md、triage.md
│   ├── implement/SKILL.md
│   ├── diagnose/SKILL.md        # references/feedback-loop.md
│   ├── review/SKILL.md          # references/modes.md
│   ├── understand/SKILL.md      # references/modes.md
│   ├── merge/SKILL.md           # references/classification.md、proposal-template.md
│   └── docs/SKILL.md            # references/agent-docs.md、project-docs.md
├── shared/                      # 跨 skill 共用规则（见上）
├── scripts/
│   └── dev-link.sh              # 调用 bin/skb build 并软链 dist 到 Agent 目录
├── dist/                        # skb build 产物（gitignore）
├── .cache/                      # 临时缓存（gitignore）
└── README.md
```

## skb CLI 参考

`bin/skb` 是零外部 crate 的 Rust 单二进制。**skill 运行时不需要它**；它只负责开发期工作。全局参数：

- `--root <dir>`：指定仓库根（默认从当前目录向上找同时含 `skills/` 与 `shared/` 的目录）。
- `-h` / `--help`：查看帮助；每个子命令也支持 `--help`。
- `-V` / `--version`：版本号。
- 退出码：`0` 成功；`1` 校验/构建/体检发现问题；`2` 用法错误。

### `bin/skb new`

```bash
bin/skb new <name> \
  [--description TEXT] \
  [--trigger T]... [--alias A]... [--mode M]... \
  [--invocation model|user]
```

- 创建 `skills/<name>/SKILL.md`；`<name>` 必须是 lowercase kebab-case。
- 未给 `--trigger` 时默认 `triggers: [<name>]`；`--invocation` 默认 `model`。
- 不写 `version`；description 默认是 TODO 占位；传入 `--mode` 时会自动在正文生成 `## Modes` 占位。
- 已存在同名目录时报错退出，不覆盖。

### `bin/skb lint`

```bash
bin/skb lint [--strict] [--json]
```

检查项：

- `name` 必须存在、kebab-case、与目录名一致；`description` 非空且不超过 1024 字符。
- `invocation` 为 `model` 或 `user`（默认 model）；model skill 的 `triggers` 非空。
- 同一 skill 内 trigger / alias / mode 不重复；alias 与 mode 均为 kebab-case；alias 不能等于本 skill 名。
- **跨 skill**：trigger 不与其他 skill 的 trigger 重复；alias 不与其他 skill 的 name/alias/trigger 冲突。
- 正文与 `references/`（包括 shared 文件）中出现的 `references/...` 路径必须存在（`references/catalog.md` 除外）。
- `references/` 下未被任何引用链到达的文件会报 warning（孤立文件）。
- 未知 frontmatter key、未识别的 status、声明了但正文未提到的 mode 会报 warning。
- 必须存在 `skills/ss/SKILL.md`（路由器）。
- `--strict` 把 warning 也当失败；`--json` 输出结构化结果。

### `bin/skb build`

```bash
bin/skb build          # 校验并原子写出 dist/
bin/skb build --check  # 只比较 dist 是否最新，不写文件
```

- 任何 lint error 都会阻止构建并保留旧 `dist/`；warning 输出到 stderr 但不阻断。
- 构建在临时目录 `.skb-dist-tmp-<pid>` 完成，成功后替换 `dist/`。
- 每个 skill 的目录完整复制；可达的 shared 文件递归复制到 `dist/skills/<skill>/references/shared/`。
- 生成 `dist/skills/ss/references/catalog.md`：只列非 `ss` 的 model-invoked skill，固定顺序为 `coding-baseline, clarify, plan, implement, diagnose, review, understand, merge`，其余按名称排序；有别名时追加 `*(aliases: ...)*`。
- `--check` 不写盘，发现缺失/多余/内容不同的文件时列出差异并以 `1` 退出，适合 CI 或提交前检查。

### `bin/skb list` / `bin/skb show`

```bash
bin/skb list [--json]
bin/skb show <name> [--json]
```

- `list` 打印 NAME / MODES / ALIASES / DESCRIPTION 表；`--json` 返回完整元数据。
- `show` 按目录名或 frontmatter name 查找，输出元数据、触发词、别名和 `references/` 下文件列表。

### `bin/skb inspect`

```bash
bin/skb inspect <skill-dir | SKILL.md | 已安装名> [--limit N] [--json]
```

- 只读解析外部 skill 的 frontmatter、引用文件、脚本（`sh/bash/js/mjs/ts/py/rb/go/rs`）。
- 按名称/别名、共享 trigger、描述/触发词词项重叠（英文词 + 中文 bigram）与现有套件比较，输出 Top N 候选和信号（默认 5 条）。
- 已安装名会在 `~/.agents/skills/<name>/`、`~/.claude/skills/<name>/` 中查找；git URL 请先 clone 到 `.cache/merge/` 再 inspect。
- 结果仅供 `merge` 分类讨论参考，不代表自动决策。

### `bin/skb doctor`

```bash
bin/skb doctor [--target DIR]... [--json]
```

- 运行 lint，检查 `dist/` 是否存在且最新。
- 检查默认目标（`~/.agents/skills`，以及存在的 `~/.claude/skills`、`~/.cursor/skills`）或 `--target` 指定的目录。
- 每个套件 skill 的状态分类：
  - `ok`：软链正确指向 `dist/skills/<name>` 且目标存在；
  - `missing`：尚未链接；
  - `foreign`：同名真实目录/文件或指向别处的软链；
  - `dangling`：软链目标不存在；
  - `stale`：指向 `dist/skills/*` 但已不在当前套件里的旧软链（包括本轮改名后的旧链接）。
- lint 有 error、dist 非最新/缺失、任一目标存在非 ok 状态时退出码为 `1`。

## 开发流程

### 修改已有 skill

```bash
# 1. 编辑 skills/<name>/SKILL.md 或 references/、shared/
bin/skb lint          # 快速校验结构、引用、冲突
bin/skb build         # 更新 dist/ 与 catalog
bin/skb doctor        # 若已链接到 Agent 目录，确认 dist 与软链状态
```

已建立的软链指向 `dist/`，所以改完只需 `build`；提交前检查 `git diff`。不自动 commit/push。

### 新建 skill

```bash
bin/skb new my-skill --description "..." --trigger "my skill" --mode fast
$EDITOR skills/my-skill/SKILL.md
bin/skb lint
bin/skb build
./scripts/dev-link.sh          # 已链接的话需要新增这个 skill 的软链（自动清理旧软链）
bin/skb doctor
```

### 吸收外部 skill

1. `bin/skb inspect <路径或已安装名>` 查看元数据、脚本、重叠候选。
2. 按 `merge` skill 的 `propose` 流程与用户讨论分类，输出 proposal。
3. 用户确认后才改源文件；改完跑 `bin/skb lint`、`bin/skb build`、`bin/skb doctor`，并用 `review` change 模式审查 diff（proposal 作为 Spec 轴）。
4. 分类规则与模板在 `skills/merge/references/classification.md`、`proposal-template.md`。

### 链接到 Agent（dev-link）

```bash
./scripts/dev-link.sh [选项]

  --target <dir>   链接目标目录，可多次指定；默认 ~/.agents/skills，以及存在的 ~/.claude/skills、~/.cursor/skills
  --force          遇到同名真实目录/外部软链时，先备份到 <target>/.skill-butler-dev-backup/<时间戳>/ 再替换
  --no-build       跳过 bin/skb build，直接用现有 dist/
```

- 默认行为：先调用 `bin/skb --root <repo> build`，再为 `dist/skills/*` 创建绝对软链。
- 不带 `--force` 时先预检所有目标；存在任何冲突则整体拒绝且不改文件。
- 每次运行都会清理指向本仓库 `dist/skills/` 但已不存在的旧软链（例如重命名/删除的 skill）。
- 可通过 `SKB_BIN=/path/to/skb` 指定其他二进制。
- 软链是绝对路径；仓库移动后需要重新运行 `dev-link.sh`。

## Frontmatter 规范

`skills/<name>/SKILL.md` 以 `---` 开始和结束，采用**严格单行子集**（不支持多行 `>`/`|`、嵌套 YAML）：

```yaml
---
name: my-skill                 # 必填，lowercase kebab-case，与目录名一致
description: "..."             # 必填，单行；建议写明用途、触发时机和模式
version: 1.0.0                 # 可选（skb 不强制，new 不生成）
status: stable                 # 可选：stable / experimental / deprecated
invocation: model              # 可选：model（默认）或 user
triggers: [my skill, 我的技能] # model skill 必填非空；数组项不要包含逗号
aliases: [old-skill]           # 可选；保留旧名/迁移名称，kebab-case
modes: [fast, careful]         # 可选；kebab-case，需在正文提到避免 warning
---
```

- 引号字符串支持 `\"`、`\\`、`\n`、`\t` 转义。
- 数组写法为单行 `[a, b, c]`，每项按 `,` 分隔（项内不支持逗号）；重复的键会报错。
- 未知字段会被解析但产生 warning；`skb new` 使用标准字段与顺序生成文件。

## 从源码构建 skb

仅当修改 `tools/skb/` 时需要 Rust（当前环境验证过 1.97+）：

```bash
cargo test --manifest-path tools/skb/Cargo.toml
cargo build --release --manifest-path tools/skb/Cargo.toml
cp tools/skb/target/release/skb bin/skb
chmod 755 bin/skb
```

- 无第三方 crate，离线也可编译；`Cargo.lock` 已提交。
- 仓库里的 `bin/skb` 是 Linux aarch64 预编译产物；其他平台/架构请按上面步骤重新生成后替换。
- 工具代码布局：`main.rs` 负责 CLI 调度，库模块 `frontmatter/model/lint/build/inspect/doctor` 可复用；集成测试在 `tests/cli.rs`。

## 测试

```bash
cargo test --manifest-path tools/skb/Cargo.toml
```

当前测试覆盖（8 个）：

- frontmatter 解析/序列化、非法多行/重复键拒绝（3 个单元测试）；
- `new` 脚手架、重复创建拒绝；
- lint 的跨 skill trigger/alias 冲突、缺失引用、孤立 reference 文件；
- build 的 shared 递归复制、catalog 格式与顺序、`--check` drift、非法源码不破坏旧 dist；
- inspect 的重叠候选与 JSON 输出；
- list/show JSON、doctor 的 ok/missing/stale 软链检测（5 个集成测试）。

没有 JS 测试；原 36 条合成路由打分样例已移除，因为那只是测试自造公式，不代表模型真实路由。改 skill 后的最低验证是 `bin/skb lint && bin/skb build && bin/skb doctor`。

## 故障排查

| 现象 | 原因 / 处理 |
|---|---|
| `not inside a skill-butler repo` | 不在含 `skills/` + `shared/` 的目录；`cd` 到仓库或用 `--root <dir>` |
| lint 报解析错误 | 检查 frontmatter 是否为单行 `key: value`/内联数组；不支持多行 YAML；看 `文件:行号` |
| lint 报 trigger/alias 冲突 | 在源文件改名或删除冲突项，不要绕过校验 |
| `build --check` 报 drift | 源码改了没重新构建，运行 `bin/skb build` |
| `doctor` 显示 `missing` | 重新运行 `./scripts/dev-link.sh`（或 `--target` 指定目录） |
| `doctor` 显示 `foreign` | 目标目录有同名真实目录或指向别处的软链；确认后 `./scripts/dev-link.sh --force` 会先备份再替换 |
| `doctor` 显示 `stale` | 旧 skill 残留软链；重跑 `./scripts/dev-link.sh` 会自动清理 |
| 仓库移动后软链失效 | 重新运行 `./scripts/dev-link.sh`（软链是绝对路径） |
| 更换平台运行 `bin/skb` 失败 | 按“从源码构建 skb”重新编译对应架构的二进制 |
| 旧名字调不通 | 检查对应 skill 的 `aliases`；如 `skill-butler` → `ss`、`tdd` → `implement`（test-first 模式）、`code-review` → `review` |

## 已知边界与设计取舍

- **纯 Markdown skill**：没有运行时插件/脚本，能力来自指令；`merge` 的“先讨论分类、确认后 apply”依赖执行模型遵守，校验工具只能检查结构/引用/冲突，不能强制对话流程。
- **`docs` 的自动检查依赖项目已有工具链**：skill 本身不打包脚本；示例编译、导出覆盖、链接/redirect 检查需要项目自己的 docs 工具或 CI。
- **`understand` 是轻量 prompt-only 版本**：不包含上游 Understand-Anything 的 JS/Python 图谱引擎、Figma API 或云端发布；需要完整图谱引擎可另做外部模式。
- **lint 是静态校验**：检查结构、引用和精确冲突，不判断 skill 质量，也不验证真实模型的路由选择；`tests/routes.tsv` 已随旧工具移除。
- **无快照**：吸收外部 skill 不把上游原文复制进仓库；版本记录完全依赖 git。
- **默认不自动提交**：`implement`/`merge` 都不自动 commit/push（除非用户要求）。
- **旧安装器已移除**：仓库不再包含 11 个上游项目的一键安装器/旧 Node 运行时；历史版本可在 git 历史中查看。
- **`bin/skb` 平台限制**：当前提交的是 Linux aarch64 二进制；其他平台请用源码重新编译。
- **仓库名/配置路径保留**：仓库仍叫 `skill-butler`，配置路径仍是 `~/.config/skill-butler/rules.md`；只有入口 skill 名改为 `ss`。
