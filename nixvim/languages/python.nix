{
  lib,
  pkgs,
  ...
}: let
  # basedpyright resolves imports from PATH when `autoSearchPaths` is on, so
  # prefixing this env bakes `pytest` into the generated wrapper's PATH and the
  # LSP keeps working no matter which shell launched nvim. `packages.prefix`
  # (not `extraPackages`) is the per-server option; the top-level
  # `extraPackages` is what nixvim derives from it.
  pythonEnv = pkgs.python3.withPackages (ps: [ps.pytest]);

  # neotest-python needs to stay out of the merged plugin pack. The pack only
  # links the standard runtime directories (`/lua`, `/doc`, `/queries`, ...),
  # so neotest-python's root-level `neotest.py` is dropped and
  # `base.get_script_path()` aborts with "neotest.py not found". As a
  # standalone plugin it gets its own runtimepath entry and the file is found
  # again. The pack entry is named `vimplugin-neotest-python` because
  # nixpkgs' `buildVimPlugin` prefixes plugin names, and neotest-python matches
  # the resolved path against the `neotest-python/` suffix, so that still works.
  neotestPython = pkgs.vimPlugins.neotest-python;

  # `mini.snippets` (enabled in config/plugins/snippets.nix, which is also where
  # the blink.cmp `mini_snippets` preset lives) has no filetype keying of its
  # own. `config.snippets` must be an *array*, scoping by language is done with
  # a loader function that inspects `context.lang`, and a loader must return an
  # array too (a dict of snippets is silently dropped). The bodies therefore
  # live here as a Nix dict for readability and the loader flattens them with
  # `attrValues`. `context.lang` is the treesitter language at the cursor,
  # falling back to 'filetype'.
  #
  # The loader has to be raw Lua because nixvim types `settings` as a
  # `lua value`, which does not admit functions.
  pythonSnippets = {
    def = {
      prefix = [
        "def"
        "d"
      ];
      body = ''
        def $1($2) -> $3:
            """$0"""
      '';
      desc = "Annotated function with docstring";
    };
    adef = {
      prefix = "adef";
      body = ''
        async def $1($2) -> $3:
            """$0"""
      '';
      desc = "Annotated async function";
    };
    cls = {
      prefix = [
        "cls"
        "c"
      ];
      body = ''
        class $1($2):
            """$0"""
      '';
      desc = "Class with docstring";
    };
    init = {
      prefix = "init";
      body = ''
        def __init__(self$1) -> None:
            $0
      '';
      desc = "__init__ with annotated self attributes";
    };
    prop = {
      prefix = "prop";
      body = ''
        @property
        def $1(self) -> $2:
            return self.$3$0
      '';
      desc = "Annotated read-only property";
    };
    dtc = {
      prefix = [
        "dtc"
        "dataclass"
      ];
      body = ''
        @dataclass
        class $1:
            $2: $3
            $0
      '';
      desc = "Dataclass with one annotated field";
    };
    enum = {
      prefix = "enum";
      body = ''
        class $1(Enum):
            $2 = "$3"
            $0
      '';
      desc = "Enum class with one member";
    };
    main = {
      prefix = [
        "main"
        "ifm"
      ];
      body = ''
        def main() -> None:
            $0


        if __name__ == "__main__":
            main()
      '';
      desc = "main() plus __main__ guard";
    };
    try = {
      prefix = "try";
      body = ''
        try:
            $1
        except $2 as $3:
            $0
      '';
      desc = "try/except block";
    };
    "with" = {
      prefix = "with";
      body = ''
        with $1 as $2:
            $0
      '';
      desc = "Context manager block";
    };
    "for" = {
      prefix = "for";
      body = ''
        for $1 in $2:
            $0
      '';
      desc = "for loop";
    };
    while = {
      prefix = "while";
      body = ''
        while $1:
            $0
      '';
      desc = "while loop";
    };
    test = {
      prefix = "test";
      body = ''
        def test_$1() -> None:
            assert $2$0
      '';
      desc = "pytest test function";
    };
    ty = {
      prefix = "ty";
      body = "$1: $2 = $0";
      desc = "Annotated assignment";
    };
    dbg = {
      prefix = "dbg";
      body = ''
        breakpoint()$0
      '';
      desc = "Breakpoint for pdb";
    };
  };
in {
  lsp.servers.basedpyright = {
    enable = true;
    package = pkgs.basedpyright;
    packages.prefix = [pythonEnv];
    config = {
      cmd = [
        "basedpyright-langserver"
        "--stdio"
      ];
      filetypes = ["python"];
      root_markers = [
        "pyproject.toml"
        ".git"
      ];
      settings.basedpyright.analysis = {
        typeCheckingMode = "recommended";
        autoSearchPaths = true;
        diagnosticMode = "workspace";
      };
    };
  };

  plugins.mini-snippets.settings.snippets = [
    (
      lib.nixvim.mkRaw ''
        function(context)
          if context.lang ~= "python" then
            return {}
          end
          return ${lib.nixvim.toLuaObject (builtins.attrValues pythonSnippets)}
        end
      ''
    )
  ];

  # `ruff_format` alone does not sort imports -- `ruff format` leaves an
  # unsorted block untouched. `ruff_organize_imports` is the separate conform
  # formatter that runs `ruff check --fix --select=I001`, so it has to be listed
  # explicitly. Order matters: isort runs first, then the formatter, so a block
  # that sorting reflowed still gets formatted in the same pass. `format_on_save`
  # lives in config/plugins/formatter.nix and picks this list up, so both run on
  # every save as well as on `<leader>cf`.
  plugins.conform-nvim.settings.formatters_by_ft.python = [
    "ruff_organize_imports"
    "ruff_format"
  ];

  plugins.lint.lintersByFt.python = ["ruff"];

  performance.combinePlugins.standalonePlugins = [neotestPython];

  # neotest itself is configured in config/plugins/neotest.nix; only the adapter
  # is language specific.
  plugins.neotest.adapters.python = {
    enable = true;
    package = neotestPython;
    settings = {
      runner = "pytest";
      args = [
        "-p"
        "no:cacheprovider"
      ];
      pytest_discover_instances = true;
    };
  };
}
