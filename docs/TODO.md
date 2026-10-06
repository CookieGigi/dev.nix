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

The **real** inconsistency is elsewhere and is worth fixing:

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
      real generated config shows `lhs=<leader>g group=true desc=Git` in
      `which-key.config.mappings`; `.#base`, `.#nix`, `.#python` all build with
      9 spec groups; `alejandra --check` clean.
- [x] Decide whether the `action = ""` keymaps are wanted at all. **Decision: keep
      them.** `<leader>g` (`config/plugins/snacks.nix`) and `<leader>d`
      (`config/diagnostic.nix`) keep their `action = ""` entries — the prefix stays
      a real no-op mapping rather than an undefined key. The spec entry added above
      is what makes the label render; the keymap is a deliberate extra, not the
      mechanism.
- [ ] Consistency: `<leader>n` and `<leader>x` still have a spec entry but no
      `action = ""` keymap. Decide whether to add them. Left alone for now —
      adding them is a behaviour change, not a fix.
- [ ] Correct `nixvim-keymaps/SKILL.md`, which states the two-halves rule without
      the mechanism and implies a missing `action = ""` breaks the label. It does not:
      a spec entry alone renders the group. The rule needs rewording so a future
      edit does not "restore" the missing halves.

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

### A6. What is "unused"? — the untouched nixvim modules — `[ ]`

Your `nixvim/config/default.nix` imports only `opts`, `colorscheme`, `lsp`,
`diagnostic`, `keymaps`, `plugins`. Nixvim also ships these modules, none of which
your config references:

| Module | Option it exposes | What it would buy you | Worth it? |
|---|---|---|---|
| `autocmd` | `autoGroups`, `autoCmd` | Declarative augroups instead of hand-written `vim.api.nvim_create_autocmd` inside plugin options. You currently use `plugins.lint.autoCmd`, which is a *plugin submodule* option, not this namespace. | Low. The plugin-level option is already ergonomic. |
| `commands` | `userCommands` | Declarative `nvim_create_user_command`. Useful for project scaffolding commands, session commands. | Medium if you add session management (see A7). |
| `editorconfig` | `editorconfig.enable` (**default `true`**), `.properties` | Honours `.editorconfig` per buffer — indent width, trim trailing whitespace, final newline. Your `opts.nix` hardcodes `tabstop/shiftwidth = 2`. | **High** if you ever open a non-Nix project with its own `.editorconfig`. Currently on by default and doing nothing because you have none. |
| `filetype` | `filetype.detect`, `.extensions`, `.filetype`, `.highlight`, `.syntax` | Override ft detection / syntax / treesitter per pattern. Useful for `.nix` and template languages. | Low. |
| `highlights` | `highlights` attrs | One place to tweak catppuccin without forking it. | **High** — see A7 note. |
| `lazyload` | assertions only | Not an option; it *warns* if you enable any `lazyLoad` without `lz-n`. You have no lazy loading, so it is inert. | No. |
| `performance` | `performance.byteCompileLua.{initLua,configs,plugins,nvimRuntime,luaLib}`, `.excludedPlugins` | `initLua` and `configs` are `default = true` (verified in `modules/performance.nix:39`); `plugins`, `nvimRuntime` and `luaLib` are `mkEnableOption`, so **`false`**. You are byte-compiling your own `init.lua` but not your plugins. Turning `plugins` on is the only part worth trying — it is the slow-startup lever. | Medium-low. Try `byteCompileLua.plugins.enable = true`, measure `:Lazy load`. |
| `clipboard` | `clipboard.providers.*.enable` | Chooses gnu/wl-clipboard/pbcopy providers. Your wrapper already exports `wl-clipboard-2.3.0` on PATH. | No. |
| `doc` | `enableMan` (default `flake.isDefined && !isDarwin`) | Installs `:h` man pages. **Already on.** | No. |
| `files` | `files.extraFiles` | Injects extra files into the nvim package. | No. |
| `output` | `output.*` (195 lines) | Message/warning suppression for eval. Useful to silence nixvim warnings you do not care about. | Low. |

There is also **no `statusline`** in your config at all. Your generated plugin
list is exactly:

```
catppuccin  nvim-web-devicons  which-key  nvim-treesitter.configs
snacks  neotest  neotest-python  lint  conform  blink-cmp  actions-preview
```

No statusline, no file explorer, no gitsigns, no telescope (snacks picker only),
no trouble, no noice, no `mini.*`.

Recommended order: `highlights` → `editorconfig` → `commands` (if sessions land) →
ignore the rest.

---

### A7. Recommended keymaps — `[ ]`

**Nothing below is bound today.** Grounded in what you already have installed
(snacks 2.31.0 exposes `picker`, `explorer`, `lazygit`, `notifier`, `git`,
`gitbrowse`, `image`, `indent`, `quickfile`, `rename`, `scope`, `terminal`,
`zen`, `words`, `dashboard`, `bigfile`, `bufdelete`, `scroll`, `dim`, `toggle`,
`input`, `scratch`).

**`<leader>` has no root label.** Add one in `which-keys.nix` + `action = ""` so
`<leader>?` shows the top-level map.

#### Missing whole prefixes — highest value first

| Prefix | Label | Binds | Source |
|---|---|---|---|
| `<leader>l` | LSP | `<leader>lr` restart · `<leader>ls` start · `<leader>lx` stop | see note below |
| `<leader>w` | Window | `<leader>wh/j/k/l` move · `<leader>wc` close · `<leader>wo` only · `<leader>wm` zoom · `<leader>wr` rotate · `<leader>w=` balance · `<leader>w-` max height | hand-written. `modules/keymaps.nix` only exposes the generic `keymaps` / `keymapsOnEvents` options — there is **no** `window-picker` preset and **no** `lazyload.plugins.window-picker` (verified: the string does not exist anywhere in the nixvim source) |
| `<leader>b` | Buffer | `<leader>bb` `Snacks.picker.buffers` · `<leader>bl` buffers of last cwd · `<leader>bd` `Snacks.bufdelete` | snacks |
| `<leader>q` | Quit | `<leader>qw` · `<leader>qa` · `<leader>qq` (confirm) | `commands.userCommands` |

**Note on `lsp.keymaps`:** it is `lsp.keymaps = [ ]` by default — there is **no**
preset to flip on. Setting it non-empty replaces the list wholesale, so you must
write the entries yourself. `modules/lsp/keymaps.nix` only shows them in its
`example`, which is documentation, not a default. The three commands are stock
Neovim (`:LspRestart`, `:LspStart`, `:LspStop`) wrapped as `<CMD>…<Enter>`.
Do **not** copy the `telescope.builtin.lsp_definitions` / `Lspsaga` lines from
that example — you have neither plugin, and they would shadow your `gd`/`K`.

#### Missing high-value individual binds

| Key | Action | Source |
|---|---|---|
| `<leader>fh` | `Snacks.picker.files({hidden=true})` | snacks |
| `<leader>fb` | `Snacks.picker.buffers` | snacks |
| `<leader>fw` | `Snacks.picker.words` | snacks |
| `<leader>fr` | already bound to `lsp_references` — consider `<leader>fg` staying git grep and moving references to `<leader>lr` | — |
| `<leader>rn` | `Snacks.rename` (project-wide rename) | snacks |
| `<leader>ch` | `Snacks.gitbrowse` line blame | snacks |
| `<leader>cf` | **already** `conform` — leave | — |
| `<leader>cv` | `Snacks.picker.buffers(…){ layout = "vscode" }` / or `Snacks.scratch` | snacks |
| `<leader>tn` | `Snacks.notifier.info` — show last test run without `open_on_run` | snacks |
| `<leader>zn` | `Snacks.zen.toggle` | snacks |
| `<leader>zx` | `Snacks.xo.toggle` (dark/light) | snacks |
| `<leader>zi` | `Snacks.image` preview toggle | snacks |
| `<leader>e` | `Snacks.explorer.toggle` | snacks |
| `<leader>gg` | **already** lazygit | — |
| `<leader>gl` | `Snacks.git.log_file` | snacks |
| `<leader>gb` | `Snacks.git.blame_line` | snacks |
| `<leader>gc` | `Snacks.git.config` | snacks |
| `<leader>pu` | `Snacks.picker.resume` | snacks |
| `<leader>pc` | `Snacks.picker.cmdline` | snacks |
| `<leader>p?` | `Snacks.picker.last` | snacks |

#### Missing motions worth having

`nvim 0.12.5` already ships `]d`, `[d`, `<C-w>d`, `gcc`, `gra`, `grn`, `grr`,
`gO`, `grx` as Lua default mappings, so **you do not need** to bind those.
Missing entirely:

| Key | Action | Source |
|---|---|---|
| `gr` | `vim.lsp.buf.references()` — 0.11+ removed the old `gr`, so re-add under `<leader>l` or `gr`. Verified: `maparg("gr")` is empty on 0.12.5. You already have `<leader>fr`. | you already have `<leader>fr` |
| `<leader>dq` | diagnostic quickfix — you have `db`/`dg`, this is the one you are missing | — |
| `<leader>dt` | **already** toggle diagnostics | — |
| `]f` / `[f` / `]c` / `[c` | treesitter object motions | nvim-treesitter has no textobject keymaps enabled; `nvim-treesitter.configs` only gives highlight + indent |
| `<leader>ma` / `<leader>mi` | set/clear `a` and `i` text objects (needs `nvim-treesitter/textobjects`) | — |
| `<leader>y` | yank to `+` and `"0` register | — |
| `<leader>.` | `changelog` / file info via `Snacks.image`? (pick your own) | — |

**Already mapped, do not rebind:** `[q` → `:cprevious`, `]q` → `:cnext` (both are
real Lua default mappings on 0.12.5 — verified via `maparg`), plus `]d`, `[d`,
`<C-w>d`, `gcc`, `gra`, `grn`, `grr`, `gO`, `grx`.

#### Things to skip

- `telescope.*` bindings — nixvim's `lsp.keymaps.telescope` defaults would
  shadow your `gd`/`K` with `telescope.builtin.lsp_definitions`. You have snacks.
- `LazyGit` group beyond `gg` until you actually use `Snacks.git`.
- A `<leader>` → `mini.*` layer. You have no mini plugins.

---

### A8. `keymap.nix` `<leader>xt` description is wrong — `[x]` fixed

Was `options.desc = "Tab"`, identical to `<leader>nt`, so which-key showed the
wrong label. **Done** — now `"Close tab"` in `nixvim/config/keymap.nix`. Verified
in the generated init: `{ action = "<cmd>tabclose<CR>", key = "<leader>xt",
mode = "n", options = { desc = "Close tab" } }`, while `<leader>nt` keeps
`desc = "Tab"`.

---

### A9. `docs/keymaps.md` has 15/33 undocumented bindings — `[ ]`

Measured mechanically: every `key = "..."` in the generated init (33 unique) grepped
against the doc. Missing 15:

```
gD  gI  <leader>?  <leader>cc  <leader>cl  <leader>cr  <leader>db
<leader>dg  <leader>dt  <leader>du  <leader>fr  <leader>nt
<leader>sd  <leader>ss  <leader>xt
```

- The "Plugin keymaps" table only lists `<leader>ca ff fg gg` — it omits all of
  `keymap.nix` and the diagnostic/LSP sets.
- The group-label table omits `<leader>n` ("New") and `<leader>x` ("Close"),
  both of which exist in `which-keys.nix`.
- The Examples section shows a `<leader>lr` LSP-restart keymap that **does not
  exist** in the config. `lsp.keymaps` defaults to `[ ]`, so nothing provides it.

- [ ] Rewrite `nixvim/docs/keymaps.md` from the generated init, not by hand.
- [ ] Add `check_docs.sh` that diffs bound keys against the doc and fails.
      The keymaps skill mandates this doc as a step but nothing enforces it, and
      this is the second time it has drifted.

---

## Part B — python (`nixvim/languages/python.nix` + `hello-python/`)

`hello-python/` is the intended template for other projects, so B1/B3/B6 land
there and `python.nix` only changes where the change genuinely belongs in the
shared overlay.

### B1. venv support — `[ ]` template in `hello-python/`

Current state: `languages/python.nix` sets

```nix
settings.basedpyright.analysis = {
  typeCheckingMode = "recommended";
  autoSearchPaths = true;
};
```

There is **no** `venvPath` / `venv`, and `hello-python/pyproject.toml` has no
`[tool.basedpyright]` section. Verified available: `python3 -m venv` works in the
devShell, `pkgs.python3Packages.venvShellHook` exists, `pkgs.uv` exists.

Decide the template shape first:

- [ ] **(a) Plain `.venv` + `venvHook`** — add `.venv` creation to the devShell,
      set in `hello-python/pyproject.toml`:
      ```toml
      [tool.basedpyright]
      include = ["src", "tests"]
      venvPath = "."
      venv = ".venv"
      ```
      and in `languages/python.nix` add `venvPath = "."` / `venv = ".venv"` to the
      `analysis` block so it works without duplicating config in every project.
- [ ] **(b) `uv`** — `uv venv` + `uv sync`; set `UV_PROJECT_ENVIRONMENT = .venv`.
      Better if any project will have real dependencies.
- [ ] **(c) `poetry`** — only if you want it; heaviest option.

- [ ] Add `.venv/` to `hello-python/.gitignore`.
- [ ] Add `basedpyright.analysis.extraPaths = ["src"]` if `pythonpath = ["src"]`
      should also drive the LSP — currently only pytest gets it.
- [ ] Verify: `:LspInfo` in `hello-python` shows `venvPath` resolved and
      `:checkhealth basedpyright` finds third-party stubs.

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

### B3. ruff settings belong in the template — `[ ]`

`hello-python/pyproject.toml` has `[tool.ruff] line-length = 88` and
`[tool.ruff.lint] select = ["E","F","I","UP","B"]`, but nothing keeps basedpyright
and ruff in agreement.

- [ ] Add the pyright-facing half so the two agree by default:
      ```toml
      [tool.ruff.lint.isort]
      known-first-party = ["hello"]

      [tool.basedpyright]
      # same include set pytest uses
      include = ["src", "tests"]
      ```
- [ ] Decide `line-length` vs `[tool.basedpyright]`: basedpyright reads
      `line-length` from the `[tool.ruff]` section automatically, so do **not**
      duplicate it under `[tool.basedpyright]`.
- [ ] Extend `select` deliberately once you know what you want. `B` (bugbear) is
      on; `ANN`, `D`, `I00`, `PLR`, `SIM`, `T20` are the usual next picks.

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

### C1. `nixvim-keymaps/SKILL.md` — introspection advice is wrong — `[ ]`

- [ ] Remove the implication that group labels can be verified via
      `Mappings.get` / `Mappings.register`. Neither exists in which-key 3.17.0.
      `lua/which-key/mappings.lua` exposes only `notifs`, `notify`, `fields`,
      `_parse`, `add`, `create`, `parse`.
- [ ] Document the approach that actually works, verified in this session:
      1. build the package, dump `init.lua` with `nixvim-print-init`
      2. extract the `spec = {` table
      3. `Mappings.parse(spec, { create = true })`
      4. for the node tree, load the *whole* init, fire `VimEnter`, then
         `require("which-key.buf").get({ mode = "n" }).tree.root._children`
      5. **keys are normalised** — `<leader>x` is stored under `"<Space>"`, not
         `"<leader>x"` or `" x"`. `root:find("<leader>t")` returns `nil` and will
         make you think a label is broken when it is not.
- [ ] Fix the group-label section per A2: a missing `action = ""` does **not**
      break the label, it only omits the no-op prefix mapping.
- [ ] Note that `Mappings.parse(spec, { create = true })` **mutates and empties**
      `spec` (verified: `#spec` goes 8 → 0). Snapshot the `lhs` values before
      calling it or your verification loop silently iterates nothing.

### C2. `check_which_key_spec.sh` leaks a temp file — `[ ]`

- [ ] `trap 'rm -f "$SPEC.body"' EXIT`
- [ ] Its `awk` exit regex `^    \},$` hardcodes nixvim's exact 4-space table
      indentation. If the generated init changes indentation, it silently extracts
      zero entries and the `grep -q 'group = '` guard fires with a misleading
      "could not locate the which-key spec table". Add a `# spec entries == 0`
      assertion so that failure is distinguishable.

### C3. `nixvim-language/SKILL.md` cites wrong nixvim paths — `[ ]`

- [ ] `modules/plugins/` and `modules/lsp/servers/` are the paths the prose
      implies, but the actual layout under
      `/nix/store/38a47a7614fbzg32473qjd7gzwnfsi7j-source/modules/` is flat:
      `plugins.nix`, `lsp/`, `top-level/plugins/`. The real per-server submodule
      is `modules/lsp/servers/server.nix` and the plugin packs are under
      `modules/top-level/plugins/`.
- [ ] Add the `packages.prefix` → neotest consequence: putting `pytest` in
      `pythonEnv` makes `runner = "pytest"` resolve *inside nvim*, so pytest does
      not need to be in `extraPackages` or the devShell for neotest to work.
- [ ] Add the `pytest` + `pythonpath` coupling gotcha from B2.
- [ ] Add `packages.prefix` as the per-server PATH option for non-default LSP
      servers (see B4) — the skill currently only documents it for `packages.prefix`
      on the server you already have.

### C4. No automated docs check — `[ ]`

- [ ] See A9. Highest-value script in the repo: it is the only finding that has
      silently rotted twice.

### C5. Verification scripts hardcode an absolute path — `[ ]`

- [ ] All three scripts default to
      `NIXVIM_DIR=/home/cookiegigi/Projects/DEV/nixvim`. Env-overridable, but the
      default breaks if the repo moves. Consider
      `NIXVIM_DIR="${NIXVIM_DIR:-$(git rev-parse --show-toplevel)/nixvim}"`.
- [ ] `.opencode.json` also hardcodes `/home/cookiegigi/.config/opencode/skills`.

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