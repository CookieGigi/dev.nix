{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {
    nixvim,
    flake-parts,
    ...
  }: let
    # Registry 1: language name -> the module that wires that language up.
    # Nothing imports `languages/` automatically, so an overlay missing from
    # here is dead code that still type-checks.
    languages = {
      nix = ./languages/nix.nix;
      python = ./languages/python.nix;
      typescript = ./languages/typescript.nix;
    };

    # Registry 2: language name -> what that language needs on PATH outside
    # the editor. `toolsFor` hands this straight to a consumer's devShell, so
    # each entry has to agree with its overlay's own reasoning:
    #
    #   python      neotest execs `pytest` through the interpreter on PATH, so
    #               a Python env has to be there; ruff and basedpyright are
    #               there for the terminal.
    #   typescript  eslint has to come from the project's node_modules --
    #               nixpkgs' bundled install is read-only, so the daemon dies
    #               with EROFS -- but the `node` that runs it must be on PATH,
    #               hence nodejs. prettier is here for the terminal only;
    #               inside nvim, conform finds it through the overlay's
    #               `packages.prefix`, and a project-local
    #               `node_modules/.bin` wins over both.
    #   nix         nil ships inside the nixvim wrapper, nothing to add.
    #
    # These come from *this* flake's nixpkgs rather than the consumer's, so a
    # profile and its tools always come from one nixpkgs. Consumers already
    # pin it with `inputs.nixpkgs.follows`.
    languageToolsFor = system: let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    in {
      nix = [];
      python = [
        (pkgs.python3.withPackages (ps: [ps.pytest]))
        pkgs.ruff
        pkgs.basedpyright
      ];
      typescript = [
        pkgs.nodejs_24
        pkgs.prettier
      ];
    };

    # Deliberately *not* named `toolsFor`: a Nix attrset is recursive, so the
    # attribute of that name below would call itself. The parentheses matter for
    # the same reason: `languageToolsFor system.${lang}` would pass "python" as
    # the *system* -- and because `pkgs` inside `languageToolsFor` is a lazy
    # `let`, that wrong lookup never throws, it just hands concatMap the whole
    # registry and fails as "expected a list but found a set".
    toolsForSystem = system: langs: builtins.concatMap (lang: (languageToolsFor system).${lang}) langs;

    # One nvim package built from a list of languages. `nix` is always
    # included: nil formats the .nix files a project edits, and leaving it out
    # is a silent regression rather than an error.
    mkNvimFor = system: langs:
      (nixvim.lib.evalNixvim {
        inherit system;
        # config/default.nix reads `inputs.nixpkgs`, so this cannot be
        # dropped. It closes over *this* flake's inputs, which is what makes
        # a profile build against the nixpkgs nixvim pins rather than
        # whatever the consumer happens to have.
        extraSpecialArgs = {inherit inputs;};
        modules = [./config languages.nix] ++ builtins.map (lang: languages.${lang}) langs;
      }).config.build.package;

    # The composable surface, for project flakes that need several languages
    # at once. `forSystem` takes the system because flake-parts rejects any
    # option it does not know inside `perSystem`, so a `lib` that closes over
    # `system` cannot live there.
    forSystem = system: {
      mkNvim = langs: mkNvimFor system langs;
      toolsFor = langs: toolsForSystem system langs;
      languageTools = languageToolsFor system;
    };
  in
    flake-parts.lib.mkFlake {inherit inputs;} {
      systems = ["x86_64-linux"];

      perSystem = {
        system,
        pkgs,
        ...
      }: let
        nixvimFor = forSystem system;

        # Both are derived from the two registries, so a language can never
        # have a package but no devShell, or a tool list naming a different set
        # of overlays than the profile.
        # `lang: _: mkNvim [lang]`, both parameters: mapAttrs applies its
        # function to the name *and* the value, so a one-parameter lambda gets
        # its own result called as a function.
        languagePackages = builtins.mapAttrs (lang: _: nixvimFor.mkNvim [lang]) languages;
        languageShells =
          builtins.mapAttrs (
            lang: _:
              pkgs.mkShell {
                name = "nvim-${lang}";
                packages =
                  [
                    languagePackages.${lang}
                  ]
                  ++ (nixvimFor.toolsFor [lang]);
              }
          )
          languages;
      in {
        packages =
          languagePackages
          // {
            # No language overlay at all, for isolating what `config/` alone does.
            base = nixvimFor.mkNvim [];
            default = languagePackages.nix;
          };

        devShells =
          languageShells
          // {
            default = languageShells.nix;
          };

        formatter = pkgs.alejandra;
      };
    }
    # Merged in *outside* mkFlake on purpose. flake-parts rejects any option it
    # does not know -- both here and inside `perSystem` -- so a `lib` that
    # closes over `system` has to be attached after its check has run.
    // {
      lib = {
        inherit languages forSystem;
      };
    };
}
