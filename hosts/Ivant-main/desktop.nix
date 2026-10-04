{ hostVars, pkgs, ... }:

{
  home-manager.sharedModules = [
    ({ pkgs, ... }: {
      home.pointerCursor = {
        package = pkgs.bibata-cursors;
        name = "Bibata-Modern-Ice";
        size = 24;
        x11.enable = false;
        gtk.enable = false;
      };

      # xdg-desktop-portal-gtk's Settings backend reports color-scheme from
      # this GSettings key, not from the gtk3/gtk4 ini files above. Without
      # it, portal-aware apps (Zen/Firefox included) ask the portal, get
      # "no preference" (0) despite gtk-application-prefer-dark-theme=1,
      # and end up with inconsistent light/dark colors — e.g. Zen's
      # adaptive "System theme — auto" resolving to broken/undefined
      # accent colors because it's getting conflicting dark signals from
      # GTK vs. the portal. This is the non-GNOME-session gap that setting
      # covers on a real GNOME desktop automatically.
      dconf.settings."org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
      };
    })
  ];

  desktop.niri = {
    enable = true;
    greeter.enable = true;
    # iNiR's default appearance.iconTheme; without it dock icons fall back to
    # hicolor, which lacks "image-missing", so misses render as checkerboards
    extraPackages = [ pkgs.whitesur-icon-theme ];
    xkb.layout = builtins.concatStringsSep "," hostVars.kbdLayouts;
    xkb.variant = hostVars.xkbVariant;
    xkb.options = hostVars.xkbOptions;
    mouse = {
      accelProfile = "flat";
      accelSpeed = 0.0;
      naturalScroll = true;
    };
    focusFollowsMouse.enable = true;
    # niri's power-key handler requests suspend, which is masked on this host
    # (see default.nix), so the button did nothing. Let logind power off instead.
    disablePowerKeyHandling = true;
    shellSettings = {
      appearance.theme = "material-black";
    };
    outputs = {
      connectors = [ "DP-1" "DP-2" "DP-3" "DP-4" "HDMI-A-1" "HDMI-A-2" ];
      mode = "1920x1080";
    };
  };
}
