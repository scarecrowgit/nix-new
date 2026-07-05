{ hostVars, pkgs, lib, ... }:

{
  imports = [
    ../../modules/base
    ../../modules/desktop/vxwm.nix
    ../../modules/desktop/picom.nix
    ../../modules/desktop/lemonbar.nix
    ../../modules/desktop/rofi.nix
    ../../modules/desktop/dunst.nix
    ../../modules/desktop/kitty.nix
    ./hardware-configuration.nix
    ./packages.nix
    ./desktop.nix
    ./features
  ];

  networking.hostName = hostVars.hostName;

  users.users.${hostVars.userName} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "video" "input" ];
    shell = pkgs.zsh;
  };

  system.stateVersion = hostVars.stateVersion;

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
