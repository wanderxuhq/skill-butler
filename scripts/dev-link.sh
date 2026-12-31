#!/usr/bin/env bash
# 开发模式：调用 bin/skb build 后把 dist/skills/* 软链到 Agent 技能目录；改 skills/ 后重跑 build 即可生效。
# 安全的默认：只替换/创建本脚本自己的软链；目标已存在真实目录或其它软链时需 --force（先备份）。
set -euo pipefail

PACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKB_BIN="${SKB_BIN:-$PACK_DIR/bin/skb}"
FORCE=0
NO_BUILD=0
TARGETS=()

usage() {
  cat <<'EOF'
用法：./scripts/dev-link.sh [选项]

  --target <dir>   链接目标目录，可多次指定；默认 ~/.agents/skills（以及存在的 ~/.claude/skills、~/.cursor/skills）
  --force          遇到同名真实目录/外部软链时，先备份到 <target>/.skill-butler-dev-backup/<时间戳>/ 再替换
  --no-build       跳过 build，直接用现有 dist/
  -h, --help       显示本帮助
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --target)
      [ $# -ge 2 ] || { printf '错误：--target 需要一个目录参数\n' >&2; exit 2; }
      TARGETS+=("$2")
      shift 2
      ;;
    --target=*)
      TARGETS+=("${1#--target=}")
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --no-build)
      NO_BUILD=1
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

if [ "${#TARGETS[@]}" -eq 0 ]; then
  TARGETS+=("$HOME/.agents/skills")
  [ -d "$HOME/.claude" ] && TARGETS+=("$HOME/.claude/skills")
  [ -d "$HOME/.cursor" ] && TARGETS+=("$HOME/.cursor/skills")
fi

if [ "$NO_BUILD" = "0" ]; then
  if [ ! -x "$SKB_BIN" ]; then
    printf '错误：找不到 %s；可用 cargo build --release --manifest-path tools/skb/Cargo.toml 编译后复制到 bin/skb\n' "$SKB_BIN" >&2
    exit 1
  fi
  "$SKB_BIN" --root "$PACK_DIR" build
fi

DIST_SKILLS="$PACK_DIR/dist/skills"
[ -d "$DIST_SKILLS" ] || { printf '错误：%s 不存在，请先运行 ./scripts/dev-link.sh（或 bin/skb build）\n' "$DIST_SKILLS" >&2; exit 1; }

if [ -f "$HOME/.local/share/skill-butler/refresh-worker.mjs" ]; then
  printf '提示：检测到旧版 skill-butler 运行时；它的启动刷新可能会把 catalog.md 写回旧内容，切换到自有 skill 套件前建议先卸载旧运行时。\n' >&2
fi

# 预检：不带 --force 时，遇到非本脚本创建的软链或真实文件/目录就整体拒绝
conflicts=0
for target in "${TARGETS[@]}"; do
  for skill_src in "$DIST_SKILLS"/*/; do
    name="$(basename "$skill_src")"
    link="$target/$name"
    if [ -e "$link" ] || [ -L "$link" ]; then
      if [ -L "$link" ] && [ "$(readlink -f "$link" 2>/dev/null || true)" = "$(readlink -f "$skill_src")" ]; then
        continue
      fi
      if [ "$FORCE" = "0" ]; then
        printf '冲突：%s 已存在（不是本脚本指向 dist 的软链）；备份/替换请加 --force\n' "$link" >&2
        conflicts=$((conflicts + 1))
      fi
    fi
  done
done
if [ "$conflicts" -gt 0 ]; then
  printf '共 %s 个冲突，本次未做任何修改。\n' "$conflicts" >&2
  exit 1
fi

stamp="$(date +%Y%m%d-%H%M%S)"
linked=0
backed_up=0
for target in "${TARGETS[@]}"; do
  mkdir -p "$target"
  target_linked=0
  for skill_src in "$DIST_SKILLS"/*/; do
    name="$(basename "$skill_src")"
    link="$target/$name"
    src_real="$(readlink -f "$skill_src")"
    if [ -L "$link" ] && [ "$(readlink -f "$link" 2>/dev/null || true)" = "$src_real" ]; then
      linked=$((linked + 1))
      target_linked=$((target_linked + 1))
      continue
    fi
    if [ -e "$link" ] || [ -L "$link" ]; then
      backup_dir="$target/.skill-butler-dev-backup/$stamp"
      mkdir -p "$backup_dir"
      mv "$link" "$backup_dir/$name"
      backed_up=$((backed_up + 1))
    fi
    ln -s "$src_real" "$link"
    linked=$((linked + 1))
    target_linked=$((target_linked + 1))
  done
  stale=0
  for link in "$target"/*; do
    [ -L "$link" ] || continue
    name="$(basename "$link")"
    if [ -d "$DIST_SKILLS/$name" ]; then continue; fi
    raw="$(readlink "$link" 2>/dev/null || true)"
    case "$raw" in
      "$PACK_DIR"/dist/skills/*)
        rm -f -- "$link"
        stale=$((stale + 1))
        ;;
    esac
  done
  if [ "$stale" -gt 0 ]; then
    printf '已移除 %s 个失效软链 -> %s\n' "$stale" "$target"
  fi
  printf '已链接 %s 个 skill -> %s\n' "$target_linked" "$target"
done

printf '完成：%s 个链接，%s 个旧条目已备份。\n' "$linked" "$backed_up"
