#!/usr/bin/env bash
# Smoke-test install.sh / dev-link.sh in an isolated temporary HOME.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/skill-butler-install-smoke.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fail() {
  printf 'install-smoke: %s\n' "$*" >&2
  exit 1
}

export HOME="$TMP/home"
mkdir -p "$HOME/.claude"
INSTALL="$TMP/install"
TARGET="$HOME/.agents/skills"

# Fresh install works directly from source skills, with no dist, binary, or skb.
bash "$ROOT/install.sh" --home "$INSTALL" --target "$TARGET" >/dev/null
[ -d "$INSTALL/skills/ss" ] || fail "missing installed source skills"
[ ! -e "$INSTALL/dist" ] || fail "unexpected dist directory after install"
[ ! -e "$INSTALL/bin/skb" ] || fail "unexpected bundled skb binary after install"
[ ! -e "$HOME/.local/bin/skb" ] || fail "installer should not create a skb CLI link"
[ -L "$TARGET/ss" ] || fail "missing ss symlink"
[ -f "$TARGET/ss/references/catalog.md" ] || fail "catalog not reachable through ss symlink"
[ -f "$TARGET/implement/references/shared/coding-principles.md" ] || fail "shared rules not reachable through skill symlink"

# Default targets link into ~/.agents/skills and existing ~/.claude/skills.
"$INSTALL/scripts/dev-link.sh" >/dev/null
[ -L "$HOME/.agents/skills/ss" ] || fail "default ~/.agents/skills not linked"
[ -L "$HOME/.claude/skills/ss" ] || fail "existing ~/.claude/skills not linked"

# Reinstall over the same paths, replacing legacy dist-owned links and cleaning stale ones.
rm -f "$TARGET/ss"
ln -s "$INSTALL/dist/skills/ss" "$TARGET/ss"
ln -s "$INSTALL/dist/skills/removed-skill" "$TARGET/removed-skill"
bash "$ROOT/install.sh" --home "$INSTALL" --target "$TARGET" >/dev/null
[ -L "$TARGET/ss" ] || fail "ss symlink lost after upgrade"
[ "$(readlink "$TARGET/ss")" = "$INSTALL/skills/ss" ] || fail "legacy dist link was not upgraded to source skills"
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

# Uninstall removes the install dir and suite-owned links, leaving other links and backups intact.
ln -s "$TMP/keep-me" "$TARGET/unrelated-skill"
bash "$ROOT/install.sh" --uninstall --home "$INSTALL" --target "$TARGET" >/dev/null
[ ! -e "$INSTALL" ] || fail "uninstall left the install directory"
[ ! -L "$TARGET/ss" ] || fail "uninstall left a suite symlink in the target"
[ -L "$TARGET/unrelated-skill" ] || fail "uninstall removed an unrelated symlink"
[ -d "$TARGET/.skill-butler-dev-backup" ] || fail "uninstall removed backups"

# Default targets are cleaned too, and uninstalling again is harmless.
bash "$ROOT/install.sh" --uninstall --home "$INSTALL" >/dev/null
[ ! -L "$HOME/.agents/skills/ss" ] || fail "uninstall left the default ~/.agents/skills link"
[ ! -L "$HOME/.claude/skills/ss" ] || fail "uninstall left the default ~/.claude/skills link"
bash "$ROOT/install.sh" --uninstall --home "$INSTALL" >/dev/null

# Uninstall refuses to delete a directory that is not a suite install.
mkdir -p "$TMP/not-a-suite"
echo keep > "$TMP/not-a-suite/keep.txt"
if bash "$ROOT/install.sh" --uninstall --home "$TMP/not-a-suite" >/dev/null 2>&1; then
  fail "uninstall should refuse a directory without skills/"
fi
[ -f "$TMP/not-a-suite/keep.txt" ] || fail "uninstall deleted a non-suite directory"

printf 'install-smoke: ok\n'
