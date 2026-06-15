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
          vcompmgr = pkgs.callPackage ./packages/vcompmgr { };
          vxwm = pkgs.callPackage ./packages/vxwm { };
          default = pkgs.callPackage ./packages/vxwm { };
          generate-hardware-config = pkgs.writeShellApplication {
            name = "generate-hardware-config";
            runtimeInputs = [ pkgs.nixos-install-tools pkgs.coreutils ];
            text = ''
              host_dir="''${1:-hosts/nixos}"

              mkdir -p "$host_dir"
              nixos-generate-config --show-hardware-config > "$host_dir/hardware-configuration.nix"

              printf 'Wrote %s\n' "$host_dir/hardware-configuration.nix"
            '';
          };
        });

      apps = forAllSystems (system: {
        generate-hardware-config = {
          type = "app";
          program = "${self.packages.${system}.generate-hardware-config}/bin/generate-hardware-config";
        };
        default = self.apps.${system}.generate-hardware-config;
      });

      nixosModules.vxwm = import ./modules/vxwm.nix;

      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inputs = { inherit self nixpkgs; }; };
        modules = [
          ./hosts/nixos/configuration.nix
        ];
      };
    };
}
