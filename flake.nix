{
  description = "Minimal NixOS vxwm starter config";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
    betterfox = {
      url = "github:yokoffing/Betterfox";
      flake = false;
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    inir = {
      url = "github:snowarch/iNiR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Official Claude Desktop Linux beta (.deb), repackaged for Nix
    claude-desktop = {
      url = "github:poeck/claude-desktop-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, ... }@inputs:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = lib.genAttrs systems;
      hostNames = lib.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts));
      mkHost = name:
        let
          hostPath = ./hosts + "/${name}";
          hostVars = import (hostPath + "/vars.nix");
        in
        nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs hostVars;
          };
          modules = [ hostPath ];
        };
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
        in
        rec {
          vcompmgr = pkgs.callPackage ./packages/vcompmgr { };
          vxwm = pkgs.callPackage ./packages/vxwm { };
          default = vxwm;
          octo-browser = pkgs.callPackage ./packages/octo-browser { };
          dolphin-anty = pkgs.callPackage ./packages/dolphin-anty { };
          adspower = pkgs.callPackage ./packages/adspower { };
          flclashx = pkgs.callPackage ./packages/flclashx { };
          learnharness = pkgs.callPackage ./packages/learnharness { };
          multica = pkgs.callPackage ./packages/multica { };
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

      nixosModules = {
        base = import ./modules/base;
        vxwm = import ./modules/desktop/vxwm.nix;
        hyprland = import ./modules/desktop/hyprland.nix;
      };

      nixosConfigurations = lib.genAttrs hostNames mkHost;
    };
}
