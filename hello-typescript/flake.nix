{
  description = "Mini TypeScript project for testing the Nixvim typescript profile";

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
    langs = ["typescript"];
    nixvimFor = nixvim.lib.forSystem system;
  in {
    packages.${system}.default = nixvimFor.mkNvim langs;

    devShells.${system}.default = pkgs.mkShell {
      packages =
        [
          (nixvimFor.mkNvim langs)
        ]
        ++ (nixvimFor.toolsFor langs);
    };
  };
}
