{
  description = "Ivant's NixOS machines: abyss (desktop) and surface (laptop)";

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

    # Cargo builds with a shared dependency-artifact derivation (packages/jcode-desktop, ashd)
    crane.url = "github:ipetkov/crane";

    # The desktop: the Rust shell, the niri fork, File Manager and Activity Monitor, and the
    # NixOS module that ties them together (options `ashd.*`, set in hosts/*/desktop.nix).
    # Refresh with `nix flake update ashd` after a merge there. To build against a local
    # checkout instead: --override-input ashd path:/path/to/ashd
    ashd = {
      url = "github:scarecrowgit/ashd";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
        crane.follows = "crane";
      };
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

      # The overlay the ashd module gives the hosts: the VM test needs its packages too.
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
        overlays = [ inputs.ashd.overlays.default ];
      };

      jcodePkg = pkgs.callPackage ./packages/jcode { };
      browserAgentBridgePkg = pkgs.callPackage ./packages/browser-agent-bridge { };
    in
    {
      packages.${system} = {
        octo-browser = pkgs.callPackage ./packages/octo-browser { };
        dolphin-anty = pkgs.callPackage ./packages/dolphin-anty { };
        adspower = pkgs.callPackage ./packages/adspower { };
        flclashx = pkgs.callPackage ./packages/flclashx { };
        learnharness = pkgs.callPackage ./packages/learnharness { };
        multica = pkgs.callPackage ./packages/multica { };
        antigravity-hub = pkgs.callPackage ./packages/antigravity-hub { };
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
          layout = import ./hosts/abyss/disk-layout.nix;
          inherit (import ./hosts/abyss/vars.nix) userName;
        };
      };

      nixosModules.base = import ./modules/base;

      checks.${system} = {
        # Who gets in at the login screen: greetd's PAM services, with and without the face.
        greeter-pam = import ./tests/greeter-pam.nix { inherit pkgs inputs; };
        # The shell's tests that read this repository: a glyph for every pinned app, the
        # colours of the Neovim config.
        ashd-setup = inputs.ashd.lib.setupCheck { inherit pkgs; setup = self; };
      };

      nixosConfigurations = lib.genAttrs hostNames mkHost;
    };
}
