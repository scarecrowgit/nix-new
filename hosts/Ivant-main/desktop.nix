{ hostVars, pkgs, ... }:

{
  environment.variables = {
    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = "24";
  };

  programs.slock.enable = true;

  desktop.vxwm = {
    enable = true;
    compositorPackage = pkgs.picom;
    extraPackages = [
      (pkgs.callPackage ../../packages/keybinds-help { })
      (pkgs.callPackage ../../packages/st { })
      pkgs.feh
      pkgs.bibata-cursors
    ];
    videoDrivers = hostVars.videoDrivers;
    xkb.layout = hostVars.xkbLayout;
    xkb.variant = hostVars.xkbVariant;
    extraSessionCommands = ''
      ${pkgs.feh}/bin/feh --bg-fill ${./assets/wallpaper/wallpaper_black.jpg}
      ${pkgs.dunst}/bin/dunst &
      vxwm-bar &
    '';
  };
}
