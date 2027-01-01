# 通用 skb CLI

## 问题陈述

`skb` 目前与 skill-butler 套件耦合。它要求仓库根目录同时存在 `skills/` 和 `shared/`，把 `ss` 硬编码为 router skill，通过复制共享规则和写入 `ss` catalog 来生成 `dist/` 目录，并携带套件特定的脚手架、检查、路由、安装和数据路径逻辑。而一个 skill 仓库通常只是一些 Markdown 文件和脚本，没有构建步骤和套件布局。对于任意 skill 仓库，真正通用的部分只有：发现 skill、校验它们、列出或展示它们的元数据；其余都应该留在套件或套件自己工具里。

## 解决方案

把 `skb` 做成一个小型独立 CLI，只包含三个命令——`lint`、`list`、`show`——在当前目录（或显式指定的根目录）工作，发现 skill 目录并原地操作它们。它没有配置文件，也不知道共享规则、router、catalog、`dist/`、构建、脚手架、路由 fixtures 或安装。`skb` 独立开发和发布，提供预编译二进制。

skill-butler 变成一个纯内容仓库，仅在开发和 CI 中使用已发布的 `skb`。它的 skill 直接从源码安装和使用；共享规则通过套件自己维护的相对软链暴露；`ss` catalog 变成提交的文件；路由 fixture 检查仍由套件自己的工具负责。

## 用户故事

1. 作为 skill 作者，我希望在任意 skill 仓库中运行 `skb`，不要求套件布局或配置文件，从而单 skill 和多 skill 仓库都能工作。
2. 作为 skill 作者，我希望 `skb` 默认工作在当前目录，并支持显式指定根目录覆盖，从而可以在任何位置运行。
3. 作为 skill 作者，我希望只发现根目录的 `SKILL.md` 和 `skills/*/SKILL.md`，避免误扫生成的、vendored 的或嵌套的副本。
4. 作为 skill 作者，我希望一个 skill 就是一个包含 `SKILL.md` 及任意 references、脚本和资源的目录，工具原地操作，从而不需要构建输出目录。
5. 作为 skill 作者，我希望标准字段 `name` 和 `description` 必需，可选套件字段（`invocation`、`triggers`、`modes`、`version`、`status`）仅在存在时校验，并且 model 调用的 skill 不强制声明 triggers。
6. 作为 skill 作者，我希望 `skb lint` 校验 frontmatter、名称、modes、触发词冲突、引用和孤立引用文件，而不假设存在 router、shared 目录或构建步骤。
7. 作为 skill 作者，我希望引用文件按 skill 目录内的普通路径解析，包括软链文件和目录，这样套件自己维护的共享链接无需 `skb` 理解 `shared` 机制也能工作。
8. 作为 skill 作者，我希望 `skb list` 显示所有发现的 skill 并提供 `INVOCATION` 列，包括 model 调用、user 调用以及任何 router skill。
9. 作为使用 shell 脚本的 skill 作者，我希望 `skb list --tsv` 以稳定的 Tab 分隔列输出完整 description，这样我可以用 `awk`/`read` 构建 Markdown catalog，而无需 `jq`。
10. 作为脚本使用者，我希望每个支持 `--json` 的命令也支持 `--tsv`，使用固定的无表头结构并保持相同的退出码，这样 shell 工作流永远不需要 JSON 解析器。
11. 作为 skill 作者，我希望 `skb show` 以人类可读、JSON 和 TSV 三种形式展示单个 skill 的元数据和引用。
12. 作为 skill-butler 维护者，我希望套件没有 `dist/` 目录或构建步骤，从而源码 skill 目录可以直接安装。
13. 作为 skill-butler 维护者，我希望共享规则通过套件自己维护的、skill 目录内的相对软链暴露，而 `skb` 把它们当作普通文件处理，让 `shared` 保持为内容层面的关注点。
14. 作为 skill-butler 维护者，我希望 `ss` catalog 是提交的 Markdown 文件，其中排除 `ss` 和 skill 顺序由 `ss` 决定，而 `skb list --tsv` 只提供原始行数据。
15. 作为 skill-butler 维护者，我希望路由 fixture 检查和触发词匹配仍然由套件自己的工具负责，这样 `skb` 不携带套件特定的路由逻辑。
16. 作为 skill-butler 使用者，我希望安装和链接直接基于源码 skill 工作，不需要构建或安装 `skb`，从而使用 skill 套件没有 Rust 或工具链依赖。
17. 作为 skill-butler 维护者，我希望安装脚本、开发链接脚本、文档和 `merge` skill 更新到精简后的命令集和源码 skill 布局，不再引用 `dist/`、`skb new`、`skb route`、`skb build`、`skb doctor`、`skb targets` 或内置的 `skb` 二进制。
18. 作为 `skb` 维护者，我希望 `skb` 位于独立仓库，拥有独立版本、CI、测试和跨平台预编译发布，这样任何 skill 仓库都能安装同一个二进制。
19. 作为维护者或贡献者，我希望在公开 CLI 边界测试中强制 TSV/JSON 一致性规则和所有命令契约，防止未来的机器可读输出发生漂移。

## 实现决策

- **产品边界**：`skb` 是独立仓库中的 Rust CLI，拥有独立的语义化版本、CI、测试以及 Linux（x64 与 arm64）的预编译发布二进制。尽量保持零依赖。skill-butler 不包含 `skb` 源码、不内置二进制、运行时不依赖 `skb`；仅在开发和 CI 中固定使用某个发布版本。
- **工作根目录与发现**：默认根目录为当前工作目录，`--root <dir>` 可覆盖。只发现 `<root>/SKILL.md` 和 `<root>/skills/*/SKILL.md`，不递归扫描。不要求存在 `shared/` 目录。根目录单 skill 仓库的目录名不必与 skill 的 `name` 一致；`skills/<dir>` 下的 skill 仍须与 frontmatter 名称一致。
- **Skill 格式**：保留现有的扁平单行 frontmatter 子集（本版本不支持多行或嵌套 YAML）。`name` 和 `description` 必需。`invocation`、`triggers`、`modes`、`version`、`status` 是可选扩展，仅在存在时校验。`invocation` 默认是 `model`；即使对 model 调用的 skill，triggers 也是可选的。未知字段仍然产生警告。
- **Lint 行为**：校验解析、必需字段、kebab-case 名称、适用时的名称/目录一致性、可选字段值、同一 skill 内重复触发词、声明了 triggers 时的跨 skill 精确触发词冲突、已声明 mode 在正文中存在对应条目、引用文件存在，以及 `references/` 下的孤立文件。引用解析是 skill 目录内的普通本地文件解析（跟随软链）。不要求存在 router skill，也不对 `references/shared/...` 或任何共享目录做特殊处理。
- **命令集合**：只有 `lint`、`list`、`show`（加上全局 `--root`、帮助和版本）。移除的套件概念和命令：`new`、`inspect`、`route` 及路由 fixtures、`build`、`dist`、catalog 生成、共享规则复制、router 角色、`targets`、安装/软链 `doctor` 和配置文件。没有命令会操作 Agent 安装目录。触发词匹配和路由 fixture 检查由套件自己负责；外部 skill 重叠比较属于 `merge` 工作流。
- **命令契约**：
  - `skb lint [--strict] [--json] [--tsv]`：保持退出语义；`--strict` 在存在警告时失败。JSON 保留汇总/诊断对象；TSV 每条诊断一行，列为 `level`、`path`、`line`、`message`，无诊断时不输出行。
  - `skb list [--json] [--tsv]`：列出所有发现的 skill（不按 invocation 或 router 过滤）。人类可读输出列为 name、invocation、modes、description（description 在展示时截断）。JSON 保留完整的每个 skill 字段。TSV 无表头，列为 `name`、`invocation`、`modes`、`description`，其中 description 完整输出。
  - `skb show <name> [--json] [--tsv]`：展示单个 skill 及其引用。TSV 为单行，列为 `dir`、`name`、`description`、`version`、`status`、`invocation`、`triggers`、`modes`、`path`、`references`。
- **TSV 约定（强制要求）**：每个支持 `--json` 的命令也支持 `--tsv`。UTF-8、无表头、Tab 分隔、每行一条记录、数组用逗号拼接、缺失/空值为空字段、顺序确定、退出码与对应的 JSON/人类可读模式一致。
- **skill-butler 迁移**：移除 `dist/`、构建产物生成、内置 `skb` 二进制和 Rust 工具链配置。源码 skill 目录直接安装/链接。使用共享规则的每个 skill 都有一个由套件维护的相对 `references/shared` 软链指向套件共享规则。`ss` catalog 是提交的 Markdown 文件（`# ss catalog`、说明，然后按 `ss` 选择的顺序输出 `- **<name>** — <完整 description>` 行，排除 `ss`）；`ss` 负责过滤和排序，可选地通过套件本地的 shell 脚本消费 `skb list --tsv`。路由 fixtures 留在套件自己的测试数据中并由套件工具检查。安装和开发链接脚本各自维护目标目录列表，直接链接源码 skill，不需要构建步骤，也不依赖 `skb`。文档、README 和 `merge` skill 更新到精简后的命令集和源码 skill 布局。

## 测试决策

- 测试在隔离的临时 skill 仓库中，验证外部可观察的 CLI 行为：stdout（人类可读/JSON/TSV）、stderr 和退出码。这与现有的子进程风格 CLI 测试一致；不 mock 内部模块。
- 主要测试边界：构建好的 `skb` 可执行文件针对临时根目录运行，覆盖单 skill 根布局、多 skill `skills/*` 布局、显式 `--root`、不递归发现，以及默认在当前目录发现。
- 分别覆盖 lint 规则和诊断格式，包括软链引用作为普通文件解析、缺失引用、孤立文件、可选字段存在/缺失、触发词冲突和 mode 声明。
- 对 `lint`、`list`、`show` 用表驱动测试覆盖 `--json`/`--tsv` 一致性：列顺序、无表头、逗号拼接数组、空字段、list TSV 的完整 description，以及一致的退出码。
- 覆盖 `list` 显示所有 skill 及 invocation 值（包括 user 调用和类似 router 的 skill）；`show` 的人类可读/JSON/TSV 输出；以及拒绝未知命令（如 `new`、`route`）。
- 在 skill-butler 中，更新安装脚本 smoke test，证明安装/升级/链接直接基于源码 skill 工作，不需要 `dist/` 和 `skb`；校验提交的 `ss` catalog 结构；路由 fixture 检查保留在套件自己的测试中。

## 不在范围内

- 任何格式的配置文件，以及超出 `--root` 的自定义发现路径。
- 递归 skill 发现、嵌套或多行 YAML frontmatter，以及非扁平元数据格式。
- 脚手架（`new`）、触发词匹配和 fixture 运行（`route`）、外部 skill 重叠评分（`inspect`）、`build`/`dist`/catalog/共享规则解析、router 角色、`targets`，以及安装/链接命令。
- 网络访问、git URL 检查、注册表和发布。
- 基于 LLM 的路由评估。
- 初始版本中的 Windows 发布二进制。

## 补充说明

- 假设：现有的扁平 frontmatter 解析器和引用提取规则目前够用；不支持的 YAML 会明确报错，而不是被接受。
- 假设：`skb` 保持较小的依赖体积；不添加运行时 JSON 处理工具，因为 TSV 已覆盖 shell 使用场景。
- Catalog 自动化与路由 fixture 检查仍属于 `ss` 自己的内容工具；`skb` 只提供通用的 `lint`、`list`、`show`。
- 建议交付顺序：先确定通用 CLI 契约和测试，再迁移 skill-butler 的内容/安装/文档以摆脱 `dist` 和 `skb` 内部实现，最后把工具迁移到独立仓库和发布流程。具体 ticket 拆分属于 tickets 步骤。
