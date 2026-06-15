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
    services.xserver.xkb.layout = lib.mkDefault "us";
    services.xserver.xkb.variant = lib.mkDefault "";

    environment.systemPackages = with pkgs; [
      alacritty
      dbus
      dmenu
      picom
      vxwm
      xterm
      xinit
      xsetroot
    ];

    environment.etc."xdg/picom.conf".text = ''
      backend = "glx";
      vsync = true;

      shadow = true;
      fading = true;
      fade-in-step = 0.04;
      fade-out-step = 0.04;
      fade-delta = 5;

      inactive-opacity = 0.95;
      active-opacity = 1.0;
    '';

    environment.etc."X11/xinit/xinitrc" = {
      mode = "0555";
      text = ''
        #!${pkgs.runtimeShell}
        ${pkgs.xsetroot}/bin/xsetroot -cursor_name left_ptr
        ${pkgs.picom}/bin/picom --config /etc/xdg/picom.conf &

        while true; do
          ${pkgs.xsetroot}/bin/xsetroot -name "$(date '+%Y-%m-%d %H:%M')"
          sleep 30
        done &

        exec ${pkgs.dbus}/bin/dbus-run-session ${vxwm}/bin/vxwm
      '';
    };
  };
}
