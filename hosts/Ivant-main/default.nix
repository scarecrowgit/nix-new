{ hostVars, inputs, pkgs, lib, ... }:

{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    ../../modules/base
    ../../modules/base/openvpn
    ../../modules/desktop/vxwm.nix
    ../../modules/desktop/picom.nix
    ../../modules/desktop/lemonbar.nix
    ../../modules/desktop/rofi.nix
    ../../modules/desktop/dunst.nix
    ../../modules/desktop/kitty.nix
    ../../modules/desktop/zen-twilight
    ../../modules/desktop/neovim
    ../../modules/desktop/yazi.nix
    ./hardware-configuration.nix
    ./boot.nix
    ./packages.nix
    ./desktop.nix
  ];

  networking.hostName = hostVars.hostName;

  systemd.services.resolvconf.serviceConfig = {
    ExecStartPre = "-${pkgs.coreutils}/bin/rm -f /run/avahi-daemon/pid";
  };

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

  # Keep the box reachable over SSH: never suspend or hibernate
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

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
