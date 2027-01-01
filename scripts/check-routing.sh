#!/usr/bin/env bash
# Check suite routing fixtures (prompt<TAB>expected lead skill) against SKILL.md triggers.
set -euo pipefail

PACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CASES="${1:-$PACK_DIR/tests/routing-cases.tsv}"

[ -f "$CASES" ] || { printf 'error: fixture file not found: %s\n' "$CASES" >&2; exit 1; }

TRIGGERS="$(mktemp "${TMPDIR:-/tmp}/skill-butler-triggers.XXXXXX")"
trap 'rm -f "$TRIGGERS"' EXIT

for file in "$PACK_DIR"/skills/*/SKILL.md; do
  [ -f "$file" ] || continue
  name="$(basename "$(dirname "$file")")"
  awk -v name="$name" '
    NR == 1 && $0 == "---" { in_fm = 1; next }
    in_fm && $0 == "---" { exit }
    in_fm && $0 ~ /^triggers:[ \t]*\[/ {
      line = $0
      sub(/^triggers:[ \t]*\[/, "", line)
      sub(/\][ \t]*$/, "", line)
      n = split(line, parts, ",")
      for (i = 1; i <= n; i++) {
        t = parts[i]
        gsub(/^[ \t]+|[ \t]+$/, "", t)
        if (t != "") print name "\t" t
      }
    }
  ' "$file" >> "$TRIGGERS"
done

LC_ALL=C awk -F '\t' -v tfile="$TRIGGERS" '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function is_ascii(s) { return s ~ /^[\040-\176]+$/ }
function contains(text, trigger,    start, idx, pos, before_ok, after_ok, after_pos) {
  if (!is_ascii(trigger)) return index(text, trigger) > 0
  start = 1
  while (start <= length(text) && (idx = index(substr(text, start), trigger)) > 0) {
    pos = start + idx - 1
    before_ok = (pos == 1) ? 1 : (substr(text, pos - 1, 1) !~ /[A-Za-z0-9]/)
    after_pos = pos + length(trigger)
    after_ok = (after_pos > length(text)) ? 1 : (substr(text, after_pos, 1) !~ /[A-Za-z0-9]/)
    if (before_ok && after_ok) return 1
    start = pos + 1
  }
  return 0
}
BEGIN { ns = 0; total = 0; failed = 0 }
FILENAME == tfile {
  if (!(($1) in seen_skill)) { seen_skill[$1] = 1; skills[++ns] = $1 }
  trig[$1, ++ntrig[$1]] = tolower($2)
  next
}
{
  line = $0
  sub(/\r$/, "", line)
  trimmed = trim(line)
  if (trimmed == "" || substr(trimmed, 1, 1) == "#") next
  if (index(line, "\t") == 0) {
    printf "%s:%d: expected prompt<TAB>skill\n", FILENAME, FNR > "/dev/stderr"
    failed++
    next
  }
  total++
  n = split(line, cols, "\t")
  prompt = trim(cols[1])
  expected = trim(cols[2])
  lower = tolower(prompt)
  best = ""
  best_count = 0
  for (i = 1; i <= ns; i++) {
    s = skills[i]
    count = 0
    for (j = 1; j <= ntrig[s]; j++) {
      if (contains(lower, trig[s, j])) count++
    }
    if (count > best_count || (count == best_count && count > 0 && (best == "" || s < best))) {
      best = s
      best_count = count
    }
  }
  if (best != expected) {
    actual = (best == "") ? "(no match)" : best
    printf "%s:%d: prompt `%s`: expected `%s`, got %s\n", FILENAME, FNR, prompt, expected, actual > "/dev/stderr"
    failed++
  }
}
END {
  if (failed > 0) {
    printf "routing fixtures: failed (%d/%d cases)\n", failed, total > "/dev/stderr"
    exit 1
  }
  printf "routing fixtures: ok (%d cases)\n", total
}
' "$TRIGGERS" "$CASES"
