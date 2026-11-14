{
  description = "Ivant's NixOS flake: niri fork + rice shell";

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
    # Official Claude Desktop Linux beta (.deb), repackaged for Nix
    claude-desktop = {
      url = "github:poeck/claude-desktop-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Cargo builds with a shared dependency-artifact derivation (packages/rice)
    crane.url = "github:ipetkov/crane";

    # The niri fork (exports packages.<system>.niri). Branch `rice` currently equals
    # upstream main (v26.04+). TODO: becomes a GitHub fork URL
    # (github:<user>/niri/rice) once the fork is published; refresh the lock with
    # `nix flake update niri` after every commit on the branch.
    niri = {
      url = "git+file:///mnt/storage/projects/rice/rice-design/niri?ref=rice";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # GPUI file manager; a plain git checkout, built by packages/fm
    fm-src = {
      url = "git+file:///mnt/storage/projects/rice/ash-fm/fm-handoff/fm";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, ... }@inputs:
    let
      lib = nixpkgs.lib;
      system = "x86_64-linux";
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

      # Same overlay set the hosts use, so `nix build .#fm` and the system agree.
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
        overlays = [ (import ./overlays/rice.nix inputs) ];
      };

      hasRiceLock = builtins.pathExists ./rice/Cargo.lock;
    in
    {
      packages.${system} = {
        niri = inputs.niri.packages.${system}.niri;
        fm = pkgs.fm;
        octo-browser = pkgs.callPackage ./packages/octo-browser { };
        dolphin-anty = pkgs.callPackage ./packages/dolphin-anty { };
        adspower = pkgs.callPackage ./packages/adspower { };
        flclashx = pkgs.callPackage ./packages/flclashx { };
        learnharness = pkgs.callPackage ./packages/learnharness { };
        multica = pkgs.callPackage ./packages/multica { };
      }
      # The workspace lands in ./rice from another agent; until it has a lockfile
      # there is nothing to build and the attribute stays out of the flake.
      // lib.optionalAttrs hasRiceLock { rice = pkgs.rice; };

      devShells.${system} = lib.optionalAttrs (builtins.pathExists ./rice/shell.nix) {
        default = import ./rice/shell.nix { inherit pkgs; };
      };

      nixosModules.base = import ./modules/base;

      checks.${system} = {
        vm = import ./tests/vm.nix { inherit pkgs inputs; };
        # The graphical greeter path; cannot pass without GPU acceleration (see tests/vm.nix).
        vm-greeter = import ./tests/vm.nix { inherit pkgs inputs; greeterKind = "rice"; };
      };

      nixosConfigurations = lib.genAttrs hostNames mkHost;
    };
}
