{
  description = "Mini Python project for testing the Nixvim python profile";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    nixvim = {
      url = "path:../../nixvim";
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
    langs = ["python"];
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
