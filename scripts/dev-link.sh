#!/usr/bin/env bash
# Dev mode: call bin/skb build, then symlink dist/skills/* into Agent skill directories; rerun build after editing skills/ to update.
# Safe defaults: only replace/create symlinks owned by this script; use --force (with backup) for existing real directories or foreign symlinks.
set -euo pipefail

PACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKB_BIN="${SKB_BIN:-$PACK_DIR/bin/skb}"
FORCE=0
NO_BUILD=0
TARGETS=()

usage() {
  cat <<'EOF'
Usage: ./scripts/dev-link.sh [options]

  --target <dir>   Target directory to link into, repeatable; default: ~/.agents/skills (and existing ~/.claude/skills, ~/.cursor/skills)
  --force          Back up existing real directories/external symlinks to <target>/.skill-butler-dev-backup/<timestamp>/ before replacing
  --no-build       Skip build and use the existing dist/
  -h, --help       Show this help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --target)
      [ $# -ge 2 ] || { printf 'error: --target needs a directory\n' >&2; exit 2; }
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
      printf 'error: unknown argument %s\n\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

resolve_path() {
  # Physical path without GNU-only `readlink -f` (macOS ships BSD readlink).
  local target="$1" dir base
  while [ -L "$target" ]; do
    dir="$(cd -P "$(dirname "$target")" 2>/dev/null && pwd -P)" || return 1
    base="$(readlink "$target")" || return 1
    case "$base" in
      /*) target="$base" ;;
      *) target="$dir/$base" ;;
    esac
  done
  dir="$(cd -P "$(dirname "$target")" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s\n' "$dir" "$(basename "$target")"
}

if [ "${#TARGETS[@]}" -eq 0 ]; then
  if [ ! -x "$SKB_BIN" ]; then
    printf 'error: cannot run %s to list default Agent skill directories; pass --target or build skb\n' "$SKB_BIN" >&2
    exit 1
  fi
  targets_out="$("$SKB_BIN" targets)" || { printf 'error: `%s targets` failed\n' "$SKB_BIN" >&2; exit 1; }
  while IFS= read -r t; do
    [ -n "$t" ] && TARGETS+=("$t")
  done <<< "$targets_out"
fi

if [ "$NO_BUILD" = "0" ]; then
  if [ ! -x "$SKB_BIN" ]; then
    printf 'error: cannot find %s; build it with cargo build --release --manifest-path tools/skb/Cargo.toml and copy to bin/skb\n' "$SKB_BIN" >&2
    exit 1
  fi
  "$SKB_BIN" --root "$PACK_DIR" build
fi

DIST_SKILLS="$PACK_DIR/dist/skills"
[ -d "$DIST_SKILLS" ] || { printf 'error: %s does not exist; run ./scripts/dev-link.sh first (or bin/skb build)\n' "$DIST_SKILLS" >&2; exit 1; }

if [ -f "$HOME/.local/share/skill-butler/refresh-worker.mjs" ]; then
  printf 'Note: legacy skill-butler runtime detected; its startup refresh may write the old catalog back. Uninstall the old runtime before switching to this suite.\n' >&2
fi

# Preflight: without --force, refuse the whole run on symlinks not created by this script or real files/directories
conflicts=0
for target in "${TARGETS[@]}"; do
  for skill_src in "$DIST_SKILLS"/*/; do
    name="$(basename "$skill_src")"
    link="$target/$name"
    if [ -e "$link" ] || [ -L "$link" ]; then
      if [ -L "$link" ] && [ "$(resolve_path "$link" 2>/dev/null || true)" = "$(resolve_path "$skill_src" 2>/dev/null || true)" ]; then
        continue
      fi
      if [ "$FORCE" = "0" ]; then
        printf 'Conflict: %s already exists (not a symlink to dist/ from this script); use --force to back up and replace\n' "$link" >&2
        conflicts=$((conflicts + 1))
      fi
    fi
  done
done
if [ "$conflicts" -gt 0 ]; then
  printf '%s conflict(s); no changes were made.\n' "$conflicts" >&2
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
    src_real="$(resolve_path "$skill_src")"
    if [ -L "$link" ] && [ "$(resolve_path "$link" 2>/dev/null || true)" = "$src_real" ]; then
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
    printf 'Removed %s stale symlink(s) -> %s\n' "$stale" "$target"
  fi
  printf 'Linked %s skill(s) -> %s\n' "$target_linked" "$target"
done

printf 'Done: %s link(s), %s old item(s) backed up.\n' "$linked" "$backed_up"
