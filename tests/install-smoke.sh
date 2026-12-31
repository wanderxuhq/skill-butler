#!/usr/bin/env bash
# Smoke-test install.sh / dev-link.sh in an isolated temporary HOME.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/skb-install-smoke.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fail() {
  printf 'install-smoke: %s\n' "$*" >&2
  exit 1
}

export HOME="$TMP/home"
mkdir -p "$HOME/.claude"
INSTALL="$TMP/install"
TARGET="$HOME/.agents/skills"

# Fresh install.
bash "$ROOT/install.sh" --home "$INSTALL" --target "$TARGET" >/dev/null
[ -x "$INSTALL/bin/skb" ] || fail "missing installed skb"
[ -L "$TARGET/ss" ] || fail "missing ss symlink"
[ -L "$HOME/.local/bin/skb" ] || fail "missing skb CLI link"
"$INSTALL/bin/skb" --root "$INSTALL" doctor --target "$TARGET" >/dev/null || fail "doctor failed after fresh install"

# Default targets resolve through skb targets (existing ~/.claude gets linked).
"$INSTALL/scripts/dev-link.sh" --no-build >/dev/null
[ -L "$HOME/.agents/skills/ss" ] || fail "default ~/.agents/skills not linked"
[ -L "$HOME/.claude/skills/ss" ] || fail "existing ~/.claude/skills not linked"

# Reinstall over the same paths, then stale dist-owned link cleanup.
bash "$ROOT/install.sh" --home "$INSTALL" --target "$TARGET" >/dev/null
ln -s "$INSTALL/dist/skills/removed-skill" "$TARGET/removed-skill"
bash "$ROOT/install.sh" --home "$INSTALL" --target "$TARGET" >/dev/null
[ ! -L "$TARGET/removed-skill" ] || fail "stale symlink was not removed"

# A conflicting real directory without --force aborts before replacing the install dir.
rm "$TARGET/clarify"
mkdir "$TARGET/clarify"
echo marker > "$TARGET/clarify/marker"
echo sentinel > "$INSTALL/sentinel"
if bash "$ROOT/install.sh" --home "$INSTALL" --target "$TARGET" >/dev/null 2>&1; then
  fail "install should refuse a conflicting target without --force"
fi
[ -f "$INSTALL/sentinel" ] || fail "conflict refusal replaced the existing install dir"
[ -f "$TARGET/clarify/marker" ] || fail "conflict refusal modified the conflicting target"

# --force backs up the conflict and links instead.
bash "$ROOT/install.sh" --home "$INSTALL" --target "$TARGET" --force >/dev/null
[ -L "$TARGET/clarify" ] || fail "--force did not replace the conflicting directory"
find "$TARGET/.skill-butler-dev-backup" -name clarify -type d | grep -q . || fail "--force did not back up the conflict"

printf 'install-smoke: ok\n'
