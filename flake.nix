{
  description = "Minimal NixOS vxwm starter config";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = lib.genAttrs systems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          vxwm = pkgs.callPackage ./packages/vxwm { };
          default = pkgs.callPackage ./packages/vxwm { };
        });

      nixosModules.vxwm = import ./modules/vxwm.nix;
    };
}
