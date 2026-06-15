{ lib, pkgs, ... }:

let
  vcompmgr = pkgs.callPackage ../../packages/vcompmgr { };
  vxwm = pkgs.callPackage ../../packages/vxwm { };
in
{
  imports = [
    ./hardware-configuration.nix
  ];

  networking.hostName = "nixos";
  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  services.xserver.enable = true;
  services.xserver.displayManager.startx.enable = true;
  services.xserver.videoDrivers = [ "amdgpu" ];
  services.xserver.xkb.layout = "us";
  services.xserver.xkb.variant = "";
  services.displayManager.sddm.enable = lib.mkForce false;

  # Boot to a text console so startx launches a clean X11 session.
  systemd.defaultUnit = lib.mkForce "multi-user.target";

  users.users.vxwwx = {
    isNormalUser = true;
    extraGroups = [ "wheel" "video" "input" ];
  };

  environment.systemPackages = with pkgs; [
    alacritty
    dbus
    dmenu
    firefox
    git
    kitty
    opencode
    vcompmgr
    vim
    vxwm
    xinit
    xterm
    xsetroot
  ];

  environment.etc."X11/xinit/xinitrc" = {
    mode = "0555";
    text = ''
      #!${pkgs.runtimeShell}
      ${pkgs.xsetroot}/bin/xsetroot -cursor_name left_ptr
      ${vcompmgr}/bin/vcompmgr -c -f -D 5 -m 0.1 -M 3 -u 220 -b 0.22,1.0,0.36,1.0 &

      while true; do
        ${pkgs.xsetroot}/bin/xsetroot -name "$(date '+%Y-%m-%d %H:%M')"
        sleep 30
      done &

      exec ${pkgs.dbus}/bin/dbus-run-session ${vxwm}/bin/vxwm
    '';
  };

  system.stateVersion = "25.05";
}
