#!/usr/bin/env bash
# Fail if nixvim/docs/keymaps.md has drifted from the config it documents.
#
# Why this exists: the nixvim-keymaps skill makes "update nixvim/docs/keymaps.md"
# a mandatory step, but nothing enforced it, so the doc silently rotted -- twice.
# It once advertised a `<leader>lr` LSP-restart mapping that no module provides.
# Reading the doc is not a check.
#
# Three checks, all against the config the package really generates:
#
#   1. every bound key appears in the doc, as `<key>` or as a table cell
#   2. every which-key group label in the spec appears in the doc
#   3. every `key = "..."` inside a Nix block in the doc is actually bound
#      (catches the doc inventing a mapping, which check 1 cannot)
#
# Check 1 deliberately matches only those two forms. A bare substring search
# would pass `gd` on the strength of the word "definition" nearby.
#
# Usage: scripts/check_docs.sh [package]     # defaults to python

set -euo pipefail

PKG="${1:-python}"
# Derive the repo root from this script's own location, so the default works
# from any cwd and survives the repo moving. scripts/ -> nixvim-keymaps/ ->
# skills/ -> .opencode/ -> repo root.
NIXVIM_DIR="${NIXVIM_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)/nixvim}"
DOC="$NIXVIM_DIR/docs/keymaps.md"
INIT="$(mktemp)"
KEYS="$(mktemp)"
trap 'rm -f "$INIT" "$KEYS"' EXIT
FAILURES=0

cd "$NIXVIM_DIR"

fail() {
  echo "  MISSING  $1"
  FAILURES=$((FAILURES + 1))
}

pass() {
  echo "  ok       $1"
}

echo "==> source: docs/keymaps.md"
if [ ! -f "$DOC" ]; then
  echo "  docs/keymaps.md does not exist" >&2
  exit 1
fi
pass "docs/keymaps.md exists"

echo "==> building .#$PKG"
# `|| true` because `set -o pipefail` would otherwise abort here and hide the
# real reason the build failed.
OUT="$(nix build ".#$PKG" --no-link --print-out-paths 2>/dev/null | tail -1 || true)"
if [ -z "$OUT" ]; then
  fail ".#$PKG does not build"
  echo
  echo "RESULT: FAIL ($FAILURES problem(s))"
  exit 1
fi
pass "$OUT"

echo "==> dumping generated init.lua"
"$OUT/bin/nixvim-print-init" > "$INIT"

# Every `key = "..."` the module system emitted, deduplicated.
grep -o 'key = "[^"]*"' "$INIT" | sed 's/key = "//; s/"$//' | sort -u > "$KEYS"
BOUND=$(wc -l < "$KEYS")
echo "  $BOUND bound keys in the generated config"

# Escape a key for use as a literal inside a grep -E pattern.
esc() {
  printf '%s' "$1" | sed 's/[][\.*^$/{}()|?+#&]/\\&/g'
}

# `documented` is the point of the script, so be explicit about it: the key has
# to appear as inline code or as a whole table cell, nothing looser. A bare
# substring search would pass `gd` on the strength of the word "definition"
# nearby.
documented() {
  local key e
  e="$(esc "$1")"
  grep -Eq -- "\`$e\`" "$DOC" ||
    grep -Eq -- "\|[[:space:]]*$e[[:space:]]*(\||$)" "$DOC"
}

# `documented_with`: as above, but only considers lines where the key is
# delimited, then requires $2 on one of those lines. The delimiter matters --
# `<leader>x` is a substring of `<leader>xt`, so an undelimited match would let
# the `<leader>xt` row satisfy the `Close` group-label check.
documented_with() {
  local e
  e="$(esc "$1")"
  grep -E -- "\`$e\`|\|[[:space:]]*$e[[:space:]]*\|" "$DOC" | grep -Fq -- "$2"
}

echo "==> check 1: every bound key is documented"
MISSING=0
while IFS= read -r key; do
  [ -n "$key" ] || continue
  if ! documented "$key"; then
    fail "bound key not documented: $key"
    MISSING=$((MISSING + 1))
  fi
done < "$KEYS"
[ "$MISSING" -eq 0 ] && pass "all $BOUND bound keys appear in the doc"

echo "==> check 2: every which-key group label is documented"
# The spec entries are `{ "<leader>x", group = "..." }` in the generated config.
LABELS=$(grep -o '{ "[^"]*", group = "[^"]*"' "$INIT" |
  sed 's/{ "//; s/", group = "/|/; s/"$//' | sort -u || true)
LABEL_COUNT=$(printf '%s' "$LABELS" | grep -c . || true)
if [ "$LABEL_COUNT" -eq 0 ]; then
  echo "  note     no which-key group labels in .#$PKG -- nothing to check"
else
  LABEL_MISSING=0
  while IFS='|' read -r key label; do
    [ -n "$key" ] || continue
    # Require one line to mention both the key and the label. Searching for the
    # label alone is not enough -- "Close" appears all over the stock-command
    # tables, so the `New` and `Close` group labels used to pass unmentioned.
    if ! documented_with "$key" "$label"; then
      fail "group label \"$label\" ($key) is not documented"
      LABEL_MISSING=$((LABEL_MISSING + 1))
    fi
  done <<< "$LABELS"
  [ "$LABEL_MISSING" -eq 0 ] &&
    pass "all $LABEL_COUNT group labels appear in the doc"
fi

echo "==> check 3: every key in the doc's Nix examples is really bound"
# Reverse direction. Only `key = "..."` counts, so the stock-command tables
# (`:bd`, `:tabclose`, ...) are not mistaken for config bindings.
PHANTOM=0
while IFS= read -r key; do
  [ -n "$key" ] || continue
  if ! grep -Fxq -- "$key" "$KEYS"; then
    fail "the doc shows key = \"$key\" but nothing binds it"
    PHANTOM=$((PHANTOM + 1))
  fi
done < <(grep -o 'key = "[^"]*"' "$DOC" | sed 's/key = "//; s/"$//' | sort -u)
[ "$PHANTOM" -eq 0 ] && pass "every key in the doc's examples is bound"

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "RESULT: PASS"
else
  echo "RESULT: FAIL ($FAILURES problem(s))"
  exit 1
fi