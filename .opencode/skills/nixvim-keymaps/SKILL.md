---
name: nixvim-keymaps
description: Handles adding, changing, and verifying keymaps and which-key group labels in the Nixvim config at nixvim/ in this repo. This skill should be used when a request mentions a keybinding, a new leader group, a which-key group label, a group icon, leader-prefixed mappings, moving keymaps between config/plugins/ and languages/, or "what keys are bound to X". It encodes the which-key v3 spec format, the group-label placement rule, the icon rules, and the verification commands that actually catch breakage.
---

# Nixvim Keymaps

## Overview

`nixvim/` is a Nixvim flake whose keymaps are split across feature modules, with
every `<leader>` group label centralised in one file. Two things make edits here
error-prone: which-key v3 rejects a spec form that looks perfectly valid, and the
obvious ways to check the result are all silent about failure.

## Repo facts

- Config root: `nixvim/`. Core modules in `nixvim/config/`, per-plugin modules in
  `nixvim/config/plugins/` (imported by `config/plugins/default.nix`), per-language
  overlays in `nixvim/languages/`.
- `<leader>` is Space, set in `nixvim/config/opts.nix`.
- Packages built from the flake: `base`, `nix`, `python`.
- `nixvim/docs/keymaps.md` is a maintained reference of every binding. Any keymap or
  group change must be reflected there or the docs go stale.

## Where a change goes

| Change | File |
| --- | --- |
| A binding owned by a feature | That feature's module: `config/diagnostic.nix`, `config/lsp.nix`, `config/plugins/<plugin>.nix`, `languages/<lang>.nix` |
| Plugin enable + settings + its keymaps | `config/plugins/<plugin>.nix` |
| A **group label** for any `<leader>x` group | `config/plugins/which-keys.nix`, always |

Rule: group labels go in `which-keys.nix` and nowhere else, even when the group's
bindings live in another module. This was decided explicitly — do not put a group
label next to the feature that owns the bindings.

A group label is **one** thing: a `plugins.which-key.settings.spec` entry that
supplies `group` and `icon`. That entry alone is what makes the prefix render as a
labelled group.

```nix
# config/plugins/which-keys.nix — the label. This is all that is required.
{
  "__unkeyed-1" = "<leader>d";
  group = "Diagnostic";
  icon = "<codepoint>";   # a real Nerd Font glyph; see Icons below
  mode = "n";
}
```

A `keymaps` entry with an empty `action` for the prefix is a **separate, optional**
extra that only makes the bare prefix a real no-op mapping instead of an undefined
key. It is not what creates the label. Only `<leader>d`
(`config/diagnostic.nix`) and `<leader>g` (`config/plugins/snacks.nix`) have one,
kept deliberately.

**Do not "restore" the missing halves.** Six of the nine group labels
(`<leader>s f c t n x`) have no `action = ""` keymap and all render correctly.

To check this yourself, note that `require("which-key")` exports only `add
did_setup register setup show _queue` — there is no `which-key.config` and no
`which-key.Mappings`. The internal module is `which-key.mappings`, and it has to
be handed the spec explicitly: `Mappings.parse()` with no argument throws
`attempt to index local 'spec' (a nil value)`. So extract the spec from the
generated `init.lua` the way `check_which_key_spec.sh` does, then parse it:

```lua
local M = require("which-key.mappings")
local spec = assert(loadfile("/tmp/nixvim-keymaps-spec.lua"))()  -- from the check script
local list = M.parse(spec)
-- list entries carry lhs (with <leader> normalised to a space), mode, desc, group
```

`Mappings.create(m)` is the *keymap setter* (`assert(m.lhs)`, `assert(m.mode)`,
`assert(m.rhs)`, then `vim.keymap.set`), not a tree builder — passing it a raw
spec entry fails with `Missing lhs`.

On `.#python`, the nine spec entries alone produce:

```
parsed mappings = 9, notifs = 0
  <Space>c  group=true  desc=Code          <Space>g  group=true  desc=Git
  <Space>d  group=true  desc=Diagnostic    <Space>n  group=true  desc=New
  <Space>f  group=true  desc=Find          <Space>s  group=true  desc=Show
  <Space>t  group=true  desc=Test          <Space>x  group=true  desc=Close
bare-prefix maparg, normal mode:
  <Space>n  UNDEFINED                      <Space>x  UNDEFINED
  <Space>d  mapped -> rhs="" desc="Diagnostic"
  <Space>g  mapped -> rhs="" desc="Git"
```

`<leader>n` and `<leader>x` are `UNDEFINED` as mappings and still `group=true`.

If you add a no-op prefix mapping, it belongs in the module that owns the group's
bindings — never in `which-keys.nix`, which holds only the spec.

```nix
# config/diagnostic.nix — the optional no-op prefix mapping
keymaps = [
  {
    key = "<leader>d";
    mode = "n";
    options.desc = "Diagnostic";
    action = "";
  }
];
```

## Writing the spec: `__unkeyed-N`, never a string key

which-key v3 treats *any* string field name in a spec entry that is not a known
field as a hard error. So the v1-style form fails outright:

```nix
{ ["<leader>t"] = { group = "Test"; }; }   # which-key v1 — ERROR in v3
# Invalid field `<leader>t>`
{ "<leader>t", group = "Test"; }           # list form — not writable in Nix
{ "__unkeyed-1" = "<leader>t"; group = "Test"; }   # correct
```

`__unkeyed-N` is nixvim's documented convention, shown in its `specExamples`. The
nixvim option transform rewrites `__unkeyed-N` keys into the positional list form
at build time, so the generated config is `{ "<leader>t", group = "Test", ... }`.
Quote the attribute: `"__unkeyed-1"`, not `__unkeyed-1`.

To add a mapping from the same entry, chain them: `"__unkeyed-2" = "<cmd>Foo<CR>"`.

## Icons

**which-key derives icons automatically from `desc`.** A `<leader>` group with no
`icon` still gets one if its description matches a built-in rule in
`which-key/icons.lua`. Existing example: the `Diagnostic` group resolves to
`U+F15AB` from the rule `{ pattern = "diagnostic", icon = "<U+F15AB> ", ... }`.

So before assuming a group has no icon, check the built-in rules. Read them as
codepoints, since `grep` renders the glyphs as blanks:

```bash
ICONS="$(nvim --headless -c 'lua io.write(vim.api.nvim_get_runtime_file("lua/which-key/icons.lua", false)[1] or "")' -c 'qa!' 2>&1)"
grep -n 'pattern =\|plugin =' "$ICONS"
```

Two traps:

- **`icon = ""` is not a no-op.** Empty string is truthy in Lua, so `Icons.get`
  returns it and renders a blank instead of falling through to the auto rules. To
  get auto-derived icons, omit `icon` entirely — never set it to `""`.
- **The built-in `test` rule is dead.** It resolves `cat = "filetype", name =
  "neotest-summary"`, and nvim-web-devicons has no such filetype, so it always
  yields nothing. Test groups need an explicit icon.

Precedence, from `which-key/view.lua`: an explicit `node.mapping.icon` wins,
otherwise rules are matched against `desc`.

Several existing icons happen to coincide with a built-in rule, so those groups
would render an icon even without their `icon` field. Verified against the
installed `which-key/icons.lua`:

| Config group | Explicit icon | Built-in rule that would match `desc` |
| --- | --- | --- |
| `Find` | `U+F002` | `pattern = "find"` → `U+F002` (and `"search"`) |
| `Code` | `U+F121` | `pattern = "code"` → `U+F121` |
| `Diagnostic` | `U+F15AB` | `pattern = "diagnostic"` → `U+F15AB` |

Note the built-in icons carry a trailing `U+0020` space; the explicit ones do not.
Do not rely on the coincidence — keep the explicit icon so the rendering does not
change if upstream edits a rule.

Always set `icon` explicitly on a group label and verify the codepoint against the
installed font with `scripts/check_group_icons.sh`. A codepoint the font does not
cover renders as a tofu box and nothing warns about it.

## Nixvim keymap shape

```nix
{
  key = "<leader>ta";
  mode = "n";                          # or ["n" "v"]
  options.desc = "Run nearest test";
  action = "<cmd>lua require('neotest').run.run()<CR>";
}
```

`<cmd>lua require('mod').fn()<CR>` is the house style. A group-label *prefix* mapping,
where one exists at all, uses `action = ""` — see the group-label section above for
why that is optional. Verify plugin API names against the installed plugin source
rather than assuming; a wrong name builds cleanly and fails only when pressed.

## Formatting

`nix fmt` is broken in this repo: the git root is one level above `nixvim/`, so it
dies with `Failed! 1 error found` / `unexpected end of file`. Run alejandra directly:

```bash
cd nixvim
nix run nixpkgs#alejandra -- --check flake.nix languages/python.nix config plugins
```

Conventions: `{pkgs, ...}: {` or `_: {` arg headers, 2-space indent, flat dotted
attrs for simple settings (`plugins.lint.lintersByFt.python = ["ruff"];`), blank
line between top-level blocks.

## Verification

Run both before committing any keymap or group change:

```bash
.opencode/skills/nixvim-keymaps/scripts/check_which_key_spec.sh   # add base|nix to check other profiles
.opencode/skills/nixvim-keymaps/scripts/check_group_icons.sh
```

`check_which_key_spec.sh` builds a package, dumps the real generated config with
`nixvim-print-init`, extracts the which-key spec, and forces `Mappings.parse()` on
it. Both scripts exit non-zero on failure and have been confirmed to fail on
deliberately broken input.

**Do not trust these as validation:**

- `:checkhealth which-key` writes into the health buffer, which headless nvim never
  prints. It reports nothing regardless of whether the config is broken.
- Reading `Mappings.notifs` directly in a plain headless run. The parse is lazy, so
  it reads zero even for a broken config. Forcing `Mappings.parse()` first is what
  makes the number meaningful.

Two more traps when verifying:

- Nix flakes only see git-tracked files. A newly created module makes `nix build
  .#python` fail with `To make it visible to Nix, run: git add ...`. Either stage
  the file or build with `nix build "path:$PWD#python"`.
- `.#devShells.python` does not resolve; use `.#devShells.x86_64-linux.python`.

## Checklist

1. Put bindings in the feature's module; put the group label (a `settings.spec`
   entry with `group` + `icon`) in `config/plugins/which-keys.nix`. Nothing else
   belongs there.
2. Use `"__unkeyed-1" = "<key>"` in the spec. Never a quoted string key.
3. Give the group an explicit, real `icon`; never `icon = ""`.
4. Re-read every icon as a **codepoint** afterwards — see the glyph round-trip
   trap below. `git diff` cannot show you this.
5. Run `check_which_key_spec.sh` and `check_group_icons.sh`.
6. Run the alejandra check.
7. Update `nixvim/docs/keymaps.md`.
8. Build the affected packages: `nix build .#base --no-link`, `.#nix`, `.#python`.

## Glyph round-trip trap

An editor that round-trips text through a normalising codec will silently replace a
Private Use Area codepoint with nothing, turning `icon = "<U+F002>"` into
`icon = ""` — the exact blank-icon failure the Icons section warns about. This
happened to the `Find` group while adding the `Git` label, and `git diff` was no
help because it renders both the old and the new glyph as `""`.

So after editing icons, dump the codepoints instead of reading the file:

```bash
nix shell nixpkgs#python3 -c python3 -- - <<'PY'
import re
src = open("nixvim/config/plugins/which-keys.nix", encoding="utf-8").read()
for k, g, ic in re.findall(r'"__unkeyed-1" = "([^"]*)";\s*group = "([^"]*)";\s*icon = "([^"]*)";', src):
    print(f"{k:12} {g:12} " + (" ".join(f"U+{ord(c):04X}" for c in ic) or "<EMPTY>"))
PY
```

`check_group_icons.sh` catches an icon that is already empty (it reports
`EMPTY ICON` and exits non-zero), so it is a usable guard — but it cannot
distinguish a dropped glyph from a deliberately changed one. Only the dump can.

## Resources

- `scripts/check_which_key_spec.sh` — force-parse the generated which-key spec and
  report notifications. The only reliable headless check.
- `scripts/check_group_icons.sh` — verify every group icon codepoint exists in the
  installed Nerd Font, with glyph names when a cached `glyphnames.json` is present.
  Set `NERD_GLYPHNAMES=/path/to/glyphnames.json` to seed the cache.