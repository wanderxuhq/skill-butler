#!/usr/bin/env bash
# Agent 友好的 skill-butler 安装/更新入口：把目标 id 转成 install.sh --only <id>
# 例：agent-install.sh ecc
#     agent-install.sh ecc --project /path/to/project
#     agent-install.sh graphify archify --dry-run
set -euo pipefail

usage() {
  cat <<'EOF'
用法：agent-install.sh <项目id|组> [更多id...] [选项]

把 skill-butler 组件（skill / 插件 / CLI / 脚本 / 项目级适配）装到本机，等价于：
  <skill-butler>/install.sh --only <id1,id2,...> [选项]

常用 id / 别名：
  ecc, graphify, caveman, archify, understand-anything (understand),
  rtk, spec-kit (spec), agent-reach (reach), matt-skills (matt),
  karpathy-skills (karpathy), ponytail, skill-butler (meta)
  以及组：skills, tools, all

选项（透传给 install.sh）：
  --project <目录>   指定项目目录；OpenCode 版 ECC 会安装到 <目录>/.opencode
                     不传时如果当前目录在 git 仓库/项目根内自动识别当前项目
  --dry-run          只显示将执行的命令
  --no-hooks         装 skill-butler 时不写启动钩子
  --agents <列表>    仅安装到指定 Agent（claude-code,codex,opencode,...）
  -v, --verbose      实时输出
  -h, --help         显示帮助

例：
  agent-install.sh ecc
  agent-install.sh ecc --project ./my-app
  agent-install.sh graphify archify
  agent-install.sh skills
EOF
}

die() {
  printf 'agent-install：%s\n' "$*" >&2
  exit 2
}

RUNTIME_DIR="${SKILL_BUTLER_HOME:-$HOME/.local/share/skill-butler}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
pack_dir=""

if [ -n "${SKILL_BUTLER_PACK_DIR:-}" ] && [ -f "$SKILL_BUTLER_PACK_DIR/install.sh" ]; then
  pack_dir="$SKILL_BUTLER_PACK_DIR"
fi
if [ -z "$pack_dir" ] && [ -f "$RUNTIME_DIR/config.json" ] && command -v node >/dev/null 2>&1; then
  pack_dir="$(node -e '
try {
  const c = JSON.parse(require("node:fs").readFileSync(process.argv[1], "utf8"));
  if (typeof c.packDir === "string") process.stdout.write(c.packDir);
} catch {}
' "$RUNTIME_DIR/config.json" 2>/dev/null || true)"
fi
if [ -z "$pack_dir" ] && [ -f "$HERE/install.sh" ] && [ -f "$HERE/manifest.tsv" ]; then
  pack_dir="$HERE"
fi
if [ -z "$pack_dir" ]; then
  cand="$(cd "$HERE/../.." 2>/dev/null && pwd || true)"
  if [ -f "$cand/install.sh" ] && [ -f "$cand/manifest.tsv" ]; then
    pack_dir="$cand"
  fi
fi
if [ -z "$pack_dir" ] || [ ! -f "$pack_dir/install.sh" ]; then
  printf 'agent-install：找不到 skill-butler 仓库的安装脚本。请先运行 ./install.sh --only skill-butler 更新，或设置 SKILL_BUTLER_PACK_DIR。\n' >&2
  exit 1
fi

raw_targets=""
opts=()
has_opts=0
add_opt() {
  opts+=("$@")
  has_opts=1
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --project)
      [ $# -ge 2 ] || die "--project 需要一个目录参数"
      add_opt --project "$2"
      shift 2
      ;;
    --project=*)
      add_opt "$1"
      shift
      ;;
    --agents)
      [ $# -ge 2 ] || die "--agents 需要一个参数"
      add_opt --agents "$2"
      shift 2
      ;;
    --agents=*)
      add_opt "$1"
      shift
      ;;
    --dry-run|--no-hooks|-v|--verbose|-y|--yes)
      add_opt "$1"
      shift
      ;;
    --*)
      die "未知选项：$1（用 --help 查看用法）"
      ;;
    -*)
      die "未知选项：$1（用 --help 查看用法）"
      ;;
    *)
      raw_targets="${raw_targets:+$raw_targets,}$1"
      shift
      ;;
  esac
done

if [ -z "$raw_targets" ]; then
  usage >&2
  exit 2
fi

# 常见叫法归一化
resolved=""
arr=()
IFS=',' read -r -a arr <<< "$raw_targets"
for raw in "${arr[@]}"; do
  t="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
  [ -z "$t" ] && continue
  case "$t" in
    understand|understand_anything) t="understand-anything" ;;
    karpathy|karpathy_skills|karpathy-skills) t="karpathy-skills" ;;
    matt|matt_skills|matt-skills) t="matt-skills" ;;
    spec|spec_kit|spec-kit) t="spec-kit" ;;
    reach|agent_reach|agent-reach) t="agent-reach" ;;
    butler|meta|skill_butler|skill-butler) t="skill-butler" ;;
  esac
  resolved="${resolved:+$resolved,}$t"
done
[ -n "$resolved" ] || die "没有指定要安装的项目"

if [ "$has_opts" = "1" ]; then
  exec "$pack_dir/install.sh" --only "$resolved" "${opts[@]}"
else
  exec "$pack_dir/install.sh" --only "$resolved"
fi
