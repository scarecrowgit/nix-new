{
  description = "Ivant's NixOS flake: niri fork + ashd shell";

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
    # The surface host only: linux-surface kernel, iptsd, thermald, Intel CPU/GPU profiles.
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The surface host only: declarative LUKS + btrfs partitioning, used by nixos-anywhere.
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The surface host only: face unlock on trial next to Howdy (hosts/surface/face.nix).
    # A release tag; `follows` builds it against our nixpkgs, so its OpenCV, GStreamer and
    # ONNX Runtime are the ones the system already has (and its own binary cache is unused).
    gaze = {
      url = "github:GunduLabs/gaze/v0.6.2";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Official Claude Desktop Linux beta (.deb), repackaged for Nix
    claude-desktop = {
      url = "github:poeck/claude-desktop-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Cargo builds with a shared dependency-artifact derivation (packages/ashd)
    crane.url = "github:ipetkov/crane";

    # The niri fork (exports packages.<system>.niri): canvas mode, hidden workspaces,
    # title strips, view IPC — see ASHD-FORK.md there. Refresh the lock with
    # `nix flake update niri` after every commit on its `ashd` branch. To build
    # against a local checkout instead: --override-input niri git+file:///path/to/niri
    niri = {
      url = "github:scarecrowgit/niri/ashd";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # GPUI file manager (ashd-fm), built by packages/fm
    fm-src = {
      url = "github:scarecrowgit/ashd-fm";
      flake = false;
    };

    # GPUI activity monitor (ashd-am), built by packages/am. Refresh with
    # `nix flake update am-src` after pushing.
    am-src = {
      url = "github:scarecrowgit/ashd-am";
      flake = false;
    };

    # Relax (packages/relax): Rust JIT from makepad, used to run and test ashd crates
    # without a local cargo build. Refresh with `nix flake update relax-src`.
    relax-src = {
      url = "github:makepad/relax";
      flake = false;
    };

    # RunPod CLI (`runpod`), built by packages/runpod-cli from the local clone, whose origin
    # is github.com/trafficstarleads/runpod-cli (private); refresh with
    # `nix flake update runpod-cli-src` after pulling/committing there.
    # Kept as git+file: a private git+ssh input would need GitHub SSH access during
    # `sudo nixos-rebuild`; switch to url = "git+ssh://git@github.com/trafficstarleads/runpod-cli"
    # if that works for you.
    runpod-cli-src = {
      url = "git+file:///mnt/storage/worktrees/runpod-cli/runpod-cli?ref=main";
      flake = false;
    };

    # Jcode Desktop (built from source by packages/jcode-desktop; upstream binary
    # releases lag main). Needs the matching `jcode-src` checkout as a sibling
    # directory for its `../../../jcode/crates/*` path dependencies.
    jcode-desktop-src = {
      url = "github:1jehuang/jcode-desktop";
      flake = false;
    };
    jcode-src = {
      url = "github:1jehuang/jcode";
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
        overlays = [ (import ./overlays/ashd.nix inputs) ];
      };

      hasAshdLock = builtins.pathExists ./ashd/Cargo.lock;
      jcodePkg = pkgs.callPackage ./packages/jcode { };
      browserAgentBridgePkg = pkgs.callPackage ./packages/browser-agent-bridge { };
    in
    {
      packages.${system} = {
        niri = inputs.niri.packages.${system}.niri;
        fm = pkgs.fm;
        am = pkgs.am;
        ashd-cursors = pkgs.ashd-cursors;
        octo-browser = pkgs.callPackage ./packages/octo-browser { };
        dolphin-anty = pkgs.callPackage ./packages/dolphin-anty { };
        adspower = pkgs.callPackage ./packages/adspower { };
        flclashx = pkgs.callPackage ./packages/flclashx { };
        learnharness = pkgs.callPackage ./packages/learnharness { };
        multica = pkgs.callPackage ./packages/multica { };
        jcode = jcodePkg;
        jcode-desktop = pkgs.callPackage ./packages/jcode-desktop {
          craneLib = inputs.crane.mkLib pkgs;
          src = inputs.jcode-desktop-src;
          jcodeSrc = inputs.jcode-src;
          jcode = jcodePkg;
        };
        browser-agent-bridge = browserAgentBridgePkg;
        browser-agent-bridge-mcp = pkgs.callPackage ./packages/browser-agent-bridge-mcp {
          browser-agent-bridge = browserAgentBridgePkg;
        };
        meetrec = pkgs.callPackage ./packages/meetrec { };
        cisco-packet-tracer = pkgs.callPackage ./packages/cisco-packet-tracer { };
        packet-tracer-mcp = pkgs.callPackage ./packages/packet-tracer-mcp { };
        runpod-cli = pkgs.callPackage ./packages/runpod-cli { src = inputs.runpod-cli-src; };
        relax = pkgs.callPackage ./packages/relax { src = inputs.relax-src; };
        # Run before the first `nixos-rebuild boot` of the disk layout (see its runbook).
        disk-migrate = pkgs.callPackage ./packages/disk-migrate {
          layout = import ./hosts/Ivant-main/disk-layout.nix;
          inherit (import ./hosts/Ivant-main/vars.nix) userName;
        };
      }
      # The workspace lands in ./ashd from another agent; until it has a lockfile
      # there is nothing to build and the attribute stays out of the flake.
      // lib.optionalAttrs hasAshdLock { ashd = pkgs.ashd; };

      devShells.${system} = lib.optionalAttrs (builtins.pathExists ./ashd/shell.nix) {
        default = import ./ashd/shell.nix { inherit pkgs; };
      };

      nixosModules.base = import ./modules/base;

      checks.${system} = {
        vm = import ./tests/vm.nix { inherit pkgs inputs; };
        # The graphical greeter path; cannot pass without GPU acceleration (see tests/vm.nix).
        vm-greeter = import ./tests/vm.nix { inherit pkgs inputs; greeterKind = "ashd"; };
        # Who gets in at the login screen: greetd's PAM services, with and without the face.
        greeter-pam = import ./tests/greeter-pam.nix { inherit pkgs inputs; };
        # The drawn greeter on that stack: every theme, a wrong and a right password, log out.
        vm-login = import ./tests/vm-login.nix { inherit pkgs inputs; };
      };

      nixosConfigurations = lib.genAttrs hostNames mkHost;
    };
}
