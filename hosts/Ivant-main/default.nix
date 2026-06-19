{ hostVars, ... }:

{
  imports = [
    ../../modules/base
    ../../modules/desktop/vxwm.nix
    ./hardware-configuration.nix
    ./packages.nix
    ./desktop.nix
    ./features
  ];

  networking.hostName = hostVars.hostName;

  users.users.${hostVars.userName} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "video" "input" ];
  };

  system.stateVersion = hostVars.stateVersion;
}
