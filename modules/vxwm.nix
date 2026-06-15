{ config, lib, pkgs, ... }:

let
  cfg = config.desktop.vxwm;
  vxwm = pkgs.callPackage ../packages/vxwm { };
in
{
  options.desktop.vxwm.enable = lib.mkEnableOption "vxwm startx session";

  config = lib.mkIf cfg.enable {
    services.xserver.enable = true;
    services.xserver.displayManager.startx.enable = true;

    environment.systemPackages = with pkgs; [
      alacritty
      dbus
      dmenu
      vxwm
      xorg.xinit
      xsetroot
    ];

    environment.etc."X11/xinit/xinitrc" = {
      mode = "0555";
      text = ''
        #!${pkgs.runtimeShell}
        ${pkgs.xsetroot}/bin/xsetroot -cursor_name left_ptr

        while true; do
          ${pkgs.xsetroot}/bin/xsetroot -name "$(date '+%Y-%m-%d %H:%M')"
          sleep 30
        done &

        exec ${pkgs.dbus}/bin/dbus-run-session ${vxwm}/bin/vxwm
      '';
    };
  };
}
