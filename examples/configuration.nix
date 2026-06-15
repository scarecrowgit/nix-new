{ inputs, pkgs, ... }:

{
  imports = [
    inputs.self.nixosModules.vxwm
    ./hardware-configuration.nix
  ];

  networking.hostName = "nixos";
  time.timeZone = "UTC";

  i18n.defaultLocale = "en_US.UTF-8";

  users.users.vxwwx = {
    isNormalUser = true;
    extraGroups = [ "wheel" "video" "input" ];
    packages = with pkgs; [ ];
  };

  desktop.vxwm.enable = true;

  environment.systemPackages = with pkgs; [
    firefox
  ];

  system.stateVersion = "25.05";
}
