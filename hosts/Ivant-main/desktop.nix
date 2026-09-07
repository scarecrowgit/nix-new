{ hostVars, pkgs, ... }:

let
  wallpaper = pkgs.runCommand "monochrome-wallpaper.png" {
    nativeBuildInputs = [ pkgs.imagemagick ];
  } ''
    magick -size 3840x2160 xc:'#c9b890' "$out"
  '';
in

{
  environment.variables = {
    GTK_THEME = "Yaru-dark";
  };

  home-manager.sharedModules = [
    ({ pkgs, config, ... }: {
      gtk = {
        enable = true;
        theme = {
          name = "Yaru-dark";
          package = pkgs.yaru-theme;
        };
        iconTheme = {
          name = "Yaru-dark";
          package = pkgs.yaru-theme;
        };
        gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
        gtk4.extraConfig.gtk-application-prefer-dark-theme = 1;
        # Yaru ships gtk-4.0 styles; keep theming gtk4 apps (silences the 26.05 default-change warning)
        gtk4.theme = config.gtk.theme;
      };

      home.pointerCursor = {
        package = pkgs.bibata-cursors;
        name = "Bibata-Modern-Ice";
        size = 24;
        x11.enable = true;
        gtk.enable = true;
      };
    })
  ];

  programs.slock.enable = true;

  services.libinput.enable = true;
  services.libinput.mouse = {
    accelProfile = "flat";
    accelSpeed = "0";
    naturalScrolling = true;
  };

  desktop.vxwm = {
    enable = true;
    compositorPackage = pkgs.picom;
    extraPackages = [
      (pkgs.callPackage ../../packages/keybinds-help { })
      (pkgs.callPackage ../../packages/st { })
      (pkgs.callPackage ../../packages/launcher { })
      (pkgs.callPackage ../../packages/clipmanager { })
      pkgs.feh
      pkgs.bibata-cursors
    ];
    videoDrivers = hostVars.videoDrivers;
    xkb.layout = builtins.concatStringsSep "," hostVars.kbdLayouts;
    xkb.variant = hostVars.xkbVariant;
    xkb.options = hostVars.xkbOptions;
    extraSessionCommands = ''
      ${pkgs.xrandr}/bin/xrandr --output DisplayPort-4 --mode 1920x1080 --rate 180
      ${pkgs.xset}/bin/xset s off -dpms
      ${pkgs.feh}/bin/feh --bg-fill ${wallpaper}
      ${pkgs.dunst}/bin/dunst &
      ${pkgs.blueman}/bin/blueman-applet &
      ${pkgs.haskellPackages.greenclip}/bin/greenclip daemon &
    '';
  };
}
