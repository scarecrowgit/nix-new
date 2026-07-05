{ hostVars, pkgs, ... }:

{
  environment.variables = {
    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = "24";
  };

  # slock screen locker (setuid wrapper).
  programs.slock.enable = true;

  desktop.vxwm = {
    enable = true;
    # picom compositor with the dots animated config — see modules/desktop/picom.nix.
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
      # Wallpaper.
      ${pkgs.feh}/bin/feh --bg-fill ${../../dotfiles/walls/wallpaper_black.jpg}

      # Notifications + external bar (lemonbar; replaces vxwm's internal bar).
      ${pkgs.dunst}/bin/dunst &
      vxwm-bar &
    '';
  };
}
