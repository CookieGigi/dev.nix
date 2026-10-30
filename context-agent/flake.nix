{
  description = "Agent with interface with user is a file";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    nixvim = {
      url = "path:../nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    nixpkgs,
    nixvim,
    ...
  }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    # The languages this project needs. One list feeds both the nvim profile
    # and the devShell tools, so the two cannot name different overlays.
    langs = [
      "python"
    ];
    nixvimFor = nixvim.lib.forSystem system;
  in {
    packages.${system}.default = nixvimFor.mkNvim langs;

    devShells.${system}.default = pkgs.mkShell {
      packages =
        [
          (nixvimFor.mkNvim langs)
          pkgs.uv
        ]
        ++ (nixvimFor.toolsFor langs);

      # Put the uv-managed venv first on PATH so that neotest runs the project
      # interpreter with all project dependencies installed, rather than the
      # minimal nixpkgs python that only has pytest. The venv may live directly
      # in $PWD or one level below when the python package is kept in a
      # subdirectory of the flake root.
      shellHook = ''
        for venv in "$PWD/.venv/bin" "$PWD"/*/.venv/bin; do
          if [ -d "$venv" ]; then
            export PATH="$venv:$PATH"
            break
          fi
        done
      '';
    };
  };
}
