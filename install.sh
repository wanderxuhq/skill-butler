#!/usr/bin/env bash
# skill-butler · 一键安装脚本
# 用法：./install.sh [options]
set -euo pipefail

PACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="$PACK_DIR/manifest.tsv"

DRY_RUN=0
VERBOSE=0
ACTION="install"
PURGE=0
NO_HOOKS=0
INTERACTIVE=0
ONLY=""
SKIP=""
AGENTS_OVERRIDE=""
PROJECT_DIR=""
SKIP_ECC_OPENCODE=0
ARG_COUNT=$#

# shellcheck source=lib/common.sh
. "$PACK_DIR/lib/common.sh"

usage() {
  cat <<'EOF'
skill-butler · 一键安装脚本

用法：
  ./install.sh [选项]

默认行为：
  * 在交互式终端里直接运行 ./install.sh：进入交互式安装向导；
  * 带参数（如 --only / --dry-run / --status）或非交互环境（管道、CI、Agent 调用）：
    按参数执行；没有参数时安装全部 11 项 + skill-butler（幂等，可重复运行来更新）。

选项：
  -i, --interactive      强制进入交互式安装向导（也支持从管道输入答案）
  -y, --yes              跳过交互向导，直接按参数/默认全部安装（适合脚本与 Agent）
  --dry-run              只显示将执行的命令，不做任何修改
  --list                 列出全部项目及对应 id，退出
  --status, --doctor     只读检查：组件、skill-butler 运行时、启动钩子、catalog、最近日志
  --uninstall            卸载 skill-butler（移除钩子、skill 目录、运行时；保留其它插件与配置）
  --purge                配合 --uninstall：同时删除 .bak-skill-butler 备份和自定义 rules.md
  --no-hooks             装 skill-butler 但不写启动刷新钩子（仅安装时/手动刷新；已有钩子会移除）
  --project <目录>       指定项目目录用于项目级组件（目前用于 OpenCode 版 ECC，安装到 <目录>/.opencode）；
                         不传时如果当前目录在 git 仓库/项目根内会自动识别当前项目
  --only <列表>          只安装指定项目；支持 id、#排名、排名、skill/tool、skills/tools
                         --only skills 会同时带上内置元技能 skill-butler；
                         内置元技能也可单独用 skill-butler（别名 meta、router）指定
  --skip <列表>          跳过指定项目（写法同 --only）
  -v, --verbose          实时显示安装输出（默认只写日志）
  --agents <列表>        手动指定要安装到的 Agent：
                         claude-code, codex, opencode, gemini, cursor, github-copilot
  -h, --help             显示本帮助

示例：
  ./install.sh                              # 终端里 → 交互式向导
  ./install.sh -i                           # 强制交互式向导
  ./install.sh -y                           # 不询问，直接装全部
  ./install.sh --dry-run
  ./install.sh --only matt-skills,ponytail,graphify
  ./install.sh --only skills
  ./install.sh --only skill-butler          # 只装元技能 skill-butler
  ./install.sh --only skill-butler --no-hooks
  ./install.sh --only ecc --project /path/to/project   # 在当前项目内装 ECC（OpenCode 项目级）
  ./install.sh --only ecc                             # 在项目目录内执行时自动识别当前项目并装 OpenCode 版 ECC
  ./install.sh --status                     # 查看安装/刷新/钩子状态
  ./install.sh --uninstall                  # 卸载元技能（加 --purge 连备份和 rules.md 一起删）
  ./install.sh --skip ecc,archify
  ./install.sh --skip skill-butler          # 保留 11 个项目，不装元技能
  ./install.sh --agents claude-code,codex,opencode   # 显式 --agents 时，启动钩子只装选中的 Claude/Codex/OpenCode
  ./install.sh --agents codex --only skill-butler    # 只给 Codex 装

说明：
  * 不修改系统级配置，全部安装在当前用户目录下（~/.claude、~/.codex、~/.agents、~/.local 等）。
  * 首次运行会自动安装 uv。
  * 日志与结果保存在 ${XDG_STATE_HOME:-~/.local/state}/skill-butler/logs/ 下；下载的安装脚本缓存放在仓库的 .cache/（已 gitignore）。
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --list)
      ACTION="list"
      shift
      ;;
    --status|--doctor)
      ACTION="status"
      shift
      ;;
    --uninstall)
      ACTION="uninstall"
      shift
      ;;
    --purge)
      PURGE=1
      shift
      ;;
    --no-hooks)
      NO_HOOKS=1
      shift
      ;;
    --only)
      [ $# -ge 2 ] || { printf '错误：--only 需要一个参数\n' >&2; exit 2; }
      ONLY="${ONLY:+$ONLY,}$2"
      shift 2
      ;;
    --only=*)
      ONLY="${ONLY:+$ONLY,}${1#--only=}"
      shift
      ;;
    --skip)
      [ $# -ge 2 ] || { printf '错误：--skip 需要一个参数\n' >&2; exit 2; }
      SKIP="${SKIP:+$SKIP,}$2"
      shift 2
      ;;
    --skip=*)
      SKIP="${SKIP:+$SKIP,}${1#--skip=}"
      shift
      ;;
    --agents)
      [ $# -ge 2 ] || { printf '错误：--agents 需要一个参数\n' >&2; exit 2; }
      AGENTS_OVERRIDE="$2"
      shift 2
      ;;
    --agents=*)
      AGENTS_OVERRIDE="${1#--agents=}"
      shift
      ;;
    --project)
      [ $# -ge 2 ] || { printf '错误：--project 需要一个目录参数\n' >&2; exit 2; }
      [ -d "$2" ] || { printf '错误：--project 目录不存在：%s\n' "$2" >&2; exit 2; }
      PROJECT_DIR="$(cd "$2" && pwd)"
      shift 2
      ;;
    --project=*)
      PROJECT_DIR="${1#--project=}"
      [ -d "$PROJECT_DIR" ] || { printf '错误：--project 目录不存在：%s\n' "$PROJECT_DIR" >&2; exit 2; }
      PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"
      shift
      ;;
    -v|--verbose)
      VERBOSE=1
      shift
      ;;
    -i|--interactive)
      INTERACTIVE=1
      shift
      ;;
    -y|--yes)
      INTERACTIVE=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf '错误：未知参数 %s\n\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

[ -f "$MANIFEST" ] || { printf '错误：找不到 %s\n' "$MANIFEST" >&2; exit 1; }

print_list() {
  local id rank kind category name repo fn
  printf '%-20s %-6s %-6s %-14s %s\n' "ID" "排名" "类型" "分类" "项目（仓库）"
  printf '%-20s %-6s %-6s %-14s %s\n' "----" "----" "----" "----" "--------"
  while IFS=$'\t' read -r id rank kind category name repo fn; do
    [ "$id" = "id" ] && continue
    printf '%-20s #%-5s %-6s %-14s %s（%s）\n' "$id" "$rank" "$kind" "$category" "$name" "$repo"
  done < "$MANIFEST"
  printf '\n内置元技能：skill-butler（技能管家，默认随安装；可用 --only skill-butler 或 --skip skill-butler 单独控制）\n'
}

if [ "$ACTION" = "list" ]; then
  print_list
  exit 0
fi

if [ "$ACTION" = "status" ]; then
  if ! command -v node >/dev/null 2>&1; then
    die "检查状态需要 Node.js（>= 22.13）"
  fi
  node "$PACK_DIR/router/scripts/status.mjs"
  exit $?
fi

if [ "$ACTION" = "uninstall" ]; then
  if ! command -v node >/dev/null 2>&1; then
    die "卸载需要 Node.js（>= 22.13）"
  fi
  if [ "$PURGE" = "1" ] && [ "$DRY_RUN" = "1" ]; then
    node "$PACK_DIR/router/scripts/uninstall.mjs" --purge --dry-run
  elif [ "$PURGE" = "1" ]; then
    node "$PACK_DIR/router/scripts/uninstall.mjs" --purge
  elif [ "$DRY_RUN" = "1" ]; then
    node "$PACK_DIR/router/scripts/uninstall.mjs" --dry-run
  else
    node "$PACK_DIR/router/scripts/uninstall.mjs"
  fi
  exit $?
fi

token_in_list() { # token_in_list <token> <comma-list>
  local token="$1" list="$2" t
  local arr=()
  [ -z "$list" ] && return 1
  IFS=',' read -r -a arr <<< "$list"
  for t in "${arr[@]}"; do
    t="$(printf '%s' "$t" | tr -d '[:space:]')"
    [ "$t" = "$token" ] && return 0
  done
  return 1
}

is_in_tokens() { # is_in_tokens <id> <rank> <kind> <comma-list>
  local id="$1" rank="$2" kind="$3" list="$4"
  [ -z "$list" ] && return 1
  token_in_list "all" "$list" && return 0
  token_in_list "$id" "$list" && return 0
  token_in_list "$rank" "$list" && return 0
  token_in_list "#$rank" "$list" && return 0
  token_in_list "$kind" "$list" && return 0
  if [ "$kind" = "skill" ] && token_in_list "skills" "$list"; then return 0; fi
  if [ "$kind" = "tool" ] && token_in_list "tools" "$list"; then return 0; fi
  return 1
}

validate_tokens() { # validate_tokens <label> <comma-list>
  local label="$1" tokens="$2" token id rank kind category name repo fn found
  local arr=()
  [ -z "$tokens" ] && return 0
  IFS=',' read -r -a arr <<< "$tokens"
  for token in "${arr[@]}"; do
    token="$(printf '%s' "$token" | tr -d '[:space:]')"
    [ -z "$token" ] && continue
    [ "$token" = "all" ] && continue
    case "$token" in
      skill-butler|meta|router) continue ;;
    esac
    found=0
    while IFS=$'\t' read -r id rank kind category name repo fn; do
      [ "$id" = "id" ] && continue
      if is_in_tokens "$id" "$rank" "$kind" "$token"; then
        found=1
        break
      fi
    done < "$MANIFEST"
    if [ "$found" != "1" ]; then
      printf '错误：%s 中有未知项目/分类：%s（运行 ./install.sh --list 查看）\n' "$label" "$token" >&2
      exit 2
    fi
  done
}

# 让 lib/common.sh 等看到参数
export AGENTS_OVERRIDE

detect_agents

# 交互式向导：终端里无参数运行，或显式 -i/--interactive
if [ "$INTERACTIVE" = "1" ] || { [ "$ARG_COUNT" = "0" ] && [ -t 0 ] && [ -t 1 ]; }; then
  # shellcheck source=lib/interactive.sh
  . "$PACK_DIR/lib/interactive.sh"
  run_interactive_wizard
fi

validate_tokens "--only" "$ONLY"
validate_tokens "--skip" "$SKIP"
detect_agents

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/skill-butler"
LOG_ROOT="$STATE_DIR/logs"
CACHE_DIR="$PACK_DIR/.cache"
RUN_ID="$(date +%Y%m%d-%H%M%S)"
RUN_DIR="$LOG_ROOT/run-$RUN_ID"
mkdir -p "$RUN_DIR" "$CACHE_DIR" "$LOG_ROOT"
ln -sfn "run-$RUN_ID" "$LOG_ROOT/latest"
NOTES_FILE="$RUN_DIR/notes.log"
: > "$NOTES_FILE"
RESULTS_FILE="$RUN_DIR/results.tsv"
printf 'run\tid\trank\tname\tstatus\tlog\n' > "$RESULTS_FILE"

# shellcheck source=lib/skills.sh
. "$PACK_DIR/lib/skills.sh"
# shellcheck source=lib/tools.sh
. "$PACK_DIR/lib/tools.sh"
# shellcheck source=lib/router.sh
. "$PACK_DIR/lib/router.sh"

tokens_has_router() { # 内置元技能 token：skill-butler / meta / router
  local list="$1"
  token_in_list "skill-butler" "$list" && return 0
  token_in_list "meta" "$list" && return 0
  token_in_list "router" "$list" && return 0
  return 1
}

router_skipped=0
router_install_wanted=0
if tokens_has_router "$SKIP" || token_in_list "all" "$SKIP"; then
  router_skipped=1
fi
if [ "$router_skipped" = "0" ]; then
  if [ -z "$ONLY" ] || tokens_has_router "$ONLY" || token_in_list "all" "$ONLY" || token_in_list "skills" "$ONLY"; then
    router_install_wanted=1
  fi
fi

if [ -n "${AGENT_CSV:-}" ]; then
  AGENT_DISPLAY="$AGENT_CSV"
else
  AGENT_DISPLAY="（未检测到）"
fi

printf '╭──────────────────────────────────────────────╮\n'
printf '│  skill-butler · 11 个精选 Agent 项目一键安装    │\n'
printf '╰──────────────────────────────────────────────╯\n'
printf '项目目录：%s\n' "$PACK_DIR"
printf '目标 Agent：%s\n' "$AGENT_DISPLAY"
printf '日志目录：%s\n' "$RUN_DIR"
if [ "$DRY_RUN" = "1" ]; then
  printf '模式：--dry-run（只打印计划，不修改系统）\n'
fi
if [ -z "${AGENT_CSV:-}" ]; then
  printf '提示：未检测到 Agent（Claude Code / Codex / OpenCode 等）。命令行工具仍会安装，技能类会跳过。\n'
fi

prepare_environment

total=0
ok=0
fail=0

run_component() { # run_component <id> <rank> <category> <name> <fn>
  local id="$1" rank="$2" category="$3" name="$4" fn="$5"
  local log="$RUN_DIR/$id.log" st

  total=$((total + 1))
  printf '\n▶ [%s] #%s %s（%s）\n' "$id" "$rank" "$name" "$category"
  if [ "$DRY_RUN" = "1" ]; then
    printf '  dry-run：以下为计划执行的命令\n'
  fi

  set +e
  if [ "$VERBOSE" = "1" ] && [ "$DRY_RUN" != "1" ]; then
    ( set -e; "$fn" ) </dev/null 2>&1 | tee "$log"
    st=${PIPESTATUS[0]}
  else
    ( set -e; "$fn" ) </dev/null > "$log" 2>&1
    st=$?
  fi
  set -e

  if [ "$DRY_RUN" = "1" ]; then
    cat "$log" | sed 's/^/  /'
  fi

  if [ "$st" = "0" ]; then
    ok=$((ok + 1))
    printf '  ✓ 完成\n'
    printf '%s\t%s\t%s\t%s\tok\t%s\n' "$RUN_ID" "$id" "$rank" "$name" "$id.log" >> "$RESULTS_FILE"
  else
    fail=$((fail + 1))
    printf '  ✗ 失败（退出码 %s），日志末尾：\n' "$st"
    tail -n 20 "$log" | sed 's/^/    /'
    printf '%s\t%s\t%s\t%s\tfailed(%s)\t%s\n' "$RUN_ID" "$id" "$rank" "$name" "$st" "$id.log" >> "$RESULTS_FILE"
  fi
}

while IFS=$'\t' read -r id rank kind category name repo fn; do
  [ "$id" = "id" ] && continue

  if [ -n "$ONLY" ] && ! is_in_tokens "$id" "$rank" "$kind" "$ONLY"; then
    continue
  fi
  if [ -n "$SKIP" ] && is_in_tokens "$id" "$rank" "$kind" "$SKIP"; then
    continue
  fi

  run_component "$id" "$rank" "$category" "$name" "$fn"
done < "$MANIFEST"

if [ "$router_skipped" = "0" ]; then
  if [ "$router_install_wanted" = "1" ]; then
    run_component "skill-butler" "-" "内置元技能" "skill-butler（技能管家）" install_skill_butler
  elif router_is_installed; then
    # 只装/更新了部分项目时，顺手刷新已安装的元技能索引
    refresh_skill_butler_index
  fi
fi

printf '\n════════════════ 安装结果 ════════════════\n'
printf '成功 %s 个 / 失败 %s 个 / 共 %s 个\n' "$ok" "$fail" "$total"

if [ -s "$NOTES_FILE" ]; then
  printf '\n提示与后续步骤：\n'
  cat "$NOTES_FILE"
fi

printf '\n完整日志：%s\n' "$RUN_DIR"
printf '结果文件：%s\n' "$RESULTS_FILE"

if [ "$DRY_RUN" = "1" ]; then
  printf '\n（dry-run 结束，未做任何修改）\n'
elif [ "$fail" -gt 0 ]; then
  printf '\n有项目安装失败：可重跑 ./install.sh --only <失败项目的id> -v 查看详情。\n'
  exit 1
else
  printf '\n全部完成。重启你的 Agent 后即可使用；具体触发命令见 README.md。\n'
fi
