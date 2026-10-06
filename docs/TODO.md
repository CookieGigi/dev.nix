# TODO

Findings from a read-only audit of the three flakes in this repo, the nixvim
config, and `.opencode/skills/`. Every claim below was verified by building the
package and inspecting the generated `init.lua`, not by reading intent.

Reference environment for all measurements:

| Thing | Version |
|---|---|
| Neovim | `0.12.5` (LuaJIT 2.1.1785763465) |
| which-key | `3.17.0-unstable-2025-10-28` |
| blink.cmp | `1.10.2` |
| snacks.nvim | `2.31.0-unstable-2026-05-25` |
| treesitter grammars | 326 prebuilt `.so` in `nvim-treesitter-grammars` |
| python3 | `3.14.7` |
| ruff / basedpyright | `0.16.8` / `1.39.8` |

Status legend: `[ ]` open · `[~]` in progress · `[x]` done · `[-]` declined

---

## Part A — core config (`nixvim/config/`)

### A1. `snippets` in `sources.default` was dead config — `[x]` fixed

**Fixed** — option **(b)** `mini.snippets`, split across the layer boundary that
already exists in this repo:

- `nixvim/config/plugins/snippets.nix` (new) enables `plugins.mini-snippets`.
  `plugins/by-name/mini-snippets` resolves in nixvim.
- `nixvim/config/plugins/completion.nix` adds `snippets.preset = "mini_snippets"`,
  which is what blink's `snippets` source `require`s
  (`blink.cmp.sources.snippets.mini_snippets`). `sources.default` is unchanged.
- The snippet bodies live in `nixvim/languages/python.nix` as a `pythonSnippets`
  Nix binding, next to the rest of the python overlay. 19 prefixes:
  `adef c cls d dataclass dbg def dtc enum for ifm init main prop test try ty while with`.

**Three constraints in mini.snippets 0.18.0 that are easy to get wrong:**

1. `config.snippets` must be an **array** — `default_prepare` errors with
   `` `raw_snippets` should be array `` otherwise. There is no filetype keying:
   `snippets = { python = { ... } }` does not work.
2. A loader must **return an array**. `traverse_raw_snippets` only descends into
   lists and callables, so returning a *dict* of snippets silently yields
   nothing — no error, just an empty source.
3. Nixvim types `plugins.*.settings` as a `lua value`, which **rejects
   functions**. `settings.snippets = [ (context: ...) ]` fails with
   `A definition for option ... is not of type 'lua value'`. The loader has to
   go through `lib.nixvim.mkRaw`; only the loader is raw Lua, the data stays Nix.

So the wiring is a `mkRaw` loader that returns
`lib.nixvim.toLuaObject (builtins.attrValues pythonSnippets)` when
`context.lang == "python"`.

Verified by loading the real generated config headless and walking it:

```
MiniSnippets global: true
blink preset: mini_snippets
filetype: python ts_lang: python
#snippets in python buffer: 19
#snippets in nix buffer: 0          <- loader scoping works
blink source enabled: true
#blink items: 19
after insert+<C-j>: { "def () -> :", '    """"""', "" }
```

`.#base`, `.#nix`, `.#python` build; `check_which_key_spec.sh`,
`check_group_icons.sh`, `check_language.sh nix`/`python` and
`alejandra --check` all pass. Documented in `nixvim/docs/keymaps.md`.

---

### A2. `<leader>g` group label — `[x]` fixed

**Correction to my earlier report.** I previously claimed the two labels were
"dropped entirely" and never become `<Prefix>` mappings. **That was wrong.**
`which-key.util.keys` normalises `<leader>` to `<Space>`, and the spec entry is
enough on its own.

Verified by loading the real generated `init.lua`, forcing `VimEnter`, and walking
which-key's live node tree:

```
<Space> node: desc=nil group=nil
   child "?"    desc=List of keys   group=false
   child "c"    desc=Code           group=true
   child "d"    desc=Diagnostic     group=true
   child "f"    desc=Find           group=true
   child "g"    desc=Git            group=true
   child "n"    desc=New            group=true
   child "s"    desc=Show           group=true
   child "t"    desc=Test           group=true
   child "x"    desc=Close          group=true
```

All eight labels resolve. `Mappings.notifs` is `0`.

The **real** inconsistency is elsewhere, and neither half of it survives checking:

| Prefix | `action = ""` keymap? | `settings.spec` entry? | Renders as |
|---|---|---|---|
| `g` | no | yes | group, icon set |
| `<leader>d` | yes (`diagnostic.nix`) | yes | group, icon set |
| `<leader>g` | yes (`snacks.nix`) | yes (**added**, icon `U+F1D3`) | group, icon set |
| `<leader>s f c t n x` | no | yes | group, icon set |

All nine now render as groups with an icon.

Tasks:

- [x] Add a `settings.spec` entry for `<leader>g` (`group = "Git"` + explicit
      icon) so it matches the other seven. **Done** — inserted after `<leader>f`
      in `nixvim/config/plugins/which-keys.nix`. Verified: `check_which_key_spec.sh`
      reports 9 entries / `notifs: 0`; `check_group_icons.sh` reports all 9 icons
      `OK` against JetBrainsMono Nerd Font; a live `VimEnter`-forced load of the
      real generated config shows `lhs=<leader>g group=true desc=Git`;
      `.#base`, `.#nix`, `.#python` all build with 9 spec groups;
      `alejandra --check` clean.
- [x] Decide whether the `action = ""` keymaps are wanted at all. **Decision: keep
      them.** `<leader>g` (`config/plugins/snacks.nix`) and `<leader>d`
      (`config/diagnostic.nix`) keep their `action = ""` entries — the prefix stays
      a real no-op mapping rather than an undefined key. The spec entry added above
      is what makes the label render; the keymap is a deliberate extra, not the
      mechanism.
- [x] Consistency: `<leader>n` and `<leader>x` have a spec entry but no
      `action = ""` keymap. **Decision: decline, `[-]`-style.** Re-measured on the
      real generated `.#python` config, and the premise of the task was wrong —
      the missing keymap is not what renders the group, so adding them would add
      two dead mappings for no visible gain. See the two probes below.
- [x] Correct the two-halves rule. **Done, but the named file was already
      correct** — `.opencode/skills/nixvim-keymaps/SKILL.md` was fixed in
      `a9968b3 docs(skills): correct the nixvim-keymaps group-label rule`, which
      *predates* this audit (`204a0fb`). `nixvim/docs/keymaps.md:63` is correct
      too. The one remaining copy of the wrong rule was the repo root
      **`AGENTS.md:50-52`**, which asserted "A group label needs both halves".
      Rewritten to the measured rule.

#### The two probes that settle both open questions

Probe 1 — parse the spec extracted from the generated `init.lua` and read each
prefix's group flag against its live `maparg`:

```
parsed mappings = 9, notifs = 0
<Space> children:
  <Space>c  group=true  desc=Code
  <Space>d  group=true  desc=Diagnostic
  <Space>f  group=true  desc=Find
  <Space>g  group=true  desc=Git
  <Space>n  group=true  desc=New
  <Space>s  group=true  desc=Show
  <Space>t  group=true  desc=Test
  <Space>x  group=true  desc=Close
bare-prefix maparg, normal mode:
  <Space>s  UNDEFINED
  <Space>f  UNDEFINED
  <Space>g  mapped -> rhs="" desc="Git"
  <Space>c  UNDEFINED
  <Space>d  mapped -> rhs="" desc="Diagnostic"
  <Space>t  UNDEFINED
  <Space>n  UNDEFINED
  <Space>x  UNDEFINED
```

`<leader>n` and `<leader>x` are `UNDEFINED` as mappings and still `group=true`.
The `action = ""` keymap is therefore not the label mechanism, which is exactly
what the corrected `SKILL.md` and `keymaps.md` already say.

Probe 2 — the documented way to reach this state does **not** work, and the
"verified" snippet in `SKILL.md` is wrong about the API:

- `require("which-key")` exports only `add did_setup register setup show _queue`.
  There is no `which-key.config` and no `which-key.Mappings`; the snippet in
  `SKILL.md` and in this audit's earlier revision that reads
  `which-key.config.mappings` was **wrong**.
- The working path is `require("which-key.mappings")`, the same internal module
  `check_which_key_spec.sh` uses. Exports: `VERSION _parse add create error
  expect fields log notifs notify parse warn`.
- `M.parse()` with no arguments throws `attempt to index local 'spec' (a nil
  value)` (`mappings.lua:110`) — the registered spec is not reachable that way.
  The spec has to be extracted from the generated `init.lua` and passed in.
- `M.create(m)` is the *keymap setter* (`assert(m.lhs)`, `assert(m.mode)`,
  `assert(m.rhs)`, then `vim.keymap.set`), not a tree builder. Passing a raw spec
  entry to it fails with `Missing lhs`.
- `M.parse(spec)` returns a flat list of parsed mappings with `lhs` (with
  `<leader>` normalised to a literal space), `mode`, `desc` and `group`.

`SKILL.md`'s "Do not trust these as validation" section is otherwise accurate and
was left alone; only the API reference was wrong.

### Gotcha found while fixing A2: PUA glyphs do not survive a read/edit round-trip

The `edit` tool silently normalised `icon = "<U+F002>"` to `icon = ""` for the
`<leader>f` ("Find") entry while inserting the new one, producing exactly the
blank-icon state the skill warns about. Caught by dumping codepoints rather
than trusting `git diff`, which renders both the old and new glyph as `""`.

Always re-read group icons as codepoints after editing them:

```bash
nix shell nixpkgs#python3 -c python3 -- - <<'PY'
import re
src = open("nixvim/config/plugins/which-keys.nix", encoding="utf-8").read()
for k, g, ic in re.findall(r'"__unkeyed-1" = "([^"]*)";\s*group = "([^"]*)";\s*icon = "([^"]*)";', src):
    print(f"{k:12} {g:12} " + (" ".join(f"U+{ord(c):04X}" for c in ic) or "<EMPTY>"))
PY
```

`check_group_icons.sh` does catch an *empty* icon (it reports `EMPTY ICON` and
fails), so it is a usable guard — but it cannot tell a dropped glyph from a
deliberately changed one.

---

### A3. Is `gd` the same action as the default? — answer: **no** — `[-]` no change

`gd` is **not** a duplicate binding. Measured three ways on the same binary
(`/nix/store/f3njfv0...-neovim-0.12.5/bin/nvim`, `--clean`):

1. `vim.fn.maparg("gd", "n")` → `vim.empty_dict()`. There is **no Lua default
   mapping** for `gd`.
2. `:normal gd` → `Vim:E349: No identifier under cursor`. That is a **C-level
   builtin normal-mode command** raising its own error, not a mapping.
3. `runtime/doc/pattern.txt:97` documents `*gd*` "Goto local Declaration" — a
   Vim-era keyword search that only really works for C.

So the config deliberately shadows a C builtin with `vim.lsp.buf.definition()`.
Correct call, no action.

Same analysis for the rest of the `g?` cluster:

| Key | Builtin | Config | Verdict |
|---|---|---|---|
| `gd` | builtin normal cmd, "goto local declaration" (C keyword search) | `vim.lsp.buf.definition()` | shadows, intentional |
| `gD` | builtin normal cmd, "goto global declaration" | `vim.lsp.buf.declaration()` | shadows, intentional |
| `gi` | **insert**-mode builtin only (`insert.txt:1953`) | `vim.lsp.buf.implementation()` | no conflict |
| `gI` | **insert**-mode builtin only (`insert.txt:1950`) | `vim.lsp.buf.type_definition()` | no conflict |
| `gt` | builtin normal cmd = `:tabnext` (`tabpage.txt:187`) | `<cmd>tabnext<CR>` | semantically identical |

### A4. `gt` / `gT` — keep — `[-]`

Standing decision: redundant with the C builtins, kept anyway because explicit
bindings are the documented house style. `keymap.nix:2-19` unchanged.

Worth noting that the two builtins genuinely are the same commands
(`tabpage.txt:187` lists `*gt*` under `:tabn[ext]`), so there is no drift risk
beyond `<cmd>tabnext<CR>` vs `:tabnext` — both honour `{}` and `:tabnext 3`.

---

### A5. `formater.nix` → `formatter.nix` — `[x]` fixed

Filename was missing a `t`. **Done** — `git mv` to
`nixvim/config/plugins/formatter.nix`, import updated in
`nixvim/config/plugins/default.nix:3`, stale reference updated in
`nixvim/docs/keymaps.md:265`. Repo-wide `grep formater` (excluding this file)
returns nothing. `.#base`, `.#nix`, `.#python` build; `alejandra --check` clean.

---

### A6. What is "unused"? — the untouched nixvim modules — `[~]`

> **This section was a near-total rewrite.** Every row was re-checked against the
> pinned nixvim source (`4571c7a95787165cc7102d417a0fe4519bf6a995`, evaluated with
> `nixvim.lib.evalNixvim`) and against live `nvim --headless` runs of the built
> packages. The original framing was wrong: **nixvim imports all of these modules
> unconditionally** (`modules/default.nix` pulls in `./autocmd.nix ./clipboard.nix
> ./commands.nix ./doc.nix ./editorconfig.nix ./files.nix ./filetype.nix
> ./highlights.nix ./lazyload.nix ./output.nix ./performance.nix …`). Every
> namespace below always *exists*; the only true statement is that the config
> sets nothing in it. Four rows named options that do not exist at all.

#### Options that were named wrongly

| Original row | Reality |
|---|---|
| `output.*` | **No `output` namespace exists.** `modules/output.nix` defines top-level `env`, `extraPlugins`, `extraPackages`, `extraPackagesAfter`, `extraPython3Packages`, `extraConfigLua{,Pre,Post}`, `extraConfigVim`, `type`, `path`, `content`, `extraLuaPackages`, plus `assertions`. There is no message/warning suppression anywhere in nixvim. |
| `highlights.*` | **No `highlights` option.** `modules/highlights.nix` exposes top-level `highlight` (an `attrsOf highlight`), `highlightOverride`, and `match`. |
| `doc.enableMan` | Top-level **`enableMan`** (`modules/doc.nix:8`). |
| `files.extraFiles` | Top-level **`extraFiles`** (`modules/files.nix:84`). |
| `performance` row | Claimed "you are byte-compiling your own `init.lua` but not your plugins". **False.** `performance.byteCompileLua.enable` is a `mkEnableOption`, so it defaults to `false`, and every consumer gates on it (`top-level/output.nix:311`/`:394`/`:221`, `top-level/plugins/default.nix:34`/`:40`, `files.nix:9`). Nothing at all was being byte-compiled — not `init.lua`, not the plugins. The row also omitted `performance.combinePlugins`, the bigger lever. |
| `highlights` verdict | "**High** — see A7 note" is a **dangling cross-reference**: A7 contains no highlights note. |

#### Corrected table

| Module | Real option | Current value | Verdict |
|---|---|---|---|
| `performance` | `byteCompileLua.{enable,initLua,configs,plugins,nvimRuntime,luaLib,excludedPlugins}`, `combinePlugins.{enable,pathsToLink,standalonePlugins}` | both `false` | **Adopted** — see below. |
| `editorconfig` | `editorconfig.{enable,properties}` | `enable = true` (default) | **Nothing to do.** Builtin in Neovim 0.12; nixvim's module only sets `globals.editorconfig = false` when disabled and carries a `mkRemovedOptionModule` saying "editorconfig is now builtin, no plugin required". Live-verified: an `.editorconfig` with `[*.py] indent_size = 8` gave `sw=8 ts=8` for `.py` while `.nix` kept `sw=2`. Note `opts.nix` hardcodes `shiftwidth = 2` globally and editorconfig silently overrides it per buffer. |
| `clipboard` | `clipboard.providers.{pbcopy,wl-copy,xclip,xsel}.enable`, `.register` | all `false` | **Nothing to do.** The module (59 lines) only adds `extraPackages` and sets `opts.clipboard` when `register != null`; it never sets `g:clipboard`, so Neovim autodetects `wl-copy`, which is already on PATH (`executable = 1`). |
| `enableMan` | `enableMan` | `true` | Already on — man pages installed. |
| `extraFiles` | `extraFiles` | `["queries/nix/injections.scm"]` | Already used, by `languages/nix.nix`. |
| `lazyload` | assertions only | `lzN = false`, `lazyPlugins = []` | Inert by design: one assertion (`count < 2` on lazy providers) plus a `mkWarnings` if any `lazyLoad.enable` is set without `lz-n`. Note the assertion means nixvim permits **at most one** lazy provider. |
| `filetype` | `filetype.{detect,extensions,filetype,highlight,syntax}` | `detect`/`filetype` both `null` | Low. Nothing needs overriding. |
| `autoCmd` / `autoGroups` | `autoCmd`, `autoGroups` | `autoCmd` has **1** entry, `autoGroups` `[]` | Low. The single autocmd comes from `config/plugins/linter.nix:7` (`plugins.lint.autoCmd`) and lands in the global group since no augroup is declared. |
| `highlight` / `highlightOverride` / `match` | top-level, not `highlights.*` | all `{}` | Left empty. There is nothing to override: `colorscheme.nix` sets catppuccin macchiato with `transparent_background` and no `customOverlays`. `highlightOverride` emits into `extraConfigLuaPost`, i.e. *after* the colorscheme, which is the hook to reach if a group ever needs changing. |
| `userCommands` | `userCommands` | `[]` | Low, and gated on A7 — only worth adding for session commands if sessions land. |
| `env`, `extraConfig*`, `extraPackages*`, `type`, `path`, `content` | top-level (formerly mislabelled `output.*`) | — | Escape hatches. `extraPackages = [ ripgrep ]` is already used in `config/default.nix`. |

#### Plugin inventory (corrected)

The original list was stale. `mini.snippets` plus its dependencies `plenary.nvim`,
`nvim-nio` and `nvim-config` arrived with the A1 fix. The built vim-pack-dir
contains **15** plugin directories:

```
actions-preview.nvim  blink.cmp  catppuccin-nvim  conform.nvim  mini.snippets
neotest  neotest-python  nvim-config  nvim-lint  nvim-nio  nvim-treesitter
nvim-treesitter-grammars  nvim-web-devicons  plenary.nvim  snacks.nvim
which-key.nvim
```

Note `plenary.nvim`, `nvim-nio` and `nvim-config` are not configured directly —
they are dependencies pulled in by nixvim's `mini-snippets` submodule. Still no
statusline, no file explorer, no gitsigns, no telescope (snacks picker only), no
trouble, no noice.

#### What was adopted

`nixvim/config/performance.nix` (new, imported from `config/default.nix` after
`colorscheme.nix`) enables both performance knobs:

- **`byteCompileLua`** with `initLua`/`configs` on and `plugins`/`luaLib`/`nvimRuntime`
  off. Verified: the wrapper's init file went from 15,366 bytes of text to a
  10,475-byte LuaJIT bytecode blob (magic `1b 4c 4a`).
- **`combinePlugins`**, which merges 15 pack directories into 4. Verified:
  `vimplugin-plugin-pack` plus standalone `conform.nvim`, `nvim-config` and
  `snacks.nvim`. `pack/*/start/` now holds 4 entries instead of 15.

`combinePlugins` needs two `standalonePlugins` entries to build at all, and both
failures are real `buildEnv` errors rather than warnings:

```
snacks.nvim   queries/lua/highlights.scm  == nvim-treesitter-grammars'
conform.nvim  doc/recipes.md              == blink.cmp's
```

Two apparent collisions are **not** problems and must not be "fixed":
`doc/tags` (nixvim runs `rm -vf doc/tags` per plugin in
`modules/top-level/plugins/mk-plugin-pack.nix:20`, then `fixupPhase` regenerates a
single 356-entry tags file for the merged pack), and
`queries/nix/injections.scm` (`config.build.extraFiles` is force-added to
`standalonePlugins` by `modules/top-level/files/default.nix:150`).

A third entry was needed later, and for an unrelated reason — see the regression
note under **Behavioural equivalence check** below.

#### Measured effect: essentially none

Honest result — this config was already fast, and the two knobs do not help it.

| Measurement | Baseline | With both knobs |
|---|---|---|
| `.#base` startup (median of 15) | 79.0ms | 79.2ms |
| `.#python` startup (median of 15) | 74.1ms | 78.9ms |
| `--startuptime` `loading packages` row | 1.85ms | 1.32ms |

`loading packages` is the only phase these options touch, and it was already under
2ms of an ~80ms startup. The bulk of startup is `require()` of plugin modules
inside `vimrc` (`vim.lsp` 9.6ms, `neotest.consumers` 5.1ms, `vim.treesitter`
4.4ms, `blink.cmp.sources.lib` 2.5ms), which neither knob affects. Pass-to-pass
variance (±8ms) exceeds any effect size, so "no measurable change" is the only
defensible claim. Both are kept because they are free once configured, and
`combinePlugins` in particular stops the pack directory from growing one entry per
plugin.

#### Behavioural equivalence check — and the regression it missed

Base and combined builds were diffed field-by-field under `--headless` and looked
identical: 14/14 plugin modules `require`-able, catppuccin applies
(`background = dark`), treesitter resolves `python`/`nix`/`lua`/`bash` parsers,
snippet loader returns 15 entries / 19 prefixes for python and 0 for nix,
`<C-j>` insert mapping and `mapleader = " "` intact, which-key loaded, and
`:help conform` / `which-key.nvim` / `mini.snippets` / `neotest` / `nvim-nio` /
`lint` all resolve to the right file.

**That check was not sufficient, and `combinePlugins` did break something.**
The merged pack only keeps the standard runtime subdirectories (`lua`, `doc`,
`queries`, …), so `neotest-python`'s root-level `neotest.py` is dropped and
`require("neotest-python.base").get_script_path()` aborts:

```
.../start/vimplugin-plugin-pack/lua/neotest-python/base.lua:103: neotest.py not found
```

Confirmed on both builds — the file is absent from the merged pack in this
section's commit and the call errors there; with the fix below it resolves to the
standalone directory and `filereadable()` is true. `nix build` succeeded the whole
time, and so did `check_language.sh python`, because the script only grepped the
generated init for the `require("neotest-python")` call. `require`-ability was
never the thing that broke.

Fix, in `languages/python.nix`: add `neotestPython = pkgs.vimPlugins.neotest-python;`
to the `let`, pass it as `plugins.neotest.adapters.python.package`, and add it to
`performance.combinePlugins.standalonePlugins`. Note `standalonePlugins` accepts
**packages**, not just strings — nixpkgs' `buildVimPlugin` prefixes plugin names,
so the pack entry is `vimplugin-neotest-python`, and neotest-python matches the
resolved path against the `neotest-` suffix, so that still works.

`check_language.sh` now has a fifth check that loads the adapter and resolves its
script path for real. Verified to catch the regression: with the fix removed it
reports `MISSING  the neotest adapter cannot reach its script -- BROKEN ...` and
exits 1; with the fix it passes. `languages/nix.nix` has no adapter, so it prints
a note and still passes.

Two pre-existing quirks surfaced, both **identical in baseline and combined**, so
neither is caused by these changes:

- `require("nvim-treesitter.configs")` fails. `nvim-treesitter` is enabled but its
  `mainModule` is not reachable this way; treesitter highlighting still works
  (`vim.b.ts_highlight` is `true` and the parser loads), because nvim 0.12 has
  built-in treesitter support.
- `:help blink-cmp` does not resolve even though `blink-cmp.txt` and 356 merged
  tags are present; `nvim-treesitter`, `catppuccin`, `plenary` and
  `nvim-web-devicons` likewise have no top-level tag. Pre-existing in both builds.

#### Verification

`nix build .#base .#nix .#python` all OK. `check_which_key_spec.sh python` → PASS
(9 entries, notifs: 0). `check_group_icons.sh` → PASS (all 9 icons OK).
`check_language.sh nix` and `check_language.sh python` → PASS (the latter only
once the neotest fix above was in; before that it passed while the adapter was
broken — see the regression note). `alejandra --check flake.nix languages config`
→ clean.

> **Note for whoever picks this up:** `performance.nix` had to be `git add`ed
> before `nix build .#base` would even resolve — see the repo AGENTS.md rule about
> flakes only seeing git-tracked files.

---

### A7. Recommended keymaps — `[~]` verified, one adopted

Every entry was checked against snacks **2.31.0** source (`M.version` at
`lua/snacks/init.lua:15`, read out of the built `.#python` vim-pack-dir) and against
`maparg` on the real nvim **0.12.5** wrapper. **Roughly half the table would have
failed at runtime.** The original text is kept below in the "was claimed" tables so
the correction is auditable; do not act on anything in them.

#### Wrong API calls — all of these fail or are wrong

| Was claimed | Reality | Evidence |
| --- | --- | --- |
| `Snacks.xo.toggle` (dark/light) | **no `xo` module exists** | no `lua/snacks/xo*`; `toggle.lua` has no background/colour-scheme toggle either |
| `Snacks.git.log_file` | `Snacks.lazygit.log_file` | `lua/snacks/lazygit.lua:219`; `git.lua` only exports `get_root`, `blame_line` |
| `Snacks.git.config` | **does not exist** | `git.lua` is 2 functions |
| `Snacks.picker.last` | **does not exist** | `picker/init.lua` exports only `pick select setup health get resume`; `last` is a *local* in `picker/resume.lua:69` |
| `Snacks.picker.cmdline` | **no such picker source** | sources are `buffers diagnostics diff explorer files gh git grep help icons lazy lines lsp meta proc qf recent scratch snacks system treesitter vim` |
| `Snacks.picker.words` | **no `words` source** | `Snacks.words` is a standalone scope: `jump enable disable clear update get` |
| `Snacks.zen.toggle` | `Snacks.zen.zen()` | `lua/snacks/zen.lua:105` (`Snacks.toggle.zen` also exists) |
| `Snacks.notifier.info` | `Snacks.notify.info` | `notify.lua` has `warn info error`; `notifier.lua` has `notify hide get_history show_history health` |
| `Snacks.gitbrowse.toggle` | `Snacks.gitbrowse.open` | `gitbrowse.lua:142` |
| `Snacks.explorer.toggle` | `Snacks.explorer.open` / `.reveal` | `explorer/init.lua` exports `setup open reveal health`; there is no `explorer_toggle` action either |
| `commands.userCommands` | the option is **top-level `userCommands`** | `modules/commands.nix:71`, and it is `attrsOf`, not a list |

#### Wrong premises — nothing to do

- "**`<leader>` has no root label. Add one in `which-keys.nix` + `action = ""`.**"
  Already satisfied and built on the disproven A2 premise. `which-keys.nix:3-5`
  already registers the `<leader>` trigger for modes `["n" "v"]`, `<leader>?`
  already calls `require('which-key').show()` (`which-keys.nix:72`), and
  `action = ""` is not what renders a label (see A2).
- "nixvim's `lsp.keymaps.telescope` defaults would shadow your `gd`/**`K`**".
  `K` is **unmapped** on 0.12.5 in this config — verified with `maparg`. Only
  `gd` is real, and it is an explicit mapping in `config/lsp.nix:9`.
- "`<leader>fr` … consider `<leader>fg` staying git grep and moving references to
  `<leader>lr`". `<leader>fg` **already** is git grep (`config/plugins/snacks.nix:29`),
  so there is no conflict to resolve.
- "`nixvim-languages/SKILL.md` … `<leader>ff`" — `<leader>ff` and `<leader>fg` already
  exist (`config/plugins/snacks.nix:23`, `:29`); the audit never mentioned either.

#### Verified correct

- `lsp.keymaps` really is `default = [ ]` (`modules/lsp/keymaps.nix:43`) — no preset to
  flip on, and a non-empty value replaces the list wholesale.
- `Snacks.picker.lsp_references` is real (`picker/config/sources.lua:721`), so
  `<leader>fr` is valid.
- `maparg` on the built `.#python`: `gr` **UNMAPPED** (the 0.11 removal is real);
  `]d [d gcc gra grn grr gO grx [q ]q <C-w>d` all mapped, so do not rebind them;
  `]f [f ]c [c` unmapped; `<leader>dq` unmapped. Already-bound and correctly
  flagged as such: `<leader>gg` (lazygit), `<leader>cf` (conform), `<leader>dt`
  (toggle diagnostics), `db`/`dg`.
- `Snacks.rename`, `Snacks.bufdelete.delete`, `Snacks.scratch.open` all exist.

#### Adopted

- [x] **`gr` → `vim.lsp.buf.references()`**, added to `config/lsp.nix` next to the
      other `g`-prefixed jumps. `gr` was a Vim default and Neovim dropped it in
      0.11, so the key is free. Verified on the rebuilt `.#python`
      (`/nix/store/frjc7mlqmnzy8mcf33gpxb3fsmhhd0i3-nixvim`):
      `gr rhs=<cmd>lua vim.lsp.buf.references()<CR> desc=References (location list)`,
      with `grr` untouched. `nixvim/docs/keymaps.md` gained a Keys table and its
      "Neovim already maps `K` to hover" claim was corrected — `K` is not mapped.

#### Deferred — real APIs, still undecided

None of these were implemented; they are here because the audit's version of them
was unusable and the working replacement had not been written down.

| Prefix / key | Action | Verified API |
| --- | --- | --- |
| `<leader>l` | LSP group: `lr` restart · `ls` start · `lx` stop | stock `:LspRestart` / `:LspStart` / `:LspStop` |
| `<leader>w` | Window group: `wh j k l` move · `wc` close · `wo` only · `wm` zoom · `wr` rotate · `w=` balance · `w-` max height | hand-written; no nixvim preset and no `window-picker` plugin exists |
| `<leader>b` | Buffer group: `bb` buffers · `bl` last cwd · `bd` delete | `Snacks.picker.buffers` / `.resume` / `Snacks.bufdelete.delete` |
| `<leader>dq` | diagnostics → quickfix | `vim.diagnostic.setqflist` |
| `<leader>fh` `<leader>fb` `<leader>pu` | files (hidden) · buffers · picker resume | `Snacks.picker.files({hidden=true})` · `.buffers` · `Snacks.picker.resume` |
| `<leader>rn` `<leader>ch` | rename · blame/remote | `Snacks.rename` · `Snacks.gitbrowse.open` |
| `<leader>gb` `<leader>gl` | blame line · file log | `Snacks.git.blame_line` · `Snacks.lazygit.log_file` |
| `<leader>zn` `<leader>tn` `<leader>e` `<leader>cv` | zen · notify info · explorer · scratch | `Snacks.zen.zen` · `Snacks.notify.info` · `Snacks.explorer.open` · `Snacks.scratch.open` |
| `]f` `[f` `]c` `[c` | treesitter object motions | unmapped; needs `nvim-treesitter` textobjects or nvim 0.12's built-ins |

#### Things to skip — still correct

- `telescope.*` bindings — you have snacks, and nixvim's telescope defaults would
  shadow `gd`.
- A `<leader>` → `mini.*` layer. The only mini plugin enabled is `mini.snippets`,
  whose own mappings are already documented under A1.
---

### A8. `keymap.nix` `<leader>xt` description is wrong — `[x]` fixed

Was `options.desc = "Tab"`, identical to `<leader>nt`, so which-key showed the
wrong label. **Done** — now `"Close tab"` in `nixvim/config/keymap.nix`. Verified
in the generated init: `{ action = "<cmd>tabclose<CR>", key = "<leader>xt",
mode = "n", options = { desc = "Close tab" } }`, while `<leader>nt` keeps
`desc = "Tab"`.

---

### A9. `docs/keymaps.md` has drifted from the config — `[x]`

**Done.** The original count in this section was 15 of 33; re-measuring first gave
10 of 34, because the A7 `### Keys` table had already documented five of them and
A7's own change added `gr`. All three structural claims below still held.

Three fixes to `nixvim/docs/keymaps.md`:

- The plugin-keymaps table listed only `<leader>ca ff fg gg`. It now also lists
  `<leader>?`, `<leader>cc`, `<leader>cf`, `<leader>cl`, `<leader>nt` and
  `<leader>xt`, and its provenance sentence names the two extra modules that
  own them (`config/keymap.nix`, and `config/plugins/{formatter,linter}.nix`).
- The four `config/diagnostic.nix` bindings (`<leader>du db dg dt`) were absent.
  They are now a `### Keys` table under `## Diagnostics`, matching the one A7
  added under `## LSP`.
- The group-label table omitted `<leader>n` ("New") and `<leader>x` ("Close").
  Both rows are added, making the table cover all nine labels.

The `## Example` section showed a `<leader>lr` LSP-restart mapping that **no
module provides** — `lsp.keymaps` defaults to `[ ]`. The invented entry is gone
and the prose now describes only the `gd` example that really exists.

`check_docs.sh` added. It exits 0 on the real tree and 1 on each of these
deliberate regressions:

| Injected fault | Reported |
| --- | --- |
| delete the `<leader>xt` row | `bound key not documented: <leader>xt` |
| delete the `<leader>n` group-label row | `group label "New" (<leader>n) is not documented` |
| delete the `<leader>x` group-label row | `group label "Close" (<leader>x) is not documented` |
| re-add `key = "<leader>lr"` | `the doc shows key = "<leader>lr" but nothing binds it` |

Two false passes had to be removed before those last two could fail:

- **Grepping the label string alone** passed, because "Close" occurs all over the
  stock-command tables. Check 2 now requires one line to carry both the key and
  the label.
- **Requiring only that the key appear on that line** still passed, because
  `<leader>x` is a substring of `<leader>xt`, so the tab row supplied "Close".
  Check 2 now matches the key in a delimited form (inline code or a table cell).
  The `documented()` helper for check 1 had the same substring hazard and shares
  the delimiter fix.

Verification: `check_docs.sh python` → `RESULT: PASS` with `34 bound keys`,
`all 9 group labels`. `check_which_key_spec.sh python` and `check_group_icons.sh`
still pass; no config changed, so no rebuild was needed.

---

## Part B — python (`nixvim/languages/python.nix` + `hello-python/`)

`hello-python/` is the intended template for other projects, so B1/B3/B6 land
there and `python.nix` only changes where the change genuinely belongs in the
shared overlay.

### B1. venv support — `[-]` declined; the LSP config it proposed is dead config

This section originally proposed adding `[tool.basedpyright] venvPath` / `venv`
to `languages/python.nix`, an `extraPaths` entry for `src`, and a venv in the
`hello-python` template. Measured against the **real** configured LSP — the
built `.#python` wrapper driving the actual `basedpyright-langserver` — two of
those are unnecessary and the third introduces a trap.

**`venvPath` / `venv` are not needed; basedpyright auto-detects `./.venv`.**
`client.config.settings.basedpyright.venvPath` and `.venv` both read `nil` from
a live client, yet imports from a project-local `.venv` resolve completely. The
proof avoids stub bundles: a package that exists *only* inside `.venv`, with a
`py.typed` marker and no possible bundled stub, type-checks with 0 diagnostics
while `.venv` is present, and fails with `Import "zzzproof_pkg" could not be
resolved (reportMissingImports)` the moment `.venv` is renamed. Setting
`venvPath` by hand changed nothing.

**`extraPaths = ["src"]` is not needed either.** `tests/test_greet.py` does
`from hello.greet import ...` with `src/` on no path anywhere, and it resolves
with no configuration.

**The trap: a project-local `.venv` shadows the Nix-baked PATH.** `pytest`
reaches the editor only because `packages.prefix` bakes the store env into the
wrapper's PATH, and `autoSearchPaths` is what lets basedpyright read it. Once
basedpyright finds a venv it stops searching PATH:

| Project state | venv-only package | `pytest` (from the Nix-baked PATH) | `from hello.greet` |
| --- | --- | --- | --- |
| no `.venv` | n/a | resolves | resolves |
| `.venv` without pytest | resolves, fully typed | **does not resolve** | resolves |
| `.venv` with pytest | resolves, fully typed | resolves | resolves |

That middle row is the failure mode: `pytest` keeps working in neotest and in
the shell, because both go through PATH, while the editor loses it. It also
means the comment in `languages/python.nix` — "basedpyright resolves imports
from PATH when `autoSearchPaths` is on" — is true but fragile in a way the
comment does not mention. Documented in `nixvim-language/SKILL.md`.

**Decision: no venv support.** Nix already supplies both the interpreter and
pytest, a venv in a Nix project duplicates that with a second mechanism that can
silently disagree, and the template is deliberately dependency-free. This keeps
`uv` out of the devShell and out of the template.

Landed anyway:

- `hello-python/.gitignore` gains `.venv/`, so a venv created by hand stays
  untracked. It does **not** need `.ruff_cache/`: ruff writes its own
  `.gitignore` containing `*` into the cache directory, confirmed with
  `git check-ignore -v hello-python/.ruff_cache/README.md`. `.pytest_cache/` is
  listed explicitly despite pytest shipping the same trick, and was left as is.

### B2. `[tool.pytest.ini_options]` — `[x]` already correct

`hello-python/pyproject.toml` already has:

```toml
[tool.pytest.ini_options]
pythonpath = ["src"]
testpaths = ["tests"]
```

`languages/python.nix` sets `runner = "pytest"`, `args = ["-p", "no:cacheprovider"]`,
`pytest_discover_instances = true`. All six tests pass.

One thing to know, not to fix: `pythonpath = ["src"]` is a **pytest** setting.
Neotest shells out to `pytest`, so it works — but a new project that forgets this
will get `ModuleNotFoundError: hello` from neotest, not from nvim. Worth a line
in `nixvim-language/SKILL.md` as a gotcha.

Also: `packages.prefix = [pythonEnv]` already bakes pytest into the nvim wrapper
PATH, so the devShell's pytest entry is only for your interactive shell.

### B3. ruff settings belong in the template — `[-]` declined; both halves were dead config

Checked against ruff **0.16.8** (`/nix/store/n67r0lpnvh89s3mbgnys5fcrl131prrf-ruff-0.16.8`)
and basedpyright **1.39.8**
(`/nix/store/2fcpdxj79s6d7drxjxq1x9f0yq5zapdm-basedpyright-1.39.8`), both run over a
copy of `hello-python/` in `/tmp/opencode/b3`. Nothing changed.

**`known-first-party = ["hello"]` — already the default.** ruff's `src` defaults to
`[".", "src"]`, so `hello` under `src/` is inferred as first-party without help.
Probe: a module importing `os`, then `from hello.greet import greet`, then `pytest`
is rewritten by `ruff check --select I --diff` with `hello` in its own section
after the third-party block. With and without `known-first-party = ["hello"]` the
diff output is **byte-identical** (`diff` exits 0).

**`[tool.basedpyright] include = ["src", "tests"]` — a no-op here, and a footgun.**
basedpyright's default file walk already covers exactly those files:

| Config | filesAnalyzed | errors | warnings |
| --- | --- | --- | --- |
| current (no `[tool.basedpyright]`) | 4 | 1 | 2 |
| `include = ["src", "tests"]` | 4 | 1 | 2 |
| `include = ["src"]` | 3 | 1 | 2 |

So the option *does* work (row 3 proves it) — it just already matches the default,
and it would silently stop checking any directory added later.

**The `line-length` claim is false.** basedpyright has no line-length concept at
all in this version. Probe: each of these is rejected on stderr with
`Config contains unrecognized setting "<name>"`, and the bundled
`dist/pyright-langserver.js` contains **0** occurrences of `ruff`, `lineLength`
or `line-length`, and no `report*` rule mentioning length (`TooLong` → 0 matches
across the full `report*` list):

```toml
[tool.basedpyright]
lineLength = 100        # unrecognized setting "lineLength"
line-length = 100       # unrecognized setting "line-length"
reportLineTooLong = true # unrecognized setting "reportLineTooLong"
```

A 72-character line produced no diagnostic under any of them. So basedpyright
cannot read `[tool.ruff] line-length` — the advice not to duplicate it is right,
but for the opposite reason: there is nothing to duplicate. `[tool.ruff]
line-length = 88` stays the single source of truth, for ruff and the formatter.

**`I00` is not a rule.** ruff accepts it silently, with no warning, and it does
nothing — the selector is `I` (already selected), whose diagnostic is `I001`.
Another instance of this repo's recurring "accepted, does nothing" theme.

**`select` left at `["E","F","I","UP","B"]`.** Measured cost of each candidate,
current baseline being 1 finding (`F841` on the deliberate `unused_value`):

| Added | New findings | Notes |
| --- | --- | --- |
| `ANN` | 0 | the fixture is fully annotated |
| `PLR` | 0 | |
| `SIM` | 0 | |
| `I` (`I00`) | 0 | already selected |
| `T20` | 1 | `T201` on the `print` in `src/main.py`; auto-fixable behind `--unsafe-fixes` |
| `D` | 8 | 6 × `D103` (the six test functions), `D100` (`src/main.py`), `D104` (`__init__.py`); also emits two `incompatible rules` warnings about D203/D211 and D212/D213 |
| `ALL` | 24 | adds 6 × `S101` (asserts in tests), 4 × `CPY001` missing-copyright-notice, `INP001` implicit-namespace-package, `ARG001`, `W292` |

**The one real overlap, which is not a config problem.** ruff `F841` and basedpyright
`reportUnusedVariable` both fire on `src/hello/greet.py:25`, so that line shows two
diagnostics for the same defect. basedpyright additionally reports
`reportUnusedParameter` at `greet.py:18`, which ruff would only catch via `ARG`
(not selected). Nothing to configure — both tools are doing their job.

### B4. LSP conveniences — `[ ]`

- [ ] **Add `ruff` as a second LSP server.** nixpkgs has **no** ruff vim plugin
      (`vimPlugins` has `coc-basedpyright` and `coc-pyright`, nothing ruff), but
      `ruff server` is a real subcommand (`ruff server --help` verified, ruff
      0.16.8). So define it as a custom server in `languages/python.nix`:
      ```nix
      lsp.servers.ruff = {
        cmd = [ "ruff" "server" ];
        filetypes = [ "python" ];
        packages.prefix = [ pkgs.ruff ];
      };
      ```
      `packages.prefix` is the generic per-server PATH option
      (`modules/lsp/servers/server.nix:66`), the same idiom already used for
      basedpyright. Note `cmd` must be explicit — nixvim's `package` option only
      derives a single-word `cmd`, so it cannot express `ruff server`.
      Payoff: ruff reports its own diagnostics and its own code actions
      ("fix all"), so lint and format agree instead of overlapping.
- [ ] **Import organisation.** With ruff server attached,
      `<leader>ca` → "source.organizeImports" works. Optionally add a direct bind:
      `<leader>ci` = `require('lint').try_lint({ linters = { 'ruff_fix' = true } })`.
- [ ] **`vim.lsp.completion`** — blink's `setupLspCapabilities` already handles
      this. Do **not** add `lsp.completion.enable`; it would double-register
      `vim.lsp.completion`.
- [ ] **`documentHighlight`** — optional. Neovim 0.12 does not enable it by
      default; `lsp.documentHighlight.enable` turns it on if you want
      reference highlighting while the cursor sits on a symbol.

### B5. `basedpyright` / nil / alejandra not in `devShells.default` — `[-]`

Agreed, no change. Recording the reasoning so it is not re-litigated: those
tools only ever need to be reachable **from nvim**, and they already are — the
nvim wrapper prepends `basedpyright-1.39.8`, `nil-2026-07-23`, `alejandra-4.0.0`,
`statix-0.5.8`, `deadnix-1.3.2`, `ruff-0.16.8` to PATH. Nothing runs them from an
interactive shell in your workflow.

### B6. `typeCheckingMode = "strict"` — `[ ]`

- [ ] In `hello-python/pyproject.toml`, add:
      ```toml
      [tool.basedpyright]
      typeCheckingMode = "strict"
      ```
- [ ] Then fix what it surfaces. `src/hello/greet.py` has a deliberate
      `broken()` (type error) and `unused_helpers()` (dead code). Under `strict`
      expect more: implicit-`Any` returns, missing return annotations,
      untyped defs.
- [ ] Decide whether `strict` belongs in `languages/python.nix` (shared, applies to
      every project) or only in the template. Recommend: **template only**. A new
      project inherits `recommended` and opts up once its own code is typed;
      `strict` from day one on a greenfield project mostly generates noise about
      unannotated signatures.
- [ ] If you do want it shared, remember `languages/python.nix` settings are
      overridden by `[tool.basedpyright]` in the project's own `pyproject.toml`,
      so the project file wins — you cannot force `strict` from the overlay.

---

## Part C — skills (`.opencode/skills/`)

Carried over from the original audit; still open.

### C1. `nixvim-keymaps/SKILL.md` — introspection advice is wrong — `[x]` fixed

Four of the four sub-tasks turned out to be either already satisfied or wrong
about the API. Re-verified against the installed which-key
`3.17.0-unstable-2025-10-28` on the real `.#python` config.

- [x] Remove the implication that group labels can be verified via
      `Mappings.get` / `Mappings.register`. **Already absent** — neither string
      appears in `SKILL.md`. Confirmed they never existed:
      `Mappings.get = nil`, `Mappings.register = nil`.
      The full export list, which the original finding got slightly wrong:

      ```
      VERSION  _parse  add  create  error  expect  fields  log  notifs  notify  parse  warn
      ```

      It had listed only `notifs notify fields _parse add create parse` and
      omitted `VERSION`, `error`, `expect` and `log`.
- [x] Document the approach that actually works. **Done**, but the recipe the
      finding gave is wrong in three places; see the corrections below.
- [x] Fix the group-label section per A2. **Done in `a9968b3`, and again in
      `9b6482b`** — the rule is now stated as "the spec entry alone is what
      renders the label", in both `SKILL.md` and the repo root `AGENTS.md`.
- [x] Note that `parse` drains the spec. **Confirmed**: `#spec` goes 9 → 0
      while `parse` still returns 9 mappings. Snapshot `lhs` first.

#### Three corrections to the recipe the finding claimed was "verified in this session"

1. **`require("which-key.buf").get({ mode = "n" }).tree.root._children` does not
   work.** It throws

   ```
   buf.lua:69: attempt to index field 'modes' (a nil value)
   ```

   because `Config.triggers.modes` is `nil` — even in a fully loaded config where
   `require("which-key").did_setup` is `true`. `require("which-key.config").get`
   does not exist either (`pcall` → `attempt to call a nil value`). The whole
   `which-key.buf` module loads fine (`Buf bufs cleanup clear get`), so this is a
   `Config.triggers` initialisation problem, not a missing module.
2. **Keys are *not* normalised on the route that works.** `Mappings.parse(spec)`
   returns `lhs` verbatim: `<leader>s` comes back as `"<leader>s"`, not `" s"`
   and not `"<Space>"`. The finding's "`root:find("<leader>t")` returns `nil`"
   warning is about the tree route, which does not work, so it is untestable
   advice.
3. **`require("which-key")` has no `config` and no `Mappings`.** Public exports
   are `add did_setup register setup show _queue`. The internal module is
   `which-key.mappings`, which is what `check_which_key_spec.sh` already uses.

Also corrected: `Mappings.create(m)` is the keymap setter
(`assert(m.lhs)` / `assert(m.mode)` / `assert(m.rhs)` then `vim.keymap.set`),
not a tree builder — passing a raw spec entry fails with `Missing lhs`. That is
the most likely reason a node-tree recipe never worked.

The one accurate part of the original finding is still there: reading
`Mappings.notifs` in a plain headless run reports zero for a broken spec because
the parse is lazy. `check_which_key_spec.sh` forces the parse, which is why it
is the only reliable headless check.

### C2. `check_which_key_spec.sh` leaks a temp file — `[x]` fixed

Both items were real, but the second one's stated failure mode was wrong.

- [x] `trap 'rm -f "$SPEC.body"' EXIT` — **done**. Confirmed the leak first:
      `/tmp/nixvim-keymaps-spec.lua.body` survived every run. The same one-line
      pattern was added to `check_group_icons.sh`, which leaked two more
      (`-icons.tsv`, `-names.tsv`); verified gone afterwards. The
      `-glyphnames.json` cache is left alone on purpose — it is an input, not
      staging. `-init.lua`, `-spec.lua` and `-check.lua` are also left in place,
      since they are the evidence you want after a failure.
- [x] `awk` exit regex indentation coupling — **done**, and the failure mode is
      **over**-capture, not zero extraction. Testing the old `^    \},$` against
      four renderings of the same table:

      | Rendering | old regex | new regex |
      |---|---|---|
      | 8-space entries, 4-space close (current) | 2 ✓ | 2 ✓ |
      | 2-space entries, 2-space close | 4 — swallowed `},` and `})` | 2 ✓ |
      | 6-space entries, 6-space close | 3 — swallowed `},` and `})` | 1 ✓ |
      | spec present but empty | 0 | 0, then the new guard fires |

      Over-capture is loud, not silent: the assembled `$SPEC` fails with
      `unexpected symbol near '}'`, which points at the script rather than at
      the cause. Now `/^[[:space:]]*\},?$/`, so the end of the table is found at
      any indentation.
- [x] `# spec entries == 0` assertion — **done**. It counts `group = ` lines,
      which is one per entry whether or not entries are rendered one per line.
      It replaces the bare `grep -q 'group = '` guard's misleading
      "could not locate the which-key spec table" message with
      "extracted 0 spec entries from … the table layout changed".
      `==> extracted 9 spec entries` now prints on every run.

### C3. `nixvim-language/SKILL.md` cites wrong nixvim paths — `[x]`

Checked against nixvim `4571c7a95787165cc7102d417a0fe4519bf6a995`, obtained fresh with
`nix eval --impure --raw --expr '(builtins.getFlake "$PWD").inputs.nixvim.outPath'`
rather than reusing the store path in the original finding.

- [x] **Sub-item 1 was false.** The skill cites exactly **one** `modules/` path
      pair (`grep -rn 'modules/' .opencode/skills/nixvim-language/` → SKILL.md:143
      alone): `modules/lsp/servers/default.nix` → `modules/top-level/output.nix`.
      **Both exist.** `modules/lsp/servers/` is real and not flat. The claim that
      the prose implies a `modules/plugins/` path is unsupported — that string
      appears nowhere. `modules/plugins` does not exist either way; it is
      `modules/plugins.nix`, a file. Replaced with a "Reading nixvim's own
      source" section that documents the layout traps that *are* real:
      plugin definitions live at `plugins/by-name/<name>/default.nix` (a sibling
      of `modules/`, imported by `modules/plugins.nix:20`, **not** under
      `modules/top-level/plugins/`, which holds only the pack machinery);
      `modules/lsp/servers/` is where per-server options live; and the plugin
      option name ≠ the Lua module name (`mini-snippets` →
      `moduleName = "mini.snippets"`).
- [x] **Sub-item 2 confirmed, with the exact chain.** The skill said only
      "expands to `--prefix PATH`". The mechanism is worth stating because it is
      why the neotest claim holds:

      | Step | Where |
      | --- | --- |
      | you set `lsp.servers.<name>.packages.prefix` | `modules/lsp/servers/server.nix:66` |
      | copied to the *per-server* `extraPackages` | `modules/lsp/servers/default.nix:166` |
      | that option is the top-level `extraPackages` | `modules/top-level/output.nix:371-372` |
      | becomes `--prefix PATH` on the **nvim wrapper** | `modules/top-level/output.nix:360` |

      Because `default.nix:166` is unconditional, one server's `packages.prefix`
      puts that env on nvim's own `PATH` for *every* plugin in the profile.
      Measured on the built `.#python`:
      `executable('pytest') = 1`, `executable('ruff') = 1`,
      `executable('basedpyright-langserver') = 1`, `vim.g.python_host_prog = nil`,
      `require('neotest').setup{}` succeeds. Also documented that the skill's old
      verification command was **useless** — grepping the wrapper for `--prefix`
      finds nothing, because nix lowers it into explicit `PATH=` lines; replaced
      with a command that asks nvim (`vim.env.PATH` + `executable("pytest")`),
      verified to print the env hash at PATH entry 6 and `1` on the last line.
- [x] **Sub-item 3 added**: `runner = "pytest"` means neotest execs `pytest`, so
      import resolution is *pytest's* job via
      `[tool.pytest.ini_options] pythonpath`. A project that omits it gets
      `ModuleNotFoundError` from neotest and it looks like an nixvim bug; nothing
      in `languages/<lang>.nix` can fix it.
- [x] **Sub-item 4 already correct.** `packages.prefix` was already documented as
      the per-server option, and the B4 citation checks out:
      `modules/lsp/servers/server.nix:66`. Added what was missing around it —
      the option is marked `visible = false; internal = true;` yet setting it is
      fine and emits **no** warning (`.#python` evaluates `config.warnings` to
      `[]`); `packages.suffix` is the override variant; `packageFallback`
      (`:56`, a *sibling* of `packages`, not a member of it) chooses whether the
      server's own `package` lands in `prefix` (default) or `suffix`; and
      `lsp.servers.<name>.extraPackages` does not exist.

### C4. No automated docs check — `[x]`

- [x] See A9. Highest-value script in the repo: it is the only finding that has
      silently rotted twice.

`scripts/check_docs.sh` in the `nixvim-keymaps` skill now diffs the generated
config against `nixvim/docs/keymaps.md` in both directions and fails on drift.
It is referenced from the skill's Verification section, its checklist (as a
required step after editing the doc) and its Resources list. The two false-pass
bugs that had to be fixed before it could detect the `New`/`Close` omissions are
written up under A9 — a docs check that cannot fail is worse than none, because
it gets trusted.

### C5. Verification scripts hardcode an absolute path — `[~]`

There are three scripts and all three hardcoded it.

- [x] All three now derive the default by walking up from `${BASH_SOURCE[0]}`
      four levels (`scripts/` → `<skill>/` → `skills/` → `.opencode/` → repo
      root), which works from any cwd and survives the repo moving. A first
      attempt used `git rev-parse --show-toplevel` instead, but that still
      breaks when a script is run outside a git repo, so it was not kept.
      Touched: `nixvim-keymaps/scripts/check_which_key_spec.sh`,
      `nixvim-keymaps/scripts/check_group_icons.sh`,
      `nixvim-language/scripts/check_language.sh`. Verified by running all three
      from a subdirectory with `NIXVIM_DIR` unset.
- [ ] `.opencode.json` also hardcodes `/home/cookiegigi/.config/opencode/skills`.
      Left alone: that is the user's global skills directory, and
      `~/.config/opencode/**` is off limits without asking.

---

## Part D — repo hygiene

### D1. Root `flake.nix` has no `checks` — `[ ]`

- [ ] Wire `check_which_key_spec.sh`, `check_group_icons.sh` and
      `check_language.sh` as flake `checks` so `nix flake check` runs them.
      Today all three are manual invocations.

### D2. No root `.gitignore` — `[ ]`

- [ ] `.direnv/` is currently ignored only by the **global**
      `/home/cookiegigi/.config/git/ignore`, which is a symlink into a nix store
      home-manager file. That will not hold on another machine or in CI.
- [ ] `.ruff_cache/` is ignored only by ruff's own self-written
      `.ruff_cache/.gitignore` containing `*`. Works today, fragile.

### D3. `cookie-agent/` is undocumented and non-functional — `[ ]`

- [ ] `cookie-agent/flake.lock` is uncommitted.
- [ ] `cookie-agent/flake.nix` is a byte-for-byte copy of `hello-python/flake.nix`.
- [ ] It has an empty `cookie-agent/cookie-agent/` subdir, no `src/`, no
      `pyproject.toml`, no tests.
- [ ] `AGENTS.md` does not mention it at all — the Scope section lists exactly
      `nixvim/` and `hello-python/`.
- [ ] Decide: finish it as a second template, or delete it. If it survives, give
      it its own `AGENTS.md` entry.

### D4. `nixvim/flake.nix` comment misattributes pytest — `[ ]`

- [ ] The comment says "neotest-python runs `pytest` through the interpreter found
      on PATH" next to a devShell entry listing pytest. The actual mechanism is
      `packages.prefix = [pythonEnv]` baking `python3-3.14.7-env` into the nvim
      wrapper's PATH (verified: the wrapper exports it). The devShell entry is for
      your interactive shell only.

---

## Verification checklist for any change in this file

`nix fmt .` must be given a path — bare `nix fmt` fails with
`unexpected end of file` (verified, it reads stdin).

```bash
cd nixvim

# formatting
nix fmt .

# keymaps
../.opencode/skills/nixvim-keymaps/scripts/check_which_key_spec.sh python
../.opencode/skills/nixvim-keymaps/scripts/check_group_icons.sh
nix run nixpkgs#alejandra -- --check flake.nix languages config plugins

# language overlay
../.opencode/skills/nixvim-language/scripts/check_language.sh nix
../.opencode/skills/nixvim-language/scripts/check_language.sh python

# builds
nix build .#base --no-link
nix build .#nix  --no-link
nix build .#python --no-link

# docs drift (C4, once written)
../.opencode/skills/nixvim-keymaps/scripts/check_docs.sh
```

New files are invisible to the flake until `git add`. Until then build with
`nix build "path:$PWD#python"`. Also note `.#devShells.python` does **not**
resolve — use `.#devShells.x86_64-linux.python`.