{ hostVars, pkgs, ... }:

{
  desktop.vxwm = {
    enable = true;
    compositorPackage = pkgs.callPackage ../../packages/vcompmgr { };
    videoDrivers = hostVars.videoDrivers;
    xkb.layout = hostVars.xkbLayout;
    xkb.variant = hostVars.xkbVariant;
    extraSessionCommands = ''
      while true; do
        ${pkgs.xsetroot}/bin/xsetroot -name "$(date '+%Y-%m-%d %H:%M')"
        sleep 30
      done &
    '';
  };
}
