{ hostVars, ... }:

{
  imports = [
    ../../modules/base
    ../../modules/desktop/hyprland.nix
    ./hardware-configuration.nix
    ./packages.nix
    ./desktop.nix
  ];

  networking.hostName = hostVars.hostName;

  users.users.${hostVars.userName} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" ];
  };

  system.stateVersion = hostVars.stateVersion;
}
