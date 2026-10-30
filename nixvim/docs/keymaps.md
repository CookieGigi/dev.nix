# Nixvim keymap reference

Add `keymaps` alongside `diagnostic.settings`, `lsp`, or `plugins` in the appropriate config module. Each entry uses a mode, a key, a command string as `action`, and an optional description. `<leader>` is Space in `config/opts.nix`.

## Diagnostics

| Action | Nixvim `action` |
| --- | --- |
| Show diagnostics at the cursor | `"<cmd>lua vim.diagnostic.open_float()<CR>"` |
| Next diagnostic | `"<cmd>lua vim.diagnostic.jump({ count = 1 })<CR>"` |
| Previous diagnostic | `"<cmd>lua vim.diagnostic.jump({ count = -1 })<CR>"` |
| Next error only | `"<cmd>lua vim.diagnostic.jump({ count = 1, severity = vim.diagnostic.severity.ERROR })<CR>"` |
| Current buffer's diagnostics in location list | `"<cmd>lua vim.diagnostic.setloclist()<CR>"` |
| All diagnostics in quickfix list | `"<cmd>lua vim.diagnostic.setqflist()<CR>"` |
| Toggle diagnostics globally | `"<cmd>lua vim.diagnostic.enable(not vim.diagnostic.is_enabled())<CR>"` |
| Toggle diagnostics for the current buffer | `"<cmd>lua vim.diagnostic.enable(not vim.diagnostic.is_enabled({ bufnr = 0 }), { bufnr = 0 })<CR>"` |

Neovim already maps `]d` and `[d` to next and previous diagnostic, and `<C-w>d` to the diagnostic float.

### Keys

Bound in `config/diagnostic.nix`, Normal mode:

| Key | Action | Description |
| --- | --- | --- |
| `<leader>du` | `"<cmd>lua vim.diagnostic.open_float()<CR>"` | Under cursor |
| `<leader>db` | `"<cmd>lua vim.diagnostic.setloclist()<CR>"` | Buffer |
| `<leader>dg` | `"<cmd>lua vim.diagnostic.setqflist()<CR>"` | Global |
| `<leader>dt` | `"<cmd>lua vim.diagnostic.enable(not vim.diagnostic.is_enabled())<CR>"` | Toggle |

## LSP

| Action | Nixvim `action` |
| --- | --- |
| Go to definition | `"<cmd>lua vim.lsp.buf.definition()<CR>"` |
| Go to declaration | `"<cmd>lua vim.lsp.buf.declaration()<CR>"` |
| Go to implementation | `"<cmd>lua vim.lsp.buf.implementation()<CR>"` |
| Go to type definition | `"<cmd>lua vim.lsp.buf.type_definition()<CR>"` |
| Find references | `"<cmd>lua vim.lsp.buf.references()<CR>"` |
| Show hover documentation | `"<cmd>lua vim.lsp.buf.hover()<CR>"` |
| Show signature help | `"<cmd>lua vim.lsp.buf.signature_help()<CR>"` |
| Rename symbol | `"<cmd>lua vim.lsp.buf.rename()<CR>"` |
| Code actions | `"<cmd>lua vim.lsp.buf.code_action()<CR>"` |
| Format buffer | `"<cmd>lua vim.lsp.buf.format()<CR>"` |
| Document symbols | `"<cmd>lua vim.lsp.buf.document_symbol()<CR>"` |
| Workspace symbols | `"<cmd>lua vim.lsp.buf.workspace_symbol()<CR>"` |
| Incoming calls | `"<cmd>lua vim.lsp.buf.incoming_calls()<CR>"` |
| Outgoing calls | `"<cmd>lua vim.lsp.buf.outgoing_calls()<CR>"` |
| Run code lens | `"<cmd>lua vim.lsp.codelens.run()<CR>"` |
| Refresh code lenses | `"<cmd>lua vim.lsp.codelens.refresh()<CR>"` |
| Toggle inlay hints in current buffer | `"<cmd>lua vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 }), { bufnr = 0 })<CR>"` |
| Restart LSP clients attached to current buffer | `"<cmd>lsp restart<CR>"` |

Neovim already maps `grn` to rename, `grr` to references, `gra` to code actions, `gO` to document symbols, and `grx` to run a code lens. It does **not** map `K` to hover on 0.12.5 — `K` is unmapped here, so hover is only reachable via `<leader>sd`. LSP actions require an attached server that supports the corresponding feature; this config enables `nil_ls` for Nix files.

### Keys

| Key | Action | Nixvim `action` |
| --- | --- | --- |
| `gd` | Go to definition | `"<cmd>lua vim.lsp.buf.definition()<CR>"` |
| `gD` | Go to declaration | `"<cmd>lua vim.lsp.buf.declaration()<CR>"` |
| `gi` | Go to implementation | `"<cmd>lua vim.lsp.buf.implementation()<CR>"` |
| `gI` | Go to type definition | `"<cmd>lua vim.lsp.buf.type_definition()<CR>"` |
| `gr` | Find references (location list) | `"<cmd>lua vim.lsp.buf.references()<CR>"` |
| `<leader>sd` | Show hover documentation | `"<cmd>lua vim.lsp.buf.hover()<CR>"` |
| `<leader>ss` | Show signature help | `"<cmd>lua vim.lsp.buf.signature_help()<CR>"` |
| `<leader>fr` | Find references (picker) | `"<cmd>lua Snacks.picker.lsp_references()<CR>"` |
| `<leader>cr` | Rename symbol | `"<cmd>lua vim.lsp.buf.rename()<CR>"` |

`gr` was a Vim default mapping and Neovim dropped it in 0.11, so re-using it
costs nothing. It and `<leader>fr` are deliberately different: `gr` fills the
location list, `<leader>fr` opens the picker over the same reference set. `grr`
also still does references, as a Lua default mapping.

## Plugin keymaps

These bindings are defined in `config/plugins/actions.nix`, `config/plugins/formatter.nix`, `config/plugins/linter.nix`, `config/plugins/snacks.nix`, `config/plugins/which-keys.nix`, `config/plugins/neotest.nix`, and `config/keymap.nix`:

| Key | Mode | Action | Source |
| --- | --- | --- | --- |
| `<leader>?` | Normal | List of keys | `which-keys.nix` |
| `<leader>ca` | Normal | Preview and choose an LSP code action | actions-preview |
| `<leader>cf` | Normal | Format buffer | Conform |
| `<leader>cl` | Normal | Lint buffer | nvim-lint |
| `<leader>cc` | Normal, Visual | Toggle comments | `keymap.nix` |
| `<leader>nt` | Normal | New tab | `keymap.nix` |
| `<leader>xt` | Normal | Close tab | `keymap.nix` |
| `<C-h>` | Normal | Focus left window | `keymap.nix` |
| `<C-j>` | Normal | Focus lower window | `keymap.nix` |
| `<C-k>` | Normal | Focus upper window | `keymap.nix` |
| `<C-l>` | Normal | Focus right window | `keymap.nix` |
| `<C-p>` | Normal | Previous file | `keymap.nix` |
| `<C-n>` | Normal | Next file | `keymap.nix` |
| `<leader>ff` | Normal | Find files | Snacks |
| `<leader>fg` | Normal | Live grep | Snacks |
| `<leader>gg` | Normal | Open Lazygit | Snacks |
| `<leader>g` | Normal | Git group label, no command | `which-keys.nix` |
| `g` | Normal | Go to group label, no command | `which-keys.nix` |
| `<leader>s` | Normal | Show group label, no command | `which-keys.nix` |
| `<leader>f` | Normal | Find group label, no command | `which-keys.nix` |
| `<leader>c` | Normal | Code group label, no command | `which-keys.nix` |
| `<leader>d` | Normal | Diagnostic group label, no command | `which-keys.nix` |
| `<leader>t` | Normal | Test group label, no command | `which-keys.nix` |
| `<leader>n` | Normal | New group label, no command | `which-keys.nix` |
| `<leader>x` | Normal | Close group label, no command | `which-keys.nix` |

These group labels do not invoke a plugin command. Every `<leader>` group label is declared in `config/plugins/which-keys.nix` as a `plugins.which-key.settings.spec` entry carrying an explicit `group` and `icon`, including the ones whose bindings are owned by other modules. The spec entry alone is what renders the label; a `keymaps` entry with `action = ""` is an optional extra that makes the prefix a real no-op mapping, and only `<leader>g` and `<leader>d` have one.

### actions-preview

The plugin exposes one action to invoke, `require('actions-preview').code_actions(opts)`. Its `setup(opts)` function configures the plugin; it is not a separate picker command. These are Nixvim `action` strings for the supported uses:

| Action | Nixvim `action` |
| --- | --- |
| Preview and select a code action (mapped to `<leader>ca` in Normal mode) | `"<cmd>lua require('actions-preview').code_actions()<CR>"` |
| Only quick fixes | `"<cmd>lua require('actions-preview').code_actions({ context = { only = { 'quickfix' } } })<CR>"` |
| Only refactor actions | `"<cmd>lua require('actions-preview').code_actions({ context = { only = { 'refactor' } } })<CR>"` |
| Only source actions | `"<cmd>lua require('actions-preview').code_actions({ context = { only = { 'source' } } })<CR>"` |
| Apply directly if exactly one action is available | `"<cmd>lua require('actions-preview').code_actions({ apply = true })<CR>"` |

`code_actions()` also supports Visual mode, but the current `<leader>ca` mapping is Normal mode only. To use a selection, add a Visual-mode mapping with the same action. Actions require an attached LSP server that supports code actions. Preview may not be available for server actions implemented as commands rather than text edits.

### neotest

Defined in `config/plugins/neotest.nix`, so these bindings exist in every package. The `<leader>t` group label is registered in `config/plugins/which-keys.nix` alongside the other leader groups. The plugin is enabled everywhere, but a test framework adapter is language specific: `languages/python.nix` adds the `neotest-python` adapter, so the `python` package can actually discover and run pytest tests.

| Key | Mode | Action | Nixvim `action` |
| --- | --- | --- | --- |
| `<leader>ta` | Normal | Run nearest test | `"<cmd>lua require('neotest').run.run()<CR>"` |
| `<leader>tf` | Normal | Run test file | `"<cmd>lua require('neotest').run.run(vim.fn.expand('%'))<CR>"` |
| `<leader>td` | Normal | Run test directory | `"<cmd>lua require('neotest').run.run(vim.fn.getcwd())<CR>"` |
| `<leader>tr` | Normal | Run last test | `"<cmd>lua require('neotest').run.run_last()<CR>"` |
| `<leader>ts` | Normal | Toggle test summary | `"<cmd>lua require('neotest').summary.toggle()<CR>"` |
| `<leader>to` | Normal | Show test output | `"<cmd>lua require('neotest').output.open({ enter = true })<CR>"` |
| `<leader>tw` | Normal | Toggle test watch | `"<cmd>lua require('neotest').watch.toggle()<CR>"` |

The `run` argument is optional, so `run.run()` uses the position under the cursor. Running a directory path runs every discovered test under it. `output.open_on_run` is `false`, so the output panel stays closed until you ask for it with `<leader>to`.

The adapter uses the `pytest` runner, so `pytest` must be importable by the interpreter on `PATH` inside `nix develop`. The `python` devShell provides it via `pkgs.python3.withPackages`.

### blink.cmp default preset

`config/plugins/completion.nix` selects the `default` preset. Its built-in completion keys are not Nixvim `keymaps` entries:

| Key | Action |
| --- | --- |
| `<C-Space>` | Show completion or toggle its documentation |
| `<C-e>` | Cancel completion |
| `<C-y>` | Select and accept a completion |
| `<Up>` / `<C-p>` | Previous completion |
| `<Down>` / `<C-n>` | Next completion |
| `<C-b>` / `<C-f>` | Scroll documentation up/down |
| `<Tab>` / `<S-Tab>` | Move forward/backward through snippet placeholders |
| `<C-k>` | Show or hide signature help |

These keys use fallbacks where appropriate, so their behavior depends on whether completion or a snippet is active.

### mini.snippets

`config/plugins/snippets.nix` enables `mini.snippets` as the engine behind blink.cmp's `snippets` source, and `completion.nix` sets `snippets.preset = "mini_snippets"` so the two agree. Its own mappings are created by the plugin, not by Nixvim `keymaps`:

| Key | Mode | Action |
| --- | --- | --- |
| `<C-j>` | insert | Expand the snippet matching the text before the cursor |
| `<C-l>` | insert | Jump to the next placeholder |
| `<C-h>` | insert | Jump to the previous placeholder |
| `<C-c>` | insert | Stop the active snippet session |

`<C-j>` overrides the Insert-mode newline that `<C-j>` is otherwise equivalent to. Change it with `plugins.mini-snippets.settings.mappings.expand` (set to `""` to disable).

`mini.snippets` has no filetype keying: `config.snippets` must be an array, and scoping by language requires a loader function that inspects `context.lang`. Nixvim types `settings` as a `lua value`, which rejects functions, so each language overlay supplies its loader via `lib.nixvim.mkRaw`. The snippet bodies themselves stay declarative Nix — see the `pythonSnippets` binding in `languages/python.nix`. A loader must also *return* an array; returning a dict of snippets is silently dropped.

Prefixes are expanded from blink.cmp as well: they appear as completion items of kind "snippet", selected with the completion keys above.

### Optional plugin actions

The following actions can be mapped but are not defined as keymaps in `config/plugins/`:

| Plugin | Action | Nixvim `action` |
| --- | --- | --- |
| Snacks | Open picker menu | `"<cmd>lua Snacks.picker()<CR>"` |
| Snacks | Find open buffers | `"<cmd>lua Snacks.picker.buffers()<CR>"` |
| Snacks | Find recent files | `"<cmd>lua Snacks.picker.recent()<CR>"` |
| Snacks | Find Git files | `"<cmd>lua Snacks.picker.git_files()<CR>"` |
| Snacks | Search current-buffer lines | `"<cmd>lua Snacks.picker.lines()<CR>"` |
| Snacks | Search the word under cursor | `"<cmd>lua Snacks.picker.grep_word()<CR>"` |
| Snacks | Search open buffers | `"<cmd>lua Snacks.picker.grep_buffers()<CR>"` |
| Snacks | Show all diagnostics | `"<cmd>lua Snacks.picker.diagnostics()<CR>"` |
| Snacks | Show current-buffer diagnostics | `"<cmd>lua Snacks.picker.diagnostics_buffer()<CR>"` |
| Snacks | Browse keymaps | `"<cmd>lua Snacks.picker.keymaps()<CR>"` |
| Snacks | Browse help | `"<cmd>lua Snacks.picker.help()<CR>"` |
| Snacks | Browse Git status | `"<cmd>lua Snacks.picker.git_status()<CR>"` |
| Snacks | Browse Git branches | `"<cmd>lua Snacks.picker.git_branches()<CR>"` |
| Snacks | Browse Git log | `"<cmd>lua Snacks.picker.git_log()<CR>"` |
| Snacks | Resume last picker | `"<cmd>lua Snacks.picker.resume()<CR>"` |
| Conform | Format current buffer | `"<cmd>lua require('conform').format({ lsp_format = 'fallback' })<CR>"` |
| Conform | Show formatter information | `"<cmd>ConformInfo<CR>"` |
| nvim-lint | Run configured linters now | `"<cmd>lua require('lint').try_lint()<CR>"` |
| Treesitter | Inspect syntax under cursor | `"<cmd>Inspect<CR>"` |
| Treesitter | Open syntax tree inspector | `"<cmd>InspectTree<CR>"` |
| which-key | Show available keymaps | `"<cmd>lua require('which-key').show()<CR>"` |

Conform already formats on save, and nvim-lint already runs on `BufWritePost` and `InsertLeave`. `web-devicons` supplies icons, not a command to map; Treesitter highlighting and indentation are automatic. Snacks has additional picker sources beyond those listed here.

## Built-in Neovim commands

Common core actions you can map without adding a plugin. These are examples, not every Neovim Ex command. In the tables, `Default key` means Neovim already provides that Normal-mode key; a custom mapping is optional and may override an existing key.

### Files and buffers

| Action | Nixvim `action` | Default key |
| --- | --- | --- |
| Save current file | `"<cmd>write<CR>"` | `:w` |
| Save all modified files | `"<cmd>wall<CR>"` | `:wa` |
| Quit current window | `"<cmd>quit<CR>"` | `:q` |
| Save and quit | `"<cmd>wq<CR>"` | `:wq` |
| Quit all windows | `"<cmd>qall<CR>"` | `:qa` |
| Close current buffer | `"<cmd>bdelete<CR>"` | `:bd` |
| List buffers | `"<cmd>ls<CR>"` | `:ls` |
| Next buffer | `"<cmd>bnext<CR>"` | `:bn` |
| Previous buffer | `"<cmd>bprevious<CR>"` | `:bp` |
| Alternate buffer | `"<cmd>buffer #<CR>"` | `<C-^>` |
| Create empty buffer | `"<cmd>enew<CR>"` | `:enew` |
| Reload current file from disk | `"<cmd>edit<CR>"` | `:e` |
| Open file under cursor | `"gf"` | `gf` |

Commands such as `:bdelete`, `:quit`, and `:edit` may refuse to run if they would discard unsaved changes. Avoid adding `!` unless you intend to discard them.

### Windows and tabs

| Action | Nixvim `action` | Default key |
| --- | --- | --- |
| Horizontal split | `"<cmd>split<CR>"` | `<C-w>s` |
| Vertical split | `"<cmd>vsplit<CR>"` | `<C-w>v` |
| Close window | `"<cmd>close<CR>"` | `<C-w>c` |
| Keep only current window | `"<cmd>only<CR>"` | `<C-w>o` |
| Focus left window | `"<C-w>h"` | `<C-w>h` |
| Focus lower window | `"<C-w>j"` | `<C-w>j` |
| Focus upper window | `"<C-w>k"` | `<C-w>k` |
| Focus right window | `"<C-w>l"` | `<C-w>l` |
| Focus next window | `"<C-w>w"` | `<C-w>w` |
| Equalize window sizes | `"<C-w>="` | `<C-w>=` |
| New tab | `"<cmd>tabnew<CR>"` | `:tabnew` |
| Next tab | `"<cmd>tabnext<CR>"` | `gt` |
| Previous tab | `"<cmd>tabprevious<CR>"` | `gT` |
| Close tab | `"<cmd>tabclose<CR>"` | `:tabclose` |

### Search, navigation, and lists

| Action | Nixvim `action` | Default key |
| --- | --- | --- |
| Search forward (enter a pattern) | `"/"` | `/` |
| Search backward (enter a pattern) | `"?"` | `?` |
| Next search match | `"n"` | `n` |
| Previous search match | `"N"` | `N` |
| Search word under cursor forward | `"*"` | `*` |
| Search word under cursor backward | `"#"` | `#` |
| Clear search highlighting | `"<cmd>nohlsearch<CR>"` | `:noh` |
| Go to start of file | `"gg"` | `gg` |
| Go to end of file | `"G"` | `G` |
| Jump backward | `"<C-o>"` | `<C-o>` |
| Jump forward | `"<C-i>"` | `<C-i>` |
| Open quickfix list | `"<cmd>copen<CR>"` | `:copen` |
| Close quickfix list | `"<cmd>cclose<CR>"` | `:cclose` |
| Next quickfix item | `"<cmd>cnext<CR>"` | `:cnext` |
| Previous quickfix item | `"<cmd>cprevious<CR>"` | `:cprevious` |
| Open location list | `"<cmd>lopen<CR>"` | `:lopen` |
| Next location-list item | `"<cmd>lnext<CR>"` | `:lnext` |
| Previous location-list item | `"<cmd>lprevious<CR>"` | `:lprevious` |

### Editing and display

| Action | Nixvim `action` | Default key |
| --- | --- | --- |
| Undo | `"u"` | `u` |
| Redo | `"<C-r>"` | `<C-r>` |
| Repeat last change | `"."` | `.` |
| Toggle comment on current line | `"<cmd>normal gcc<CR>"` | `gcc` |
| Delete current line | `"dd"` | `dd` |
| Yank current line | `"yy"` | `yy` |
| Paste after cursor | `"p"` | `p` |
| Reindent current line | `"=="` | `==` |
| Indent current line right | `">>"` | `>>` |
| Indent current line left | `"<<"` | `<<` |
| Toggle current fold | `"za"` | `za` |
| Open all folds | `"zR"` | `zR` |
| Close all folds | `"zM"` | `zM` |
| Toggle line wrapping | `"<cmd>set wrap!<CR>"` | `:set wrap!` |
| Toggle visible whitespace | `"<cmd>set list!<CR>"` | `:set list!` |
| Open terminal in current window | `"<cmd>terminal<CR>"` | `:terminal` |
| Open help for word under cursor | `"<cmd>help <C-r><C-w><CR>"` | `:help {topic}` |

`gc{motion}` toggles comments over a motion (for example, `gcip` for a paragraph), and `gc` toggles comments on a Visual selection. These built-in mappings use the buffer's `commentstring`; no comment plugin is needed. For a new keymap, `:normal gcc` expands the built-in mapping, while a plain `"gcc"` action may not because Nixvim mappings are non-recursive by default.

For Normal-mode commands such as `"dd"` or `"<C-w>h"`, use the key sequence directly as `action` rather than wrapping it in `<cmd>...<CR>`. The `:help` action above inserts the word under the cursor into the Ex command line.

## Example

Use the same `keymaps` syntax in either config module. For example, in `config/lsp.nix`:

```nix
_: {
  lsp = {
    # Existing LSP configuration goes here.
  };

  keymaps = [
    {
      mode = "n";
      key = "gd";
      action = "<cmd>lua vim.lsp.buf.definition()<CR>";
      options.desc = "Go to definition";
    }
  ];
}
```

`<leader>` is Space in `config/opts.nix`, so `g d` runs the definition jump.

For a plugin action, put a `keymaps` block alongside `plugins`, not inside the individual plugin settings. For example, in `config/plugins/formatter.nix`:

```nix
keymaps = [
  {
    mode = "n";
    key = "<leader>cf";
    action = "<cmd>lua require('conform').format({ lsp_format = 'fallback' })<CR>";
    options.desc = "Format buffer";
  }
];
```

References: [Neovim quick reference](https://neovim.io/doc/user/quickref/), [Neovim diagnostics](https://neovim.io/doc/user/diagnostic/), [Neovim LSP](https://neovim.io/doc/user/lsp/), [actions-preview](https://github.com/aznhe21/actions-preview.nvim), [Snacks picker](https://github.com/folke/snacks.nvim/blob/main/docs/picker.md), [blink.cmp presets](https://github.com/Saghen/blink.cmp/blob/main/lua/blink/cmp/keymap/presets.lua), [Conform](https://github.com/stevearc/conform.nvim), [nvim-lint](https://github.com/mfussenegger/nvim-lint), [which-key](https://github.com/folke/which-key.nvim), [neotest](https://github.com/nvim-neotest/neotest), and [neotest-python](https://github.com/nvim-neotest/neotest-python).
