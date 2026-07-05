{ hostVars, pkgs, ... }:

{
  imports = [
    ../../modules/base
    ../../modules/desktop/vxwm.nix
    ../../modules/desktop/picom.nix
    ../../modules/desktop/lemonbar.nix
    ../../modules/desktop/rofi.nix
    ../../modules/desktop/dunst.nix
    ../../modules/programs/kitty.nix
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
}
