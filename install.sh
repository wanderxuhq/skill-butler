#!/usr/bin/env bash
# skill-butler one-command installer: copy the suite content and link skills into Agent directories.
# Usage: curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
#       bash install.sh [--home DIR] [--ref REF] [--target DIR]... [--force]
set -euo pipefail

REPO="wanderxuhq/skill-butler"
REF="${SKILL_BUTLER_REF:-main}"
HOME_DIR="${SKILL_BUTLER_HOME:-$HOME/.local/share/skill-butler}"
FORCE=0
UNINSTALL=0
TARGETS=()

usage() {
  cat <<'EOF'
skill-butler one-command installer

Usage:
  curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
  bash install.sh [options]
  bash install.sh --uninstall [--home <dir>] [--target <dir>]...

Options:
  --home <dir>     Install directory (default: ~/.local/share/skill-butler; or SKILL_BUTLER_HOME)
  --ref <ref>      Branch/tag to download (default: main; or SKILL_BUTLER_REF)
  --target <dir>   Agent skill directory to link into, repeatable; default: ~/.agents/skills and existing ~/.claude/skills, ~/.cursor/skills
  --force          Back up and replace existing real directories/external symlinks at the target
  --uninstall      Remove suite-owned links from the targets and delete the install directory
  -h, --help       Show this help

The script downloads the repository archive into a temp directory, copies the suite
to the install directory, and links source skill directories into Agent directories.
When run from a local checkout, the script uses the local sources instead of downloading.
--uninstall only removes symlinks pointing into the install directory and leaves
unrelated files, real directories, and .skill-butler-dev-backup backups untouched.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --home)
      [ $# -ge 2 ] || { printf 'error: --home needs a directory\n' >&2; exit 2; }
      HOME_DIR="$2"
      shift 2
      ;;
    --home=*)
      HOME_DIR="${1#--home=}"
      shift
      ;;
    --ref)
      [ $# -ge 2 ] || { printf 'error: --ref needs a value\n' >&2; exit 2; }
      REF="$2"
      shift 2
      ;;
    --ref=*)
      REF="${1#--ref=}"
      shift
      ;;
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
    --uninstall)
      UNINSTALL=1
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

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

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

case "$HOME_DIR" in
  /*) ;;
  *) HOME_DIR="$(pwd -P)/$HOME_DIR" ;;
esac

EFFECTIVE_TARGETS=(${TARGETS[@]+"${TARGETS[@]}"})
if [ "${#EFFECTIVE_TARGETS[@]}" -eq 0 ]; then
  EFFECTIVE_TARGETS=("$HOME/.agents/skills")
  [ -d "$HOME/.claude" ] && EFFECTIVE_TARGETS+=("$HOME/.claude/skills")
  [ -d "$HOME/.cursor" ] && EFFECTIVE_TARGETS+=("$HOME/.cursor/skills")
fi

if [ "$UNINSTALL" = "1" ]; then
  [ "$HOME_DIR" != "/" ] || fail "refusing to uninstall /"
  if [ -e "$HOME_DIR" ] && [ ! -d "$HOME_DIR/skills" ]; then
    fail "not a skill-butler install directory (missing skills/): $HOME_DIR"
  fi
  HOME_PHYS="$(resolve_path "$HOME_DIR" 2>/dev/null || printf '%s' "$HOME_DIR")"

  is_suite_link() {
    case "$1" in
      "$HOME_DIR"/skills/*|"$HOME_DIR"/dist/skills/*|"$HOME_PHYS"/skills/*|"$HOME_PHYS"/dist/skills/*) return 0 ;;
      *) return 1 ;;
    esac
  }

  removed=0
  for target in "${EFFECTIVE_TARGETS[@]}"; do
    [ -d "$target" ] || continue
    target_removed=0
    for link in "$target"/*; do
      [ -L "$link" ] || continue
      raw="$(readlink "$link" 2>/dev/null || true)"
      if is_suite_link "$raw"; then
        rm -f -- "$link"
        target_removed=$((target_removed + 1))
      fi
    done
    if [ "$target_removed" -gt 0 ]; then
      printf 'Removed %s link(s) from %s\n' "$target_removed" "$target"
      removed=$((removed + target_removed))
    fi
  done
  if [ -e "$HOME_DIR" ] || [ -L "$HOME_DIR" ]; then
    rm -rf -- "$HOME_DIR" || fail "cannot remove install directory: $HOME_DIR"
    printf 'Removed install directory: %s\n' "$HOME_DIR"
  fi
  printf 'Uninstall complete (%s link(s) removed).\n' "$removed"
  exit 0
fi

# 1. Find the source: local checkout uses its own sources; piped/standalone script downloads the archive
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ]; then
  SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd -P)"
fi

TMP_DIR="$(mktemp -d)"
STAGE=""
BACKUP=""
SWAPPED=0
INSTALL_DONE=0

cleanup() {
  rm -rf "$TMP_DIR" 2>/dev/null || true
  if [ -n "$STAGE" ]; then
    rm -rf "$STAGE" 2>/dev/null || true
  fi
  if [ -n "$BACKUP" ] && [ -e "$BACKUP" ]; then
    if [ "$INSTALL_DONE" = "1" ]; then
      rm -rf "$BACKUP" 2>/dev/null || true
    else
      if [ "$SWAPPED" = "1" ]; then
        rm -rf "$HOME_DIR" 2>/dev/null || true
      fi
      mv "$BACKUP" "$HOME_DIR" 2>/dev/null || true
    fi
  elif [ "$SWAPPED" = "1" ] && [ "$INSTALL_DONE" = "0" ]; then
    rm -rf "$HOME_DIR" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/skills" ] && [ -d "$SCRIPT_DIR/shared" ] && [ -f "$SCRIPT_DIR/scripts/dev-link.sh" ]; then
  SRC="$SCRIPT_DIR"
  printf 'Using local sources: %s\n' "$SRC"
else
  URL="${SKILL_BUTLER_TARBALL_URL:-https://github.com/${REPO}/archive/${REF}.tar.gz}"
  ARCHIVE="$TMP_DIR/source.tar.gz"
  printf 'Downloading %s\n' "$URL"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$URL" -o "$ARCHIVE" || fail "download failed: $URL"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$ARCHIVE" "$URL" || fail "download failed: $URL"
  else
    fail "curl or wget is required to download the archive"
  fi
  mkdir -p "$TMP_DIR/extract"
  tar -xzf "$ARCHIVE" -C "$TMP_DIR/extract" || fail "failed to extract the archive"
  SRC="$(find "$TMP_DIR/extract" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  [ -n "$SRC" ] && [ -d "$SRC/skills" ] && [ -d "$SRC/shared" ] && [ -f "$SRC/scripts/dev-link.sh" ] || fail "unexpected archive layout (missing skills/, shared/, or scripts/dev-link.sh)"
fi

if [ -e "$HOME_DIR" ]; then
  if [ "$(cd "$HOME_DIR" && pwd -P)" = "$(cd "$SRC" && pwd -P)" ]; then
    fail "install directory must differ from the source directory: $HOME_DIR; choose another --home or use ./scripts/dev-link.sh directly"
  fi
fi

# 2. Assemble the staging directory
STAGE="${HOME_DIR}.stage.$$"
rm -rf "$STAGE"
mkdir -p "$STAGE/scripts"
cp -R "$SRC/skills" "$STAGE/skills"
cp -R "$SRC/shared" "$STAGE/shared"
cp "$SRC/scripts/dev-link.sh" "$STAGE/scripts/dev-link.sh"
chmod 755 "$STAGE/scripts/dev-link.sh"
[ -f "$SRC/README.md" ] && cp "$SRC/README.md" "$STAGE/README.md"

owned_by_suite() {
  local raw="$1"
  case "$raw" in
    "$HOME_DIR"/skills/*|"$HOME_DIR"/dist/skills/*) return 0 ;;
    *) return 1 ;;
  esac
}

if [ "$FORCE" = "0" ]; then
  conflicts=0
  for target in "${EFFECTIVE_TARGETS[@]}"; do
    for skill_src in "$STAGE"/skills/*/; do
      name="$(basename "$skill_src")"
      link="$target/$name"
      if [ -e "$link" ] || [ -L "$link" ]; then
        same=0
        owned=0
        if [ -L "$link" ]; then
          desired="$HOME_DIR/skills/$name"
          raw="$(readlink "$link" 2>/dev/null || true)"
          if [ "$raw" = "$desired" ]; then
            same=1
          fi
          if [ "$same" = "0" ] && [ -n "$(resolve_path "$link" 2>/dev/null || true)" ] && [ "$(resolve_path "$link" 2>/dev/null || true)" = "$(resolve_path "$desired" 2>/dev/null || true)" ]; then
            same=1
          fi
          if owned_by_suite "$raw"; then owned=1; fi
        fi
        if [ "$same" = "0" ] && [ "$owned" = "0" ]; then
          printf 'Conflict: %s already exists (not a symlink owned by this suite); use --force to back up and replace\n' "$link" >&2
          conflicts=$((conflicts + 1))
        fi
      fi
    done
  done
  if [ "$conflicts" -gt 0 ]; then
    rm -rf "$STAGE"
    fail "$conflicts conflict(s); no changes were made (use --force to back up and replace)"
  fi
fi

# 3. Replace the install directory atomically (keep the old directory on failure)
mkdir -p "$(dirname "$HOME_DIR")"
if [ -e "$HOME_DIR" ]; then
  BACKUP="${HOME_DIR}.old.$$"
  rm -rf "$BACKUP"
  mv "$HOME_DIR" "$BACKUP" || { rm -rf "$STAGE"; fail "cannot back up old install directory: $HOME_DIR"; }
fi
if ! mv "$STAGE" "$HOME_DIR"; then
  fail "cannot write install directory: $HOME_DIR"
fi
SWAPPED=1
STAGE=""

# 4. Link source skills into Agent directories and verify
link_args=()
[ "$FORCE" = "1" ] && link_args+=(--force)
if [ "${#TARGETS[@]}" -gt 0 ]; then
  for t in "${TARGETS[@]}"; do link_args+=(--target "$t"); done
fi
"$HOME_DIR/scripts/dev-link.sh" "${link_args[@]}"

for target in "${EFFECTIVE_TARGETS[@]}"; do
  for skill_src in "$HOME_DIR"/skills/*/; do
    name="$(basename "$skill_src")"
    [ -L "$target/$name" ] || fail "post-install check failed: $target/$name is not a symlink"
  done
done
INSTALL_DONE=1

printf '\nInstallation complete:\n'
printf '  Suite directory: %s\n' "$HOME_DIR"
printf '  Entry skill: ss\n'
printf '  Reopen your Agent or start a new session to activate.\n'
