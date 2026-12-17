# Panel Self Refresh, switched with the power state instead of fixed at boot.
#
# PSR2 (selective update, the kernel default for this panel) made the shell's animations and
# the cursor stutter; with PSR off they were smooth. PSR saves 0.2-0.5 W while the picture
# stands still, which only matters on battery. So:
#
#   on AC                                 off        smooth, power does not matter
#   on battery, balanced or performance   PSR1       whole frames, most of the saving
#   on battery, power-saver               default    PSR2, the most saving
#
# The modes are written to i915's debugfs knob (`i915_edp_psr_debug`: 0 default, 1 off,
# 3 PSR1 only; drivers/gpu/drm/i915/display/intel_display_types.h). It is a debug interface,
# not a stable API: after a kernel update check with `cat .../i915_edp_psr_status`.
# `i915.enable_psr` stays unset, or the kernel would not let it switch.
#
# Re-applied when AC is plugged or unplugged (udev), when the power profile changes (the
# watcher below, on power-profiles-daemon's D-Bus signal), at boot and after resume.
# Log: `journalctl -u psr-policy`.
{ lib, pkgs, ... }:

let
  apply = pkgs.writeShellApplication {
    name = "psr-policy-apply";
    runtimeInputs = with pkgs; [ coreutils gnugrep power-profiles-daemon ];
    text = ''
      knob=""
      for _ in $(seq 20); do   # i915 can come up after this service at boot
        knob=$(echo /sys/kernel/debug/dri/*/i915_edp_psr_debug)
        [ -e "$knob" ] && break
        sleep 0.5
      done
      if [ ! -e "$knob" ]; then
        echo "no i915_edp_psr_debug in debugfs; leaving PSR as it is"
        exit 0
      fi

      ac=0
      for s in /sys/class/power_supply/*; do
        if [ "$(cat "$s/type" 2>/dev/null)" = Mains ] && [ "$(cat "$s/online" 2>/dev/null)" = 1 ]; then
          ac=1
        fi
      done
      profile=$(powerprofilesctl get 2>/dev/null || echo balanced)

      if [ "$ac" = 1 ]; then mode=1; why="on AC: off"
      elif [ "$profile" = power-saver ]; then mode=0; why="battery, power-saver: default (PSR2)"
      else mode=3; why="battery, $profile: PSR1"
      fi

      echo "$mode" > "$knob"
      echo "$why ($(grep -m1 'PSR mode' "$(dirname "$knob")/i915_edp_psr_status"))"
    '';
  };
in
{
  systemd.services.psr-policy = {
    description = "Set Panel Self Refresh for the power state";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" "power-profiles-daemon.service" "sys-kernel-debug.mount" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe apply;
    };
  };

  # The power profile has no udev event: follow power-profiles-daemon's PropertiesChanged.
  systemd.services.psr-policy-watch = {
    description = "Re-apply the PSR policy when the power profile changes";
    wantedBy = [ "multi-user.target" ];
    after = [ "power-profiles-daemon.service" ];
    path = [ pkgs.dbus pkgs.gnugrep pkgs.systemd ];
    script = ''
      dbus-monitor --system \
        "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/freedesktop/UPower/PowerProfiles'" \
        "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/net/hadess/PowerProfiles'" |
        grep --line-buffered ActiveProfile |
        while read -r _; do systemctl start --no-block psr-policy.service; done
    '';
    serviceConfig = {
      Restart = "always";
      RestartSec = 5;
    };
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ACTION=="change", RUN+="${pkgs.systemd}/bin/systemctl start --no-block psr-policy.service"
  '';

  # Resume can bring the panel back in the default mode.
  powerManagement.resumeCommands = "${pkgs.systemd}/bin/systemctl start --no-block psr-policy.service";
}
