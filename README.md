# skill-butler

个人 Agent skill 套件：9 个核心 skill（入口 `ss`）+ Rust 开发 CLI `skb`。skill 本体全部是 Markdown，不依赖 Node。

## 目录结构

```text
skill-butler/
├── bin/skb                   # 预编译 Rust 开发 CLI（Linux aarch64；开发 skill 不需要 Node/Rust）
├── tools/skb/                # skb 的 Rust 源码 + cargo 测试（仅修改 skb 本身时需要）
├── skills/                   # 唯一手写真源
│   ├── ss/SKILL.md           # 入口路由（旧名 skill-butler 为 alias）
│   ├── coding-baseline/ clarify/ plan/ implement/
│   ├── diagnose/ review/ understand/ merge/
├── shared/                   # 跨 skill 共用规则
├── scripts/
│   └── dev-link.sh           # 调用 bin/skb build 并软链 dist 到 Agent 目录（shell）
├── dist/                     # skb build 产物（已忽略）
├── .cache/                   # 临时缓存（已忽略）
└── README.md
```

## skill 一览

| skill | 模式 | 别名（aliases） |
|---|---|---|
| `ss` | 唯一路由入口 | `skill-butler` |
| `coding-baseline` | 可选档位 lite / full / ultra / off | `ponytail`、`karpathy-guidelines` |
| `clarify` | interview / docs / workflow | `grilling`、`grill-me`、`grill-with-docs`、`loop-me` |
| `plan` | spec / tickets / wayfinder / triage | `to-spec`、`to-tickets`、`wayfinder`、`triage` |
| `implement` | task / spec / test-first | `implement-spec`、`tdd` |
| `diagnose` | — | `diagnosing-bugs` |
| `review` | change / senior / repo / architecture | `code-review`、`ponytail-review`、`ponytail-audit`、`improve-codebase-architecture`、`codebase-design`、`domain-modeling` |
| `understand` | graph / ask / explain / diff / domain / onboard | `understand-chat`、`understand-explain`、`understand-diff`、`understand-domain`、`understand-onboard` |
| `merge` | propose / apply | — |

`shared/` 中共用规则：

- `coding-principles.md`：编码基线（Ponytail + Karpathy 准则）
- `testing.md`：测试/red-green 循环规则（`implement` test-first、`diagnose` 共用）
- `review-standards.md`：review 通用标准
- `deep-module-vocab.md`：深模块词汇（review architecture / design 用）
- `domain-modeling.md`：领域建模与 ADR 规则（clarify docs、review architecture 共用）

路由与自定义规则：

- 入口 skill 为 `ss`，旧名 `skill-butler` 作为 alias/触发词保留；它读取 `references/catalog.md`（由 `skb build` 生成）。
- 长期偏好写在 `~/.config/skill-butler/rules.md`（每行一条，`#` 开头为注释；不存在或只有注释时忽略）。

## 安装与使用

本机已通过 `scripts/dev-link.sh` 把 `dist/skills/*` 软链到 `~/.agents/skills` 和 `~/.claude/skills`。其他 Agent 目录：

```bash
./scripts/dev-link.sh --target ~/.cursor/skills           # 指定目标目录（可重复）
./scripts/dev-link.sh --force                             # 同名真实目录/外部软链先备份再替换
./scripts/dev-link.sh --no-build                          # 跳过构建，直接链接现有 dist
```

- 默认目标：`~/.agents/skills`，以及存在的 `~/.claude/skills`、`~/.cursor/skills`。
- `--force` 备份到 `<target>/.skill-butler-dev-backup/<时间戳>/`；重跑会自动清理指向 `dist/` 但已不存在的旧软链。
- 本机验证：`bin/skb doctor`。

## skb（开发 CLI）

`bin/skb` 是单文件 Rust 二进制（零外部 crate，源码在 `tools/skb/`），skill 运行时完全不需要它。

```bash
bin/skb new <name> [--description TEXT] [--trigger T]... [--alias A]... [--mode M]... [--invocation model|user]
bin/skb lint [--strict] [--json]          # 校验 frontmatter、引用、孤儿文件、名称/alias/trigger/mode 冲突
bin/skb build [--check]                   # 校验并原子写出 dist/；--check 只检查是否最新
bin/skb list [--json]                     # 列出全部 skill
bin/skb show <name> [--json]              # 查看单个 skill 元数据与引用文件
bin/skb inspect <路径或已安装名> [--limit N] [--json]   # 只读解析外部 skill + 重叠候选（merge 用）
bin/skb doctor [--target DIR]... [--json] # lint + dist drift + 软链健康检查
```

- 全局参数：`--root <dir>`（默认从当前目录向上找含 `skills/` 与 `shared/` 的仓库根）、`-h/--help`、`-V/--version`。
- 唯一手写真源是 `skills/` 和 `shared/`；`dist/` 与 `dist/skills/ss/references/catalog.md` 由 `bin/skb build` 生成，不要手改。
- frontmatter 是严格单行子集：`key: value`、双/单引号字符串、内联数组 `[a, b]`；不支持多行/嵌套 YAML。`version`/`status` 可选，不强制。
- `skb new` 不生成 `version` 字段；默认写入 `invocation: model`、`triggers: [<name>]` 和 TODO 说明。

## 开发与验证

```bash
# 日常改 skill（不需要 Node/Rust）
bin/skb lint
bin/skb build
bin/skb doctor
./scripts/dev-link.sh

# 仅修改 skb 本身时（Rust）
cargo test --manifest-path tools/skb/Cargo.toml
cargo build --release --manifest-path tools/skb/Cargo.toml
cp tools/skb/target/release/skb bin/skb
```

`cargo test` 当前覆盖：frontmatter 解析/回写、lint 冲突/缺失引用/孤儿引用、build 递归复制 shared 与 catalog、`build --check` drift、无效源码不破坏旧 dist、inspect 重叠候选、list/show、doctor 软链缺失/stale。

## 已知边界

- `bin/skb` 预编译为 Linux aarch64；其他平台/架构请用 cargo 重新编译后替换（源码无第三方依赖）。
- `merge` 的“先讨论分类、确认后 apply”依赖执行模型遵守 skill 指令，`skb lint/build` 只能校验结构和冲突，不能强制对话流程。
- `understand` 是 prompt-only 轻量实现，不包含上游 Understand-Anything 的 JS/Python 图谱引擎、Figma API 或云端发布。
- 本仓库不再包含旧版 11 项目安装器/旧 Node 运行时；历史版本可在 git 历史中查看。
