{ hostVars, pkgs, ... }:

let
  wallpaper = pkgs.runCommand "catppuccin-mocha-wallpaper.png" {
    nativeBuildInputs = [ pkgs.imagemagick ];
  } ''
    convert -size 3840x2160 xc:'#1e1e2e' "$out"
  '';
in

{
  environment.variables = {
    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = "24";
    GTK_THEME = "Adwaita:dark";
  };

  home-manager.sharedModules = [
    (_: {
      gtk = {
        enable = true;
        gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
        gtk4.extraConfig.gtk-application-prefer-dark-theme = 1;
      };
    })
  ];

  programs.slock.enable = true;

  services.libinput.enable = true;
  services.libinput.mouse.accelSpeed = "-0.05";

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
    xkb.layout = builtins.concatStringsSep "," hostVars.kbdLayouts;
    xkb.variant = hostVars.xkbVariant;
    xkb.options = hostVars.xkbOptions;
    extraSessionCommands = ''
      ${pkgs.feh}/bin/feh --bg-fill ${wallpaper}
      ${pkgs.dunst}/bin/dunst &
      ${pkgs.blueman}/bin/blueman-applet &
    '';
  };
}
