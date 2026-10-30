{
  description = "Agent from scratch";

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
      "typescript"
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
    };
  };
}
