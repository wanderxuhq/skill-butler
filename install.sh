#!/usr/bin/env bash
# skill-butler one-command installer: download/read an archive, build dist, and link into Agent directories.
# Usage: curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
#       bash install.sh [--home DIR] [--ref REF] [--target DIR]... [--force]
set -euo pipefail

REPO="wanderxuhq/skill-butler"
REF="${SKILL_BUTLER_REF:-main}"
HOME_DIR="${SKILL_BUTLER_HOME:-$HOME/.local/share/skill-butler}"
FORCE=0
TARGETS=()

usage() {
  cat <<'EOF'
skill-butler one-command installer

Usage:
  curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
  bash install.sh [options]

Options:
  --home <dir>     Install directory (default: ~/.local/share/skill-butler; or SKILL_BUTLER_HOME)
  --ref <ref>      Branch/tag to download (default: main; or SKILL_BUTLER_REF)
  --target <dir>   Agent skill directory to link into, repeatable; default: ~/.agents/skills and existing ~/.claude/skills, ~/.cursor/skills
  --force          Back up and replace existing real directories/external symlinks at the target; back up conflicting ~/.local/bin/skb
  -h, --help       Show this help

The script downloads the repository archive into a temp directory, copies it to the install directory, builds dist/, links skills into Agent directories, creates the CLI link at ~/.local/bin/skb, and runs skb doctor.
Existing symlinks at the same install paths (same-path reinstall/upgrade) are kept; old symlinks pointing elsewhere need --force.
When run from a local checkout, the script uses the local sources instead of downloading.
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

if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/skills" ] && [ -d "$SCRIPT_DIR/bin" ] && [ -f "$SCRIPT_DIR/scripts/dev-link.sh" ]; then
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
  [ -n "$SRC" ] && [ -d "$SRC/skills" ] && [ -d "$SRC/bin" ] && [ -f "$SRC/scripts/dev-link.sh" ] || fail "unexpected archive layout (missing skills/, bin/, or scripts/dev-link.sh)"
fi

if [ -e "$HOME_DIR" ]; then
  if [ "$(cd "$HOME_DIR" && pwd -P)" = "$(cd "$SRC" && pwd -P)" ]; then
    fail "install directory must differ from the source directory: $HOME_DIR; choose another --home or use ./scripts/dev-link.sh directly"
  fi
fi

# 2. Assemble the staging directory and build dist
STAGE="${HOME_DIR}.stage.$$"
rm -rf "$STAGE"
mkdir -p "$STAGE/bin" "$STAGE/scripts" "$STAGE/tools/skb"
cp -R "$SRC/skills" "$STAGE/skills"
cp -R "$SRC/shared" "$STAGE/shared"
cp "$SRC/scripts/dev-link.sh" "$STAGE/scripts/dev-link.sh"
chmod 755 "$STAGE/scripts/dev-link.sh"
if [ -d "$SRC/tools/skb/src" ]; then
  cp -R "$SRC/tools/skb/src" "$STAGE/tools/skb/src"
  cp "$SRC/tools/skb/Cargo.toml" "$STAGE/tools/skb/Cargo.toml"
  [ -f "$SRC/tools/skb/Cargo.lock" ] && cp "$SRC/tools/skb/Cargo.lock" "$STAGE/tools/skb/Cargo.lock"
fi
[ -f "$SRC/README.md" ] && cp "$SRC/README.md" "$STAGE/README.md"

# Auto-select a usable skb for this platform: platform-named prebuilt first, then generic bin/skb, then cargo build
os="$(uname -s | tr '[:upper:]' '[:lower:]')"
arch="$(uname -m)"
case "$arch" in arm64|aarch64) arch="aarch64" ;; x86_64|amd64) arch="x86_64" ;; esac
prebuilt=""
for candidate in "$SRC/bin/skb-${os}-${arch}" "$SRC/bin/skb"; do
  if [ -f "$candidate" ] && [ -x "$candidate" ] && "$candidate" --version >/dev/null 2>&1; then
    prebuilt="$candidate"
    break
  fi
done
if [ -n "$prebuilt" ]; then
  cp "$prebuilt" "$STAGE/bin/skb"
  chmod 755 "$STAGE/bin/skb"
else
  printf 'Building skb for this platform with cargo...\n'
  if command -v cargo >/dev/null 2>&1 && [ -f "$STAGE/tools/skb/Cargo.toml" ]; then
    cargo build --release --quiet --manifest-path "$STAGE/tools/skb/Cargo.toml" || { rm -rf "$STAGE"; fail "cargo failed to build skb"; }
    cp "$STAGE/tools/skb/target/release/skb" "$STAGE/bin/skb"
    chmod 755 "$STAGE/bin/skb"
    rm -rf "$STAGE/tools/skb/target"
  else
    fail "no prebuilt skb is usable on this platform and cargo was not found; install a Rust toolchain and retry"
  fi
fi
"$STAGE/bin/skb" --root "$STAGE" build || { rm -rf "$STAGE"; fail "failed to build dist"; }

# Check target link conflicts before replacing an existing installation, so a
# refused link run leaves the old install directory and links untouched.
EFFECTIVE_TARGETS=(${TARGETS[@]+"${TARGETS[@]}"})
if [ "${#EFFECTIVE_TARGETS[@]}" -eq 0 ]; then
  targets_out="$("$STAGE/bin/skb" targets)" || { rm -rf "$STAGE"; fail "cannot list default target directories"; }
  while IFS= read -r t; do
    [ -n "$t" ] && EFFECTIVE_TARGETS+=("$t")
  done <<< "$targets_out"
fi
if [ "$FORCE" = "0" ]; then
  conflicts=0
  for target in "${EFFECTIVE_TARGETS[@]}"; do
    for skill_src in "$STAGE"/dist/skills/*/; do
      name="$(basename "$skill_src")"
      link="$target/$name"
      if [ -e "$link" ] || [ -L "$link" ]; then
        same=0
        if [ -L "$link" ]; then
          desired="$HOME_DIR/dist/skills/$name"
          raw="$(readlink "$link" 2>/dev/null || true)"
          if [ "$raw" = "$desired" ]; then
            same=1
          else
            link_real="$(resolve_path "$link" 2>/dev/null || true)"
            desired_real="$(resolve_path "$desired" 2>/dev/null || true)"
            if [ -n "$link_real" ] && [ "$link_real" = "$desired_real" ]; then
              same=1
            fi
          fi
        fi
        if [ "$same" = "0" ]; then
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

# 4. Create ~/.local/bin/skb (handle existing files safely)
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
mkdir -p "$BIN_DIR"
BIN_LINK="$BIN_DIR/skb"
if [ -e "$BIN_LINK" ] || [ -L "$BIN_LINK" ]; then
  current="$(resolve_path "$BIN_LINK" 2>/dev/null || true)"
  desired="$(resolve_path "$HOME_DIR/bin/skb" 2>/dev/null || true)"
  if [ "$current" != "$desired" ]; then
    if [ "$FORCE" = "1" ]; then
      mv "$BIN_LINK" "${BIN_LINK}.bak.$(date +%Y%m%d-%H%M%S)"
      ln -s "$HOME_DIR/bin/skb" "$BIN_LINK"
    else
      printf 'Note: %s already exists (not a link from this suite); leaving it untouched. Use %s/bin/skb directly, or rerun with --force\n' "$BIN_LINK" "$HOME_DIR" >&2
    fi
  fi
else
  ln -s "$HOME_DIR/bin/skb" "$BIN_LINK"
fi

# 5. Link skills into Agent directories and verify
link_args=(--no-build)
[ "$FORCE" = "1" ] && link_args+=(--force)
if [ "${#TARGETS[@]}" -gt 0 ]; then
  for t in "${TARGETS[@]}"; do link_args+=(--target "$t"); done
fi
"$HOME_DIR/scripts/dev-link.sh" "${link_args[@]}"

doctor_args=()
if [ "${#TARGETS[@]}" -gt 0 ]; then
  for t in "${TARGETS[@]}"; do doctor_args+=(--target "$t"); done
fi
"$HOME_DIR/bin/skb" --root "$HOME_DIR" doctor "${doctor_args[@]}" || fail "post-install check failed; run $HOME_DIR/bin/skb doctor for details"
INSTALL_DONE=1

printf '\nInstallation complete:\n'
printf '  Suite directory: %s\n' "$HOME_DIR"
printf '  CLI: %s (if PATH includes %s, run `skb` directly)\n' "$HOME_DIR/bin/skb" "$BIN_DIR"
printf '  Entry skill: ss\n'
printf '  Reopen your Agent or start a new session to activate.\n'
