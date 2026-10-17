#!/usr/bin/env bash
# Verify that a language overlay in nixvim/languages/ is actually wired up.
#
# Why this exists: adding a file to nixvim/languages/ does nothing on its own.
# Nothing imports that directory automatically -- flake.nix lists the module
# paths explicitly -- so an overlay can sit there looking perfect while the
# built package contains none of it. This checks the four integration points
# against the config the package really generates, not against the source.
#
# Usage: scripts/check_language.sh <language> [package] [adapter]
#   language is the overlay basename, e.g. python for languages/python.nix
#   package defaults to the language name; pass it explicitly if the flake
#   names the profile differently.
#   adapter defaults to the language name; pass it when the neotest module is
#   named after the runner rather than the language, e.g. typescript/vitest.
#
# NIXVIM_FLAKE_REF overrides the flake reference used for the build. A new
# overlay is untracked until it is `git add`ed, and `.#` refuses to evaluate an
# untracked file ("Path ... is not tracked by Git"), so run
# `NIXVIM_FLAKE_REF="path:$PWD" scripts/check_language.sh rust` while authoring
# one.

set -euo pipefail

if [ $# -lt 1 ]; then
  echo "usage: $(basename "$0") <language> [package] [adapter]" >&2
  exit 2
fi

LANG="$1"
PKG="${2:-$LANG}"
ADAPTER="${3:-$LANG}"
# Derive the repo root from this script's own location, so the default works
# from any cwd and survives the repo moving. scripts/ -> nixvim-language/ ->
# skills/ -> .opencode/ -> repo root.
NIXVIM_DIR="${NIXVIM_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)/nixvim}"
INIT=/tmp/nixvim-language-init.lua
FLAKE_REF="${NIXVIM_FLAKE_REF:-.}"
# toLua emits a table on one line only while it stays short. Once an overlay
# adds a few filetypes, `formatters_by_ft`/`linters_by_ft` wrap and a
# line-anchored grep silently stops matching. Grep the newline-free form
# instead, which is why these two checks read FLAT rather than INIT.
FLAT=/tmp/nixvim-language-init.flat.lua
FAILURES=0

cd "$NIXVIM_DIR"

fail() {
  echo "  MISSING  $1"
  FAILURES=$((FAILURES + 1))
}

pass() {
  echo "  ok       $1"
}

echo "==> source: languages/$LANG.nix"
if [ ! -f "languages/$LANG.nix" ]; then
  echo "  MISSING  languages/$LANG.nix does not exist" >&2
  exit 1
fi
pass "languages/$LANG.nix exists"

echo "==> flake wiring"
# flake.nix composes each profile from an explicit module list. An overlay
# that is not named there is dead code.
if grep -q "\./languages/$LANG\.nix" flake.nix; then
  pass "flake.nix imports ./languages/$LANG.nix"
else
  fail "flake.nix never imports ./languages/$LANG.nix -- the overlay is dead code"
fi

echo "==> building $FLAKE_REF#$PKG"
# `|| true` because `set -o pipefail` would otherwise abort here and hide the
# real reason the build failed.
OUT="$(nix build "$FLAKE_REF#$PKG" --no-link --print-out-paths 2>/dev/null | tail -1 || true)"
if [ -z "$OUT" ]; then
  fail "$FLAKE_REF#$PKG does not build -- add a package to flake.nix that composes languages/$LANG.nix"
  echo
  echo "RESULT: FAIL ($FAILURES problem(s))"
  exit 1
fi
pass "$OUT"

echo "==> dumping generated init.lua"
"$OUT/bin/nixvim-print-init" > "$INIT"
tr '\n' ' ' < "$INIT" > "$FLAT"

# Each check below greps the generated config, so it fails if the option was
# renamed, misspelled, or silently dropped by the module system.

# 1. LSP: nixvim emits vim.lsp.config("<name>", { ... filetypes = { "<lang>" } })
#    followed by vim.lsp.enable("<name>").
if grep -q 'filetypes = {[^}]*"'"$LANG"'"' "$FLAT"; then
  pass "an LSP server claims the \"$LANG\" filetype"
else
  fail "no enabled LSP server lists \"$LANG\" in filetypes"
fi

# 2. conform: formatters_by_ft = { <lang> = { ... } }
#    Isolate the table first. Grepping `formatters_by_ft = {.*<lang> = {` against
#    the flattened file would also match a <lang> belonging to a *later* table,
#    because `.*` can run past the closing brace. Extracting up to the first `}`
#    keeps the match inside the table it claims.
# The table nests one level (each entry is itself a list), so `[^}]*` would stop
# at the first inner brace and miss every key. Allow exactly one level of
# nesting, which is the shape toLua emits for these tables.
FT_TABLE="$(grep -oE 'formatters_by_ft = \{(\{[^}]*\}|[^}])*\}' "$FLAT" || true)"
if printf '%s' "$FT_TABLE" | grep -qE "(^|[ ,{])\"?$LANG\"? = \{"; then
  pass "conform has a formatters_by_ft entry for \"$LANG\""
else
  fail "conform has no formatters_by_ft entry for \"$LANG\""
fi

# 3. lint: __lint.linters_by_ft = { <lang> = { ... } }
LINT_TABLE="$(grep -oE 'linters_by_ft = \{(\{[^}]*\}|[^}])*\}' "$FLAT" || true)"
if printf '%s' "$LINT_TABLE" | grep -qE "(^|[ ,{])\"?$LANG\"? = \{"; then
  pass "lint has a linters_by_ft entry for \"$LANG\""
else
  fail "lint has no linters_by_ft entry for \"$LANG\""
fi

# 4. neotest: the adapter is optional, so report it rather than failing.
#    nixvim emits require('neotest-<adapter>') inside the setup call. The module
#    is named after the runner, which is not always the language -- a typescript
#    overlay registers neotest-vitest -- so $ADAPTER is separate from $LANG.
if grep -q "require('neotest-$ADAPTER')\|require(\"neotest-$ADAPTER\")" "$FLAT"; then
  pass "a neotest adapter is registered for \"$LANG\" (neotest-$ADAPTER)"
  HAS_ADAPTER=1
else
  echo "  note     no neotest adapter for \"$LANG\" (fine if the language has no runner)"
  HAS_ADAPTER=0
fi

# 5. Load that adapter for real. Step 4 only proves the require() call is
#    present in the generated config; it says nothing about whether the adapter
#    works. performance.combinePlugins merges plugin directories and only keeps
#    the standard runtime subdirectories, so a root-level file such as
#    neotest-python's neotest.py disappears -- with no error in the overlay and
#    no error from `nix build`. This probe loads the adapter and, when it has
#    one, resolves the script path it shells out to.
ADAPTER_RESULT="SKIP"
if [ "$HAS_ADAPTER" -eq 1 ]; then
  ADAPTER_PROBE="$(mktemp)"
  trap 'rm -f "$ADAPTER_PROBE"' EXIT
  cat > "$ADAPTER_PROBE" <<'LUA'
vim.api.nvim_exec_autocmds("VimEnter", {})
local adapter = vim.env.NIXVIM_CHECK_ADAPTER
-- Two levels, because adapters differ in shape. Some (neotest-python) split into
-- `neotest-<x>.base` plus a root-level script that base resolves; loading base
-- proves nothing until get_script_path actually runs. Others (neotest-vitest)
-- have no root-level script and only a `neotest-<x>` entry module, so requiring
-- the entry module *is* the real test -- it only loads if the whole `lua/` tree
-- survived the plugin merge.
local ok, base = pcall(require, "neotest-" .. adapter .. ".base")
if ok and type(base) == "table" and type(base.get_script_path) == "function" then
  local called, path = pcall(base.get_script_path)
  if not called then
    io.stdout:write("BROKEN\t" .. tostring(path) .. "\n")
    return
  end
  if type(path) ~= "string" or vim.fn.filereadable(path) ~= 1 then
    io.stdout:write("UNREADABLE\t" .. tostring(path) .. "\n")
    return
  end
  io.stdout:write("OK\t" .. path .. "\n")
  return
end
-- No usable `.base`, so fall back to the entry module. For adapters without a
-- root-level script this is the meaningful load: it resolves only if the whole
-- `lua/` tree made it through the plugin merge.
local loaded, err = pcall(require, "neotest-" .. adapter)
if loaded then
  io.stdout:write("OK\tentry module loaded (no get_script_path)\n")
else
  io.stdout:write("BROKEN\t" .. tostring(err) .. "\n")
end
LUA
  # `nvim -l` does not load the nixvim init, so the plugin has to be loaded by
  # `-c 'luafile ...'` instead. `|| true` for the same reason as the build above.
  ADAPTER_RESULT="$(NIXVIM_CHECK_ADAPTER="$ADAPTER" "$OUT/bin/nvim" --headless \
    -c "luafile $ADAPTER_PROBE" -c 'qa!' 2>&1 || true)"
fi
case "$ADAPTER_RESULT" in
OK*)
  pass "the neotest adapter loads and reaches its script"
  ;;
BROKEN* | UNREADABLE*)
  fail "the neotest adapter does not load -- ${ADAPTER_RESULT}"
  ;;
*)
  # No adapter registered at all. Not a failure: the adapter is optional.
  echo "  note     no neotest adapter to load"
  ;;
esac

echo "==> formatting"
# `nix fmt` is unusable in this repo, so call alejandra with explicit paths.
if nix run nixpkgs#alejandra -- --check "languages/$LANG.nix" flake.nix > /dev/null 2>&1; then
  pass "alejandra --check is clean"
else
  fail "alejandra --check rejected languages/$LANG.nix or flake.nix"
fi

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "RESULT: PASS"
else
  echo "RESULT: FAIL ($FAILURES problem(s))"
  exit 1
fi
