{ config, lib, pkgs, ... }:

let
  cfg = config.desktop.vxwm;
  vcompmgr = pkgs.callPackage ../packages/vcompmgr { };
  vxwm = pkgs.callPackage ../packages/vxwm { };
in
{
  options.desktop.vxwm.enable = lib.mkEnableOption "vxwm startx session";

  config = lib.mkIf cfg.enable {
    services.xserver.enable = true;
    services.xserver.displayManager.startx.enable = true;
    services.xserver.xkb.layout = lib.mkDefault "us";
    services.xserver.xkb.variant = lib.mkDefault "";

    environment.systemPackages = with pkgs; [
      alacritty
      dbus
      dmenu
      vcompmgr
      vxwm
      xterm
      xinit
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
  };
}
