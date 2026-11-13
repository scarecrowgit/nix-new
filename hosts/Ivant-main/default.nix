{ hostVars, inputs, pkgs, lib, ... }:

{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.lanzaboote.nixosModules.lanzaboote
    inputs.claude-desktop.nixosModules.default
    ../../modules/base
    ../../modules/base/openvpn
    ../../modules/base/docker
    ../../modules/desktop/niri-inir.nix
    ../../modules/desktop/kitty.nix
    ../../modules/desktop/zen-twilight
    ../../modules/desktop/neovim
    ../../modules/desktop/yazi.nix
    ../../modules/desktop/thunar.nix
    ../../modules/desktop/flclashx.nix
    ./hardware-configuration.nix
    ./boot.nix
    ./packages.nix
    ./desktop.nix
    ./storage.nix
  ];

  # Bump Discord past the stale version pinned in nixpkgs (see overlays/discord.nix)
  nixpkgs.overlays = [
    (import ../../overlays/discord.nix)
  ];

  networking.hostName = hostVars.hostName;

  # The LAN router advertises itself as an IPv6 gateway but hands out no prefix,
  # so the RA default route is a black hole: v6 connects hang until they time out.
  # Node-based apps (AdsPower's backend) try v6 first and never fall back in time.
  networking.dhcpcd.extraConfig = "noipv6rs";

  systemd.services.resolvconf.serviceConfig = {
    ExecStartPre = "-${pkgs.coreutils}/bin/rm -f /run/avahi-daemon/pid";
  };

  programs.claude-desktop.enable = true;
  # Upstream flake lags Anthropic's apt repo; bump the .deb here until it catches up.
  # Latest: curl -s https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages
  programs.claude-desktop.package =
    inputs.claude-desktop.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop.overrideAttrs (old: rec {
      version = "5.1231.2";
      src = pkgs.fetchurl {
        url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_amd64.deb";
        sha256 = "eb4d16c9aff0a696366d88728f74fa55136be7cfde3c1fe35af4062b45955b6f";
      };
      # 4.x native binding links libpipewire (not in the flake's 2.x dep list)
      buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.pipewire ];
    });

  hardware.graphics.enable = true;
  hardware.bluetooth.enable = true;
  programs.dconf.enable = true;

  users.users.${hostVars.userName} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "video" "input" "bluetooth" ];
    shell = pkgs.zsh;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.${hostVars.userName} = {
      home.stateVersion = hostVars.stateVersion;
    };
  };

  system.stateVersion = hostVars.stateVersion;

  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = true;
  };

  # Ship terminfo for kitty, alacritty, foot and others so SSH sessions from those terminals work.
  environment.enableAllTerminfo = true;

  # Keep the box reachable over SSH: never suspend or hibernate
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };
  services.logind.settings.Login.HandlePowerKey = "poweroff";

  services.tailscale = lib.mkIf (hostVars.tailscale or false) {
    enable = true;
    extraUpFlags = [ "--ssh" ];
    openFirewall = true;
  };

  networking.firewall = lib.mkIf (hostVars.tailscale or false) {
    trustedInterfaces = [ "tailscale0" ];
    allowedUDPPorts = [ 41641 ];
  };
}
