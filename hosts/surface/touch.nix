# Touchscreen edge swipes for the shell panels.
#
# The niri fork handles the multi-finger touchscreen gestures itself (ASHD-FORK.md, "Touchpad
# and touchscreen gestures"): three fingers pan a canvas or scroll the strip and switch
# workspaces, a pinch zooms a canvas, four fingers open and close the overview (up, down) or
# switch workspaces (left, right), one finger on the empty canvas pans it. What it leaves alone
# are one-finger swipes that start at a screen edge; those come from lisgd, which reads the
# touchscreen through libinput and runs a command per gesture.
#
# lisgd only listens (it does not grab the device), so it must not repeat a gesture the
# compositor already acts on: the three- and four-finger swipes it had before the fork learned
# them (focus column / workspace, +-10% resize) are gone from here. With a niri older than that
# (flake.lock before the gestures commit) those swipes simply do nothing.
#
# Tuning: `systemctl --user stop lisgd`, then run the ExecStart line by hand with `-v` to see
# what it recognises; -t is the swipe distance in screen pixels.
{ config, hostVars, lib, pkgs, ... }:

let
  ashd = "${config.ashd.package}/bin/ashd";

  # fingers, direction, edge (* any, N none, L R T B), distance (* any, S M L), command.
  # Directions: LR = left to right, RL, DU = upwards, UD.
  gestures = [
    "1,LR,L,*,R,${ashd} overview"
    "1,DU,B,*,R,${ashd} launcher"
    "1,RL,R,*,R,${ashd} notifications"
    "1,UD,T,*,R,${ashd} quick-settings"
  ];
in
{
  # The touchscreen is iptsd's virtual device (the real one only feeds iptsd); it has no
  # by-id/by-path link and its event number can change, so give it a fixed name.
  #
  # iptsd restarts on every resume and makes a new virtual device. lisgd does not notice: it
  # keeps running with no device open. So the device is a systemd unit as well, and it starts
  # lisgd each time it appears (the unit below stops with it).
  services.udev.extraRules = ''
    SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="IPTSD Virtual Touchscreen*", SYMLINK+="input/touchscreen", TAG+="systemd", ENV{SYSTEMD_USER_WANTS}+="lisgd.service"
  '';

  # Reading /dev/input/event* needs the `input` group (default.nix adds it).
  systemd.user.services.lisgd = {
    description = "Touchscreen gestures (lisgd)";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "niri.service" "graphical-session.target" "dev-input-touchscreen.device" ];
    # Stopped when the device goes away, started again by the udev rule above. Not before the
    # session is up: without WAYLAND_DISPLAY lisgd exits at once.
    bindsTo = [ "dev-input-touchscreen.device" ];
    requisite = [ "graphical-session.target" ];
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
