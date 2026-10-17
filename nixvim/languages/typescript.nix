{pkgs, ...}: {
  # ts_ls wraps tsserver, which ships in a separate npm package. The nixpkgs
  # derivation bakes an absolute fallback `tsserver.js` path into the bundle
  # (TypeScriptVersionProvider.getUserSettingVersion's `fallbackTsserverPath`),
  # so the server resolves TypeScript even in a project with no node_modules --
  # which means no `packages.prefix` is needed for it here.
  #
  # `packages.prefix` is used anyway, for the *other* two tools. `prettier` and
  # `eslint_d` are found on PATH, not from the server: conform resolves
  # `prettier` via `util.from_node_modules` (which falls back to the bare name
  # on PATH) and nvim-lint's `eslint_d` linter falls back to the bare name when
  # `./node_modules/.bin/eslint_d` is absent. Both lookups happen in the nvim
  # process, so the only way to reach nixpkgs' copies is the nvim wrapper's own
  # PATH -- which is what `packages.prefix` derives. A project-local
  # node_modules/.bin still wins, so a pinned per-project version is preferred
  # when the project has one.
  lsp.servers.ts_ls = {
    enable = true;
    package = pkgs.typescript-language-server;
    packages.prefix = [
      pkgs.prettier
      pkgs.eslint_d
    ];
    config = {
      cmd = [
        "typescript-language-server"
        "--stdio"
      ];
      filetypes = [
        "javascript"
        "javascriptreact"
        "typescript"
        "typescriptreact"
      ];
      root_markers = [
        "tsconfig.json"
        "jsconfig.json"
        "package.json"
        ".git"
      ];
    };
  };

  # conform falls back to `lsp_format` only when no conform formatter matches,
  # so ts_ls' built-in formatter stays available as a fallback without ever
  # winning over prettier.
  plugins.conform-nvim.settings.formatters_by_ft = {
    javascript = ["prettier"];
    javascriptreact = ["prettier"];
    typescript = ["prettier"];
    typescriptreact = ["prettier"];
  };

  # eslint_d needs a writable directory next to its eslint install: it writes
  # the daemon socket config to `<eslint dir>/.eslint_d`. In a project without
  # its own eslint, nixpkgs' eslint_d falls back to the eslint bundled inside
  # the read-only store, so the daemon dies with EROFS and the launcher reports
  # the misleading `Failed to start daemon -- Timed out waiting for config`.
  # Nothing in this overlay can fix that; eslint has to come from the project's
  # own node_modules.
  plugins.lint.lintersByFt = {
    javascript = ["eslint_d"];
    javascriptreact = ["eslint_d"];
    typescript = ["eslint_d"];
    typescriptreact = ["eslint_d"];
  };

  # neotest itself is configured in config/plugins/neotest.nix; only the adapter
  # is language specific. neotest-vitest needs no `standalonePlugins` entry --
  # unlike neotest-python it has no root-level script, everything it loads is
  # under `lua/`, which the merged plugin pack links.
  #
  # No `settings` either: with none given, the adapter resolves vitest from the
  # project's own `node_modules/.bin/vitest` (`getVitestCommand`), which is the
  # only correct answer since the project pins its own vitest version.
  # The option is named after the adapter's *module* (`neotest-vitest`), not
  # after the language: nixvim's `plugins.neotest.adapters` only has options for
  # the names in its own adapters-list.nix, and each one generates
  # `require('neotest-<name>')`.
  plugins.neotest.adapters.vitest = {
    enable = true;
    package = pkgs.vimPlugins.neotest-vitest;
  };
}
