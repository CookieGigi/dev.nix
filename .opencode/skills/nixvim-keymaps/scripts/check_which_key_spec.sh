#!/usr/bin/env bash
# Validate the which-key spec that this config actually generates.
#
# Why this exists: `:checkhealth which-key` and a plain `Mappings.notifs`
# read both report zero problems for a spec that is completely broken.
# checkhealth writes into the health buffer, which headless nvim never
# prints, and the spec parse is lazy so nothing has been parsed yet when
# you read notifs. The only reliable headless check is to load the
# generated spec and force Mappings.parse() on it.
#
# Usage: scripts/check_which_key_spec.sh [package]
#   package defaults to python; use base or nix to check other profiles.

set -euo pipefail

PKG="${1:-python}"
# Derive the repo root from this script's own location, so the default works
# from any cwd and survives the repo moving. scripts/ -> nixvim-keymaps/ ->
# skills/ -> .opencode/ -> repo root.
NIXVIM_DIR="${NIXVIM_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)/nixvim}"
INIT=/tmp/nixvim-keymaps-init.lua
SPEC=/tmp/nixvim-keymaps-spec.lua
CHECK=/tmp/nixvim-keymaps-check.lua

# $SPEC.body is the awk staging file; nothing else needs it to survive.
trap 'rm -f "$SPEC.body"' EXIT

cd "$NIXVIM_DIR"

echo "==> building .#$PKG"
# New files are invisible to the flake until they are git-added. If this
# fails with "To make it visible to Nix, run: git add ...", stage the file
# or build with "nix build path:$PWD#$PKG" instead.
OUT="$(nix build ".#$PKG" --no-link --print-out-paths 2>/dev/null | tail -1)"
NVIM="$OUT/bin/nvim"

echo "==> dumping generated init.lua"
"$OUT/bin/nixvim-print-init" > "$INIT"

# The spec table is the first entry of require("which-key").setup({...}).
# Entries sit inside it and the table closes on a line that is nothing but
# `},` -- match that on indentation alone, so a change to how nixvim renders
# the table cannot make this silently extract zero entries.
awk '
  /require\("which-key"\)\.setup/ { inwk = 1 }
  inwk && /^[[:space:]]*spec = \{/ { inspec = 1; next }
  inspec && /^[[:space:]]*\},?$/ { exit }
  inspec { print }
' "$INIT" > "$SPEC.body"

if ! grep -q 'group = ' "$SPEC.body"; then
  echo "!! could not locate the which-key spec table in $INIT" >&2
  exit 1
fi

{ echo "return {"; cat "$SPEC.body"; echo "}"; } > "$SPEC"

# Distinguish "no spec at all" from "a spec with no group entries". The guard
# above passes on any file that still mentions `group = `, which is not proof
# that a single entry was extracted. Each entry carries exactly one `group = `,
# so counting those lines counts entries whether or not they are rendered
# one-per-line.
COUNT="$(grep -c 'group = ' "$SPEC.body" || true)"
if [ "${COUNT:-0}" -eq 0 ]; then
  echo "!! extracted 0 spec entries from $INIT -- the table layout changed," >&2
  echo "!! so the awk below no longer finds the end of the spec table." >&2
  exit 1
fi
echo "==> extracted $COUNT spec entries"

cat > "$CHECK" <<'LUA'
local Mappings = require("which-key.mappings")
local spec = assert(loadfile("/tmp/nixvim-keymaps-spec.lua"))()

print(string.format("  %d spec entries", #spec))
for i, s in ipairs(spec) do
  print(string.format("  [%d] %s", i, (vim.inspect(s):gsub("%s+", " "))))
end

Mappings.parse(spec)
print(string.format("  notifs: %d", #Mappings.notifs))
for _, n in ipairs(Mappings.notifs) do
  print(string.format("  level=%s msg=%s", tostring(n.level), n.msg))
end

print(#Mappings.notifs == 0 and "RESULT: PASS" or "RESULT: FAIL")
if #Mappings.notifs ~= 0 then
  vim.cmd("cq")
end
vim.cmd("qa!")
LUA

echo "==> checking spec"
"$NVIM" --headless -l "$CHECK"