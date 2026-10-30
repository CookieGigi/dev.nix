---
name: nixvim-language
description: Adds or changes a per-language overlay in the Nixvim config at nixvim/languages/ in this repo, modelled on languages/python.nix, languages/nix.nix and languages/typescript.nix. This skill should be used when a request mentions adding support for a language, a new LSP server for a language, a formatter or linter for a filetype, a neotest adapter or test runner, or a new nixvim package/profile. It encodes the four integration points every overlay must set, the two registries in flake.nix that make an overlay live, the lib.forSystem API project flakes use to compose several languages into one profile, the packages.prefix idiom for handing a language environment to an LSP, and a verification script that catches overlays which build but are never wired in.
---

# Nixvim Language Overlays

## Overview

`nixvim/languages/` holds one module per language. Each overlay is a nixvim
module that wires four things for a single language, and `nixvim/flake.nix`
holds two registries -- overlay per language, tools per language -- from which
it generates the named packages, the per-language devShells, and the
`lib.forSystem` API that project flakes use to compose several languages into a
single profile.

Three failure modes make this harder than it looks:

1. **An overlay can be perfect and still do nothing.** Nothing imports
   `languages/` automatically. The `languages` registry in `flake.nix` lists
   module paths explicitly, so an overlay that is not named there is dead code
   that still type-checks.
2. **A wrong attribute name fails silently.** `plugins.lint.lintersByFt` is
   freeform, so `lintersByFt.rustt` is accepted and quietly produces no linter.
   `nix build` succeeds. Nothing warns.
3. **A devShell bug can hide from every cheap check.** `nix flake show` only
   shallow-evaluates `devShells`, so a `toolsFor` that returns the wrong shape
   prints a name and a type and looks fine. Only `nix build .#devShells...`
   forces it.

Verify against the config the package really generates, not against the source.

## Repo facts

- Config root: `nixvim/`. Core in `config/`, per-plugin in `config/plugins/`,
  per-language overlays in `languages/`.
- Overlays that exist: `nix.nix`, `python.nix`, `typescript.nix`. Packages built:
  `base`, `nix`, `python`, `typescript` (all generated from the registry).
- Consumers: `cookie-agent` (python + typescript), `hello-python`,
  `hello-typescript`, `kata/python`.
- `<leader>` is Space (`nixvim/config/opts.nix`).
- Every treesitter grammar is already installed (nixvim's
  `grammarPackages` default is `package.allGrammars`), so a new language needs
  **no** treesitter configuration. Do not add any.
- `nix fmt` is unusable in this repo. Use
  `nix run nixpkgs#alejandra -- --check flake.nix languages/<lang>.nix config plugins`.

## The four integration points

Every overlay sets these for its language. `languages/nix.nix` is the minimal
example (three of four — nix has no test runner); `languages/python.nix` is the
full one.

```nix
{pkgs, ...}: {
  # 1. LSP
  lsp.servers.<name> = {
    enable = true;
    package = pkgs.<package>;
    config = {
      cmd = ["<binary>"];
      filetypes = ["<lang>"];
      root_markers = [<marker> ".git"];
      settings.<name>.<section> = { ... };
    };
  };

  # 2. Formatter, via conform-nvim
  plugins.conform-nvim.settings.formatters_by_ft.<lang> = ["<formatter>"];

  # 3. Linter, via lint.nvim
  plugins.lint.lintersByFt.<lang> = ["<linter>"];

  # 4. Test adapter, via neotest -- only if the language has a test runner
  plugins.neotest.adapters.<lang> = {
    enable = true;
    settings = { ... };
  };
}
```

Notes that are easy to get wrong:

- The formatter key is `formatters_by_ft` (snake_case) but the linter key is
  `lintersByFt` (camelCase). They are not symmetric.
- nixvim's conform/lint options are freeform, so a typo in either key is
  accepted silently. Check the generated config, not the build result.
- Adapters are **not** part of neotest's core setup. `neotest` itself, its
  `<leader>t` keymaps, and its group label live in `config/plugins/neotest.nix`
  and `config/plugins/which-keys.nix`. Only the adapter goes here. See the
  `nixvim-keymaps` skill before touching keymaps or group labels.
- nixvim's `plugins.neotest.adapters.<name>` takes `enable`, `package`,
  `settings` — it generates the `require("neotest-<name>")` call. Do not write
  the `require` yourself.
- **A merged plugin pack can drop a plugin's root-level files.**
  `performance.combinePlugins` (on for all three profiles) links only the
  standard runtime subdirectories, so neotest-python's root-level `neotest.py`
  disappears and `require("neotest-python.base").get_script_path()` aborts with
  `neotest.py not found`. Neither `nix build` nor an `require`-ability check
  notices. Fix it by adding the plugin to
  `performance.combinePlugins.standalonePlugins` — that option takes
  **packages**, so bind `neotestPython = pkgs.vimPlugins.neotest-python;` in a
  `let` and pass it to both the adapter's `package` and the list.
  `check_language.sh` loads the adapter and resolves its script path for real,
  so it catches this; the generated-init grep does not.
- neotest-python's adapter method is `discover_positions`, not `positions`.
  Verify adapter method names against the installed plugin source rather than
  guessing; the adapter settings are flat keys (`runner`, `args`,
  `pytest_discover_instances`).

## Wiring it into flake.nix

`flake.nix` keeps two registries and derives everything else. An overlay does
nothing until it is in `languages`, and its shell tools do nothing until they
are in `languageTools`:

```nix
languages = {
  nix = ./languages/nix.nix;
  python = ./languages/python.nix;
  typescript = ./languages/typescript.nix;
};

languageToolsFor = system: let
  pkgs = inputs.nixpkgs.legacyPackages.${system};
in {
  nix = [];                          # nil ships in the nixvim wrapper
  python = [
    (pkgs.python3.withPackages (ps: [ps.pytest]))  # neotest execs pytest
    pkgs.ruff
    pkgs.basedpyright
  ];
  typescript = [
    pkgs.nodejs_24                   # runs the project's eslint
    pkgs.prettier
  ];
};
```

`packages` and `devShells` are generated with `builtins.mapAttrs` from those two
attrsets, so a language cannot have a profile but no shell, or a shell naming a
different set of tools than the profile. `base` (no overlay) and `default` (the
`nix` profile) are the only hand-written entries.

Do not add `eslint_d` to `languageTools.typescript`. nixpkgs' eslint install is
read-only, so the daemon writes its socket config next to it and dies with EROFS
(see the comment on `plugins.lint.lintersByFt` in `languages/typescript.nix`).
`eslint_d` belongs in the overlay's `packages.prefix`, where a project-local
`node_modules/.bin` wins.

Name things after the language. `check_language.sh` relies on the package name.

### Nix traps in this file, all hit while writing it

- **flake-parts rejects unknown options.** Not just inside `perSystem` (`The
  option 'perSystem.x86_64-linux.lib' does not exist`), also at the top level
  (`The option 'lib' does not exist`). A `lib` that closes over `system` is
  merged in *after* `mkFlake`, with a comment saying why.
- **`builtins.mapAttrs` applies its function to the name *and* the value.**
  `mapAttrs (_: mkNvim []) languages` calls the resulting derivation and fails
  with `attempt to call something which is not a function but a set`. Use both
  parameters: `(lang: _: mkNvim [lang])`.
- **Attrsets are recursive.** `toolsFor = langs: toolsFor system langs;` inside
  the attrset calls *itself*. The outer binding has to be named differently.
- **Function application binds tighter than attribute selection here.** In
  `languageToolsFor system.${lang}` Nix calls `languageToolsFor "python"` -- the
  `.${lang}` is an argument, not a selection. Because `pkgs` inside
  `languageToolsFor` is a lazy `let`, the resulting `legacyPackages.python`
  lookup never throws and the failure surfaces far away as `expected a list but
  found a set`. Write `(languageToolsFor system).${lang}`.


## Handing a language environment to the LSP

Some LSPs only find their toolchain when it is on `PATH`. If a server shells out
to a package that a devShell happens to provide, the server breaks whenever nvim
was launched from some other shell. Bake the environment in instead:

```nix
{pkgs, ...}: let
  pythonEnv = pkgs.python3.withPackages (ps: [ps.pytest]);
in {
  lsp.servers.basedpyright = {
    package = pkgs.basedpyright;
    packages.prefix = [pythonEnv];
    # ...
  };
}
```

This lands in the **nvim wrapper's own `PATH`**, not just the server's, so the
env is part of the store path rather than inherited from the launching shell.
The chain, verified against nixvim `4571c7a95787165cc7102d417a0fe4519bf6a995`:

| Step | Where |
| --- | --- |
| you set `lsp.servers.<name>.packages.prefix` | `modules/lsp/servers/server.nix:66` |
| nixvim copies it to the *per-server* `extraPackages` | `modules/lsp/servers/default.nix:166` |
| that option is the top-level `extraPackages` | `modules/top-level/output.nix:371-372` |
| top-level `extraPackages` becomes `--prefix PATH` on nvim | `modules/top-level/output.nix:360` (`extraWrapperArgs`) |

Because the step at `default.nix:166` is unconditional, **one server's
`packages.prefix` adds that env for every plugin in the profile** — neotest,
conform, lint included. On `.#python`, `pkgs.python3.withPackages (ps: [ps.pytest])`
makes `pytest` resolvable from inside nvim, which is the only reason
`runner = "pytest"` can shell out to it.

Three things to get right:

- The option is **`packages.prefix`**. `lsp.servers.<name>.extraPackages` does
  not exist, and `packages` holds only `{prefix, suffix}`.
- It is marked `visible = false; internal = true;` in nixvim, yet setting it is
  fine and emits no warning (`.#python` evaluates `config.warnings` to `[]`).
  Do not work around the `internal` flag.
- Bind the env in a `let`, not as a top-level module attribute. A stray
  top-level `pythonEnv = ...` is an unknown nixvim option and fails the build.

Use `packages.suffix` instead when a devShell version should win over the
pinned one. `packageFallback` (`:56`, a sibling of `packages`, not inside it)
decides whether the server's own `package` joins `suffix` (true) or `prefix`
(false, the default).

Verify the prefix actually landed, by asking nvim rather than the wrapper —
nix lowers `--prefix PATH` into explicit `PATH=` lines, so grepping the
wrapper for `--prefix` finds nothing and proves nothing:

```bash
"$(nix build .#python --no-link --print-out-paths | tail -1)/bin/nvim" --headless \
  -c 'lua io.write(vim.env.PATH .. "\n", tostring(vim.fn.executable("pytest")))' -c 'qa!'
```

The env hash must appear in `PATH` **and** the last line must be `1`.

### The `packages.prefix` PATH stops being consulted once a venv exists

`packages.prefix` gets packages to the editor along exactly one route: they end
up on the nvim wrapper's PATH, and `autoSearchPaths = true` is what lets
basedpyright read that PATH. Both halves matter. There is no other route —
basedpyright does not read `[project.dependencies]`.

So a project-local `.venv` changes what the LSP can see, because basedpyright
stops searching PATH once it finds a venv:

| Project state | venv-only package | a package only on the Nix-baked PATH |
| --- | --- | --- |
| no `.venv` | n/a | resolves |
| `.venv` without that package | resolves | **does not resolve** |
| `.venv` with that package | resolves | resolves |

The middle row is worth internalising: `pytest` keeps working in neotest and in
the shell, because both go through PATH, while the editor reports
`Import "pytest" could not be resolved`. Three environments disagree and only
one of them is broken.

Two corollaries:

- **Do not add `venvPath` / `venv` to the basedpyright settings.** It already
  auto-detects `./.venv`: a live client reports `venvPath = nil` while imports
  from the venv resolve perfectly. To confirm for yourself, drop a package that
  exists only inside `.venv` — with a `py.typed` marker, so no bundled stub can
  stand in for it — and check it type-checks before and after renaming `.venv`.
- **If a project does adopt a venv, it must be complete.** `uv sync` against dev
  dependencies in `pyproject.toml` gets that right by construction;
  `python3 -m venv .venv` and nothing else does not.

### Test runners need the project's `pythonpath`, not nvim's

`runner = "pytest"` means neotest execs `pytest`; import resolution is pytest's
job, via `[tool.pytest.ini_options] pythonpath = [...]` in the project's
`pyproject.toml`. If a project omits it, neotest reports
`ModuleNotFoundError: <pkg>` and it looks like an nixvim bug. It is not, and
nothing in `languages/<lang>.nix` can fix it — add `pythonpath` to the project.

## Checklist

1. Create `nixvim/languages/<lang>.nix` with the four integration points.
2. Add it to the `languages` registry in `nixvim/flake.nix`, plus its entry in
   `languageToolsFor`. Nothing else is needed — `packages`, `devShells` and
   `lib.forSystem` all derive from those two.
3. `git add` the new file — flakes cannot see untracked files. Until then run
   `check_language.sh` with `NIXVIM_FLAKE_REF="path:$PWD"`.
4. `./.opencode/skills/nixvim-language/scripts/check_language.sh <lang> [pkg] [adapter]`
5. `nix build .#devShells.x86_64-linux.<lang>` — the generated shell is where a
   wrong `languageToolsFor` entry finally throws.
6. Format: `nix run nixpkgs#alejandra -- --check flake.nix languages/<lang>.nix config plugins`
7. If you added keymaps or a group label, run the `nixvim-keymaps` skill's
   scripts and update `nixvim/docs/keymaps.md`.
8. If a project flake should pick up the language, add its name to that flake's
   `langs` list — nothing else changes there.

## Verification

`scripts/check_language.sh <language> [package] [adapter]` checks the overlay exists, that
`flake.nix` names it in the `languages` registry, that the package builds, and then
greps the **generated** `init.lua` for each of the four integration points, plus
`alejandra --check`.

It reports `RESULT: PASS`/`FAIL` and exits non-zero on failure. Run it from the
repo root. The second argument is only needed if the package is not named after
the language; the third only when the neotest module is named after the runner
(`typescript` → `vitest`).

A new overlay is untracked, and `.#` refuses to evaluate an untracked file
(`Path 'nixvim/languages/typescript.nix' ... is not tracked by Git`), so pass
`NIXVIM_FLAKE_REF="path:$PWD"` while authoring one.

Confirm the script itself still works after editing it — a check that cannot fail
is worthless. Both of these were verified to exit 1:

- An overlay present but absent from `flake.nix` → `flake.nix never imports
  ./languages/rust.nix -- the overlay is dead code`, then
  `.#rust does not build`.
- An overlay wired in but with `lintersByFt.rustt` misspelled → builds fine,
  reports `lint has no linters_by_ft entry for "rust"` and `RESULT: FAIL`.
- The neotest adapter's root-level script missing from a merged plugin pack →
  `the neotest adapter cannot reach its script -- BROKEN ...` and `RESULT: FAIL`.

## Adding a devShell to a downstream project

A separate flake that consumes `nixvim` composes its profile through
`nixvim.lib.forSystem`, which takes the system because `lib` is merged in after
`mkFlake` and therefore cannot see `perSystem`. One language list feeds both the
profile and the tools, so the two cannot name different overlays:

```nix
let
  langs = ["python" "typescript"];
  nixvimFor = nixvim.lib.forSystem system;
in {
  packages.${system}.default = nixvimFor.mkNvim langs;
  devShells.${system}.default = pkgs.mkShell {
    packages =
      [
        (nixvimFor.mkNvim langs)
        pkgs.uv                     # project-specific extras stay here
      ]
      ++ (nixvimFor.toolsFor langs);
  };
}
```

`mkNvim` always prepends the `nix` overlay, so nil is there without being asked
for. See `cookie-agent/flake.nix` (two languages) and `hello-typescript/flake.nix`
(one).

Do **not** put two `mkNvim` results in one devShell: two `bin/nvim` on `PATH`
means one silently shadows the other, and the shadowed profile's language is
simply gone. That is the whole reason this API exists.

Consuming flakes still cannot inject their own nixvim settings — `mkNvim` takes
no module argument. Reach for that only if a project actually needs it; the
extension point would be an extra argument threaded through `mkNvimFor`.

## Reading nixvim's own source

Two option names here are freeform and unverifiable by build, so the only way to
settle them is nixvim's source. Get the exact revision the flake pins — do not
read a store path from a previous session, it may be a different rev:

```bash
nix eval --impure --raw --expr \
  '(builtins.getFlake "$PWD").inputs.nixvim.outPath'
```

Layout traps, all confirmed at `4571c7a95787165cc7102d417a0fe4519bf6a995`:

- **Plugin definitions are not under `modules/`.** They live at
  `plugins/by-name/<name>/default.nix`, a sibling of `modules/`, which
  `modules/plugins.nix:20` imports. `modules/plugins` does not exist — it is
  `modules/plugins.nix`, a single file.
- **`modules/top-level/plugins/` holds the pack machinery**, not definitions:
  `mk-plugin-pack.nix`, `combine-plugins.nix`, `byte-compile-*.nix`, `utils.nix`.
  There is no `by-name/` there.
- `modules/lsp/servers/` is real and is where per-server options live
  (`server.nix`, `default.nix`, `packages.nix`, `custom/`). The tree is **not**
  flat — do not assume it is.
- Nixvim's plugin *option* name and the plugin's *Lua* module name differ.
  Check `moduleName` in `plugins/by-name/<name>/default.nix` before assuming
  which `require(...)` a settings block reaches — e.g. `mini-snippets` sets
  `moduleName = "mini.snippets"`.
