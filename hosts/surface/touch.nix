# Touchscreen gestures. The niri fork turns a touch into a click and Mod+touch-drag into a window
# move, and has gestures only for the touchpad; multi-finger swipes on the screen come from
# lisgd, which reads the touchscreen through libinput and runs a command per gesture.
#
# lisgd only listens (it does not grab the device), so the touches also reach the window under
# them: multi-finger swipes and swipes from an edge are used, which apps rarely act on. No pinch:
# lisgd has swipes only (the touchpad pinch zooms a canvas, as on the desktop).
#
# Tuning: `systemctl --user stop lisgd`, then run the ExecStart line by hand with `-v` to see
# what it recognises; -t is the swipe distance in screen pixels.
{ config, hostVars, lib, pkgs, ... }:

let
  niri = "${config.ashd.niriPackage}/bin/niri msg action";
  ashd = "${config.ashd.package}/bin/ashd";

  # fingers, direction, edge (* any, N none, L R T B), distance (* any, S M L), command.
  # Directions: LR = left to right, RL, DU = upwards, UD.
  gestures = [
    "3,RL,*,*,R,${niri} focus-column-right"
    "3,LR,*,*,R,${niri} focus-column-left"
    "3,DU,*,*,R,${niri} focus-workspace-down"
    "3,UD,*,*,R,${niri} focus-workspace-up"
    # Resize the focused window: four fingers, 10% of the screen per swipe. Sideways sets the
    # width (of its column in a strip), up and down the height.
    "4,LR,*,*,R,${niri} set-window-width +10%"
    "4,RL,*,*,R,${niri} set-window-width -10%"
    "4,UD,*,*,R,${niri} set-window-height +10%"
    "4,DU,*,*,R,${niri} set-window-height -10%"
    "1,LR,L,*,R,${ashd} overview"
    "1,DU,B,*,R,${ashd} launcher"
    "1,RL,R,*,R,${ashd} notifications"
    "1,UD,T,*,R,${ashd} quick-settings"
  ];
in
{
  # The touchscreen is iptsd's virtual device (the real one only feeds iptsd); it has no
  # by-id/by-path link and its event number can change, so give it a fixed name.
  services.udev.extraRules = ''
    SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="IPTSD Virtual Touchscreen*", SYMLINK+="input/touchscreen"
  '';

  # Reading /dev/input/event* needs the `input` group (default.nix adds it).
  systemd.user.services.lisgd = {
    description = "Touchscreen gestures (lisgd)";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "niri.service" "graphical-session.target" ];
    # The commands need NIRI_SOCKET and WAYLAND_DISPLAY from the user manager's environment,
    # imported by the niri session before graphical-session.target (as for ashd-shell).
    enableDefaultPath = false;
    serviceConfig = {
      ExecStart = lib.escapeShellArgs (
        [ "${pkgs.lisgd}/bin/lisgd" "-d" "/dev/input/touchscreen" "-t" "200" "-m" "1200" ]
        ++ lib.concatMap (g: [ "-g" g ]) gestures
      );
      Restart = "on-failure";
      RestartSec = 2;
      Slice = "session.slice";
    };
  };

  assertions = [{
    assertion = lib.elem "input" config.users.users.${hostVars.userName}.extraGroups;
    message = "hosts/surface/touch.nix: lisgd reads the touchscreen and needs the input group";
  }];
}
