{ config, hostVars, inputs, lib, pkgs, ... }:

let
  # The four-finger swipe triggers exist in the fork from the gesture work of 2026-12-17 on.
  # Looking at the niri source this system is built with keeps a build against an older niri
  # (the pinned one, until the fork is pushed and flake.lock updated) from getting binds it
  # cannot parse.
  niriHasSwipeTriggers = lib.hasInfix "TouchpadSwipe4Up" (builtins.readFile "${inputs.niri}/niri-config/src/binds.rs");
in
{
  # Same as ../Ivant-main/desktop.nix, except: no NIRI_RING_SPIN (it
  # redraws every frame), no fixed output (niri picks the eDP mode and scale itself), and
  # the idle stages are on.
  ashd = {
    enable = true;
    theme = "ash";
    shell.enable = true;

    input = {
      xkb = {
        layout = builtins.concatStringsSep "," hostVars.kbdLayouts;
        options = hostVars.xkbOptions;
      };
      layoutSwitchKey = hostVars.layoutSwitchKey;
      mouse = {
        accelProfile = "flat";
        naturalScroll = true;
      };
      focusFollowsMouse = true;
      swipeGestureBinds = niriHasSwipeTriggers;
    };

    greeter.kind = "ashd";
    cursor.size = 24;

    dock.pinned = [
      "obsidian.desktop"
      "thunderbird.desktop"
      "discord.desktop"
      "spotify.desktop"
    ];

    apps = {
      terminal = hostVars.terminal;
      browser = hostVars.browser;
      fileManager = hostVars.fileManager;
    };

    power.settings = {
      idle = {
        enabled = true;
        lockAfter = "5m";
        screenOffAfter = "7m";
      };
      nightlight.mode = "off";
    };
  };

  # The touchpad. ashd.input (modules/desktop) has mouse options only, and the niri config
  # is one generated file, so this host runs a small wrapper: it includes that file and adds
  # a `touchpad` block; niri merges an `input` section from an include field by field. The
  # pair is validated with the fork's `niri validate` on every build (system.checks below).
  environment.etc."niri/laptop.kdl".text = ''
    include "/etc/niri/config.kdl"

    input {
        touchpad {
            tap
            natural-scroll
            dwt
            click-method "clickfinger"
            accel-profile "adaptive"
            // Two-finger scrolling. 0.6 on both axes was far too fast up and down on this
            // touchpad. Tune here (niri reloads the file on a switch).
            scroll-factor vertical=0.3 horizontal=0.6
        }
    }
  '';
  # modules/desktop/niri.nix sets this to /etc/niri/config.kdl; here niri starts on the wrapper.
  systemd.user.services.niri.environment.NIRI_CONFIG = lib.mkForce "/etc/niri/laptop.kdl";

  # Build-time check: the wrapper plus the shared config parse with the fork's validator.
  system.checks = [
    (pkgs.runCommand "niri-laptop-config-check" { nativeBuildInputs = [ config.ashd.niriPackage ]; } ''
      mkdir cfg && cd cfg
      cp ${pkgs.writeText "base.kdl" config.environment.etc."niri/config.kdl".text} base.kdl
      cp ${pkgs.writeText "laptop.kdl" (builtins.replaceStrings [ ''"/etc/niri/config.kdl"'' ] [ ''"base.kdl"'' ] config.environment.etc."niri/laptop.kdl".text)} laptop.kdl
      HOME=$PWD niri validate -c laptop.kdl
      touch $out
    '')
  ];
}
