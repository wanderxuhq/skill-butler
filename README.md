# skill-butler

个人 Agent skill 套件：10 个核心 skill（入口 `ss`）+ Rust 开发 CLI `skb`。skill 本体全是 Markdown，不依赖 Node；版本和变更历史交给 git。

## 安装

需要 `git` 和 `bash`。日常使用 `bin/skb`（Linux aarch64 预编译）即可，**不需要 Node 或 Rust**。

```bash
git clone git@github.com:wanderxuhq/skill-butler.git
cd skill-butler
./scripts/dev-link.sh     # 构建 dist/，软链到 ~/.agents/skills（以及存在的 ~/.claude/skills）
bin/skb doctor            # 确认 10 个 skill 链接正常
```

- 链接到其他 Agent 目录：`./scripts/dev-link.sh --target ~/.cursor/skills`（可重复指定）。
- 目标里已有同名真实目录或外部软链时默认整体拒绝；确认后加 `--force`，旧目录会备份到 `<target>/.skill-butler-dev-backup/<时间戳>/`。
- 只构建不链接：`bin/skb build`；跳过构建只链接：`./scripts/dev-link.sh --no-build`。
- 软链是绝对路径，仓库移动后重新运行 `./scripts/dev-link.sh`。
- 其他平台/架构用 Rust 重新编译 `skb`：

```bash
cargo build --release --manifest-path tools/skb/Cargo.toml
cp tools/skb/target/release/skb bin/skb
```

可选长期路由偏好写在 `~/.config/skill-butler/rules.md`（一行一条，`#` 开头为注释）。

## 使用

- 入口 skill 是 `ss`。让 Agent 用 `ss` 选 skill，或直接描述任务；每次先读 `dist/skills/ss/references/catalog.md`，再选 **1 个主 skill**，最多带 **2 个后续**。
- 优先级：用户明确点名 → 项目 `AGENTS.md` / `CLAUDE.md` → `rules.md` → 任务型 skill（编码/评审任务叠加 `coding-baseline`）→ 后续流程；候选分不清时只问一个问题。
- 可直接点名 skill 或旧别名：`skill-butler` → `ss`，`grilling` / `grill-me` → `clarify`，`tdd` → `implement`，`code-review` → `review` 等。
- 输出语言跟随用户。

## Skill 一览

| skill | 用途 | 模式 | 别名 |
|---|---|---|---|
| `ss` | 入口路由 | — | `skill-butler` |
| `coding-baseline` | 编码行为基线（最小完整改动、可验证目标、外科手术式修改） | lite / full / ultra / off | `ponytail`、`karpathy-guidelines` |
| `clarify` | 写代码前问清需求/设计/工作流 | interview（默认）/ docs / workflow | `grilling`、`grill-me`、`grill-with-docs`、`loop-me` |
| `plan` | 规格、票据、决策地图、issue 分诊 | spec（默认）/ tickets / wayfinder / triage | `to-spec`、`to-tickets`、`wayfinder`、`triage` |
| `implement` | 实现任务、spec 或 test-first 开发 | task（默认）/ spec / test-first | `implement-spec`、`tdd` |
| `diagnose` | 证据优先地诊断难 bug/性能回归 | — | `diagnosing-bugs` |
| `review` | 审查改动、整仓质量或架构深化点 | change（默认）/ senior / repo / architecture | `code-review`、`ponytail-review`、`ponytail-audit`、`improve-codebase-architecture`、`codebase-design`、`domain-modeling` |
| `understand` | 理解/解释/分析代码库影响（prompt-only） | graph（默认）/ ask / explain / diff / domain / onboard | `understand-chat`、`understand-explain`、`understand-diff`、`understand-domain`、`understand-onboard` |
| `merge` | 把外部 skill 吸收进本套件（先讨论分类，确认后 apply） | propose（默认）/ apply | — |
| `docs` | 写、重构、校验项目文档与 Agent 文档 | — | `writing-for-agents`、`perfect-docs` |

共用规则在 `shared/`：`coding-principles.md`、`testing.md`、`review-standards.md`、`deep-module-vocab.md`、`domain-modeling.md`。

常用流程（完整列表在 `skills/ss/references/flows.md`）：

| 场景 | 链路 |
|---|---|
| 模糊需求到实现 | `clarify` → `plan` → `implement` → `review` |
| 小 bug | `diagnose` → `implement`（test-first）→ `review` |
| 陌生代码库 | `understand` → `plan` 或 `review` |
| 架构/重构评审 | `understand` → `review`（architecture）→ `plan` → `implement` |
| 吸收外部 skill | `merge`（propose → 讨论 → 确认 → apply → review） |
| 写/整理文档 | `docs` |

## 开发

```bash
bin/skb new my-skill --description "..." --trigger "my skill"    # 新建 skill（不生成 version）
bin/skb lint                                                      # 校验结构、引用、别名/trigger 冲突
bin/skb build                                                     # 生成 dist/ 和 catalog
bin/skb doctor                                                    # 检查 dist 与 Agent 目录软链
./scripts/dev-link.sh                                             # 新增/删除 skill 后同步软链
```

| 命令 | 说明 |
|---|---|
| `skb lint [--strict] [--json]` | 静态校验；`--strict` 把 warning 也算失败 |
| `skb build [--check]` | 原子写出 `dist/`；`--check` 只检查是否最新（drift 退出 1） |
| `skb list [--json]` / `skb show <name> [--json]` | 查看套件 / 单个 skill |
| `skb inspect <路径或已安装名> [--limit N]` | 只读解析外部 skill 并列出重叠候选（`merge` 用） |
| `skb doctor [--target DIR]... [--json]` | lint + dist + 软链体检 |

全局参数：`--root <dir>`、`-h/--help`、`-V/--version`；退出码 `0` 成功、`1` 校验/构建/体检失败、`2` 用法错误。

- **改已有 skill**：编辑 `skills/` 或 `shared/` → `bin/skb lint && bin/skb build`（已链接的软链指向 `dist/`，无需重链）。`skb build` 会递归把被引用的 `shared/` 文件复制到 `dist/skills/<name>/references/shared/`。
- **换平台/改 `skb` 本身**：源码在 `tools/skb/`，无第三方依赖；`cargo test --manifest-path tools/skb/Cargo.toml` 后重新编译并替换 `bin/skb`。
- **唯一手写真源**是 `skills/` 和 `shared/`；`dist/` 与 `dist/skills/ss/references/catalog.md` 由 `bin/skb build` 生成，不要手改。
- **吸收外部 skill**：先 `bin/skb inspect <路径>`，按 `merge` skill 的 `propose` 流程讨论分类并等你确认后再改；不做上游快照，脚本默认不引入。

### Frontmatter

`skills/<name>/SKILL.md` 使用严格的单行子集（不支持多行/嵌套 YAML）：

```yaml
---
name: my-skill                 # 必填，lowercase kebab-case，与目录名一致
description: "..."             # 必填，单行
invocation: model              # 可选：model（默认）或 user
triggers: [my skill, 我的技能] # model skill 必填且非空
aliases: [old-name]            # 可选，kebab-case
modes: [fast, careful]         # 可选，kebab-case，正文中需出现
---
```

`version` / `status` 可选，不强制；`skb new` 不生成 `version`。数组项内不支持逗号；`description` 超过 1024 字符会报错。

## 目录结构

```text
skill-butler/
├── bin/skb                 # 预编译 Rust CLI（Linux aarch64）
├── tools/skb/              # Rust 源码 + cargo 测试
├── skills/                 # 10 个 skill 源文件（唯一手写真源）
├── shared/                 # 跨 skill 共用规则
├── scripts/dev-link.sh     # 调 bin/skb build 并软链 dist 到 Agent 目录
├── dist/                   # skb build 产物（gitignore）
├── .cache/                 # 临时缓存（gitignore）
└── README.md
```

## 说明与边界

- `bin/skb` 当前是 Linux aarch64 二进制；其他平台按上面的 cargo 命令重新编译。
- `skb lint` 只做静态校验（结构、引用、精确冲突），不判断 skill 质量，也不做模型路由评测。
- `merge` 的“先讨论分类、确认后 apply”依赖执行模型遵守 skill 指令，校验工具不能强制对话流程。
- `docs` 的自动检查（示例编译、导出覆盖、链接/redirect）依赖项目自己的 docs 工具链，skill 不打包脚本。
- `understand` 是 prompt-only 轻量实现，不包含上游 JS/Python 图谱引擎、Figma API 或云端发布。
- 仓库不再包含旧版 11 项目安装器/旧 Node 运行时；历史版本可在 git 历史中查看。
