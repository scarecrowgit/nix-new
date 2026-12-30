# Battery, lid and sleep. The desktop never sleeps; this one should.
#
# ashd already does its part: the battery panel reads UPower, quick settings show the
# network through NetworkManager, and the shell locks on logind's PrepareForSleep, so a
# suspended laptop always wakes to the lock screen.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Power draw by domain for the shell's battery view. The RAPL energy counters under
  # /sys/class/powercap are readable by root only (precise readings are a side channel), so
  # this root service publishes averages over a few seconds instead, as
  #   /run/ashd-power/rapl.json  {"t_ms":…,"package_w":…,"cores_w":…,"gpu_w":…,"psys_w":…|null}
  # package = the whole SoC, cores = CPU cores, gpu = "uncore", psys = the whole platform
  # (screen, Wi-Fi and SSD included). The shell hides its breakdown when the file is missing
  # or older than 15 s.
  raplPublish = pkgs.writeShellApplication {
    name = "ashd-power-rapl";
    runtimeInputs = with pkgs; [ coreutils ];
    text = ''
      # The three variables are for trying the script against a fake tree; the service sets none.
      root=''${ASHD_RAPL_ROOT:-/sys/class/powercap}
      out=''${ASHD_RAPL_OUT:-/run/ashd-power/rapl.json}
      interval=''${ASHD_RAPL_INTERVAL:-5}
      declare -A path max prev
      for d in "$root"/intel-rapl:*; do
        [ -r "$d/energy_uj" ] || continue
        name=$(cat "$d/name")
        case "$name" in
          package-0) key=package ;;
          core) key=cores ;;
          uncore) key=gpu ;;
          psys) key=psys ;;
          *) continue ;;
        esac
        path[$key]=$d/energy_uj
        max[$key]=$(cat "$d/max_energy_range_uj")
      done
      if [ -z "''${path[package]:-}" ]; then
        echo "no RAPL package domain here; nothing to publish"
        exit 0
      fi
      for k in "''${!path[@]}"; do prev[$k]=$(cat "''${path[$k]}"); done
      t_prev=$(date +%s%3N)
      # watts KEY: average watts since the previous call into $w (3 decimals; "null" without
      # the domain). It must run in this shell, not in $(...): it moves prev[] forward, and a
      # subshell would throw that away and report the energy used since the service started.
      watts() {
        local k=$1 now d mw
        if [ -z "''${path[$k]:-}" ]; then w=null; return; fi
        now=$(cat "''${path[$k]}")
        d=$(( now - prev[$k] ))
        if [ "$d" -lt 0 ]; then d=$(( d + max[$k] )); fi   # the counter wrapped
        prev[$k]=$now
        mw=$(( d / dt_ms ))                                 # microjoules per millisecond
        printf -v w '%d.%03d' $(( mw / 1000 )) $(( mw % 1000 ))
      }
      while sleep "$interval"; do
        t=$(date +%s%3N)
        dt_ms=$(( t - t_prev ))
        [ "$dt_ms" -gt 0 ] || continue
        t_prev=$t
        watts package; p=$w
        watts cores; c=$w
        watts gpu; g=$w
        watts psys; s=$w
        [ "$c" = null ] && c=0
        [ "$g" = null ] && g=0
        printf '{"t_ms":%s,"package_w":%s,"cores_w":%s,"gpu_w":%s,"psys_w":%s}\n' \
          "$t" "$p" "$c" "$g" "$s" > "$out.tmp"
        mv "$out.tmp" "$out"
      done
    '';
  };

  # The processor's peak power limit (RAPL PL4) after a resume. On 2026-12-28 the laptop came
  # back from its first hibernation with a peak limit of 15 W, while the firmware's own
  # short-term limit is 60 W. With it one loaded core ran at 0.7–1.7 GHz instead of 4.8, the
  # package never drew more than 6 W (22–29 W before), and everything was three to four times
  # slower: the terminal took a second or two to open, the face check 7–9 s. The power profile
  # does not change this limit and the kernel has no other handle on it here (the processor
  # thermal PCI device is hidden); writing 45 W by hand on 2026-12-29 brought the speed back.
  #
  # So the limit of this boot is written down once, and after every resume it is put back if
  # it has dropped. It is looked at three times, because when the firmware lowers it is not
  # known yet (it was found hours after that resume). Nothing is raised above the remembered
  # value.
  peakLimit = pkgs.writeShellApplication {
    name = "cpu-peak-limit";
    runtimeInputs = with pkgs; [ coreutils ];
    text = ''
      # The two variables are for trying the script against a fake tree; the services set none.
      zone=''${CPU_PEAK_ZONE:-/sys/class/powercap/intel-rapl:0}
      kept=''${CPU_PEAK_KEPT:-/run/cpu-peak-limit}
      limit=
      for n in 0 1 2 3; do
        if [ "$(cat "$zone/constraint_''${n}_name" 2>/dev/null)" = peak_power ]; then
          limit=$zone/constraint_''${n}_power_limit_uw
        fi
      done
      if [ -z "$limit" ]; then
        echo "no peak power limit here; nothing to keep"
        exit 0
      fi

      case "''${1:-}" in
        remember)
          # Once per boot (/run is empty then): a later start must not write down a limit
          # that has already dropped.
          if [ ! -e "$kept" ]; then
            cat "$limit" > "$kept"
          fi
          echo "peak power limit to keep: $(cat "$kept") uW (now $(cat "$limit") uW)"
          ;;
        restore)
          [ -r "$kept" ] || exit 0
          was=$(cat "$kept")
          for wait in ''${CPU_PEAK_WAITS:-0 15 45}; do
            sleep "$wait"
            now=$(cat "$limit")
            if [ "$now" -lt "$was" ]; then
              echo "$was" > "$limit"
              echo "peak power limit was $now uW after the resume; back to $was uW"
            fi
          done
          echo "peak power limit after the resume: $(cat "$limit") uW"
          ;;
        *)
          echo "usage: cpu-peak-limit remember|restore" >&2
          exit 2
          ;;
      esac
    '';
  };

  # A unit wanted by a sleep target and ordered after it runs when the laptop is awake again.
  sleepTargets = [
    "suspend.target"
    "hibernate.target"
    "hybrid-sleep.target"
    "suspend-then-hibernate.target"
  ];
in
{
  systemd.services.cpu-peak-limit-remember = {
    description = "Remember the processor's peak power limit of this boot";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe peakLimit} remember";
    };
  };

  systemd.services.cpu-peak-limit-restore = {
    description = "Put the processor's peak power limit back after a resume";
    wantedBy = sleepTargets;
    after = sleepTargets;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe peakLimit} restore";
    };
  };

  systemd.services.ashd-power-rapl = {
    description = "Publish averaged RAPL power draw for the ashd battery view";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = lib.getExe raplPublish;
      RuntimeDirectory = "ashd-power";
      RuntimeDirectoryMode = "0755";
      Restart = "on-failure";
      RestartSec = 10;
      Nice = 19;
    };
  };

  # What `powertop` listed as "Bad" on this machine (2026-12-17), made permanent. Runtime
  # power management for the PCI devices that still had it off (Wi-Fi, the touch controller,
  # host bridge, eSPI/SPI, SRAM, telemetry): the kernel may then put an idle device to sleep.
  services.udev.extraRules = lib.mkAfter ''
    ACTION=="add", SUBSYSTEM=="pci", TEST=="power/control", ATTR{power/control}="auto"
  '';
  boot.kernel.sysctl = {
    # The NMI watchdog keeps a perf counter running on every core.
    "kernel.nmi_watchdog" = 0;
    # Flush dirty pages every 15 s instead of every 5 s: fewer SSD wake-ups.
    "vm.dirty_writeback_centisecs" = 1500;
  };

  # Battery usage statistics for ashd-am's Battery view (key B): screen-on time, time asleep,
  # on battery and on the charger, energy spent per day. They need samples while the window is
  # closed, so the light recorder runs in the session: every 30 s it reads a dozen sysfs files
  # (battery, mains, the panel's dpms, the RAPL file above) and appends about 120 bytes to
  # $XDG_STATE_HOME/ashd-am/power.jsonl (8 days are kept). Measured at 2 wake-ups a minute and
  # no countable CPU time. The app takes the writing over while it is open.
  systemd.user.services.ashd-am-power = {
    description = "Record battery usage for ashd-am";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.am}/bin/ashd-am --record-power 30";
      Restart = "on-failure";
      RestartSec = 30;
      Nice = 19;
    };
  };

  # What wakes this laptop: the power key and opening the lid (./lid-wake.nix). The keyboard and
  # the touchpad do not. They hang off the Surface embedded controller (serial0-0, driver
  # surface_serial_hub), whose wake-up interrupt the kernel leaves disarmed; arming it
  # (power/wakeup = enabled) was tried on 2026-12-17 and a key press still did not wake the
  # laptop from s2idle with the lid open, so no rule sets it: it would only add the spurious
  # wake-ups the driver's authors warn about.

  services.upower = {
    enable = true;
    percentageLow = 15;
    percentageCritical = 7;
    percentageAction = 4;
    # At 4 % write the session to disk rather than throw it away (on 2026-12-17 "PowerOff"
    # here ended a running session one second after the laptop was unlocked at 1 %).
    criticalPowerAction = "Hibernate";
  };

  # Hibernation needs no resume= on the kernel command line here: systemd-sleep records where
  # the image is (/swap/swapfile on the encrypted btrfs) in the HibernateLocation EFI variable
  # and the systemd initrd resumes from it once the disk is unlocked. The swap file is 8 GiB
  # for 16 GiB of RAM (vars.nix swapSize); logind refuses to hibernate when the memory in use
  # would not fit, and the callers below then fall back to plain suspend.
  #
  # suspend-then-hibernate with no HibernateDelaySec: the laptop sleeps (s2idle, about 0.4 W,
  # 1 % an hour) for as long as the battery lasts, systemd wakes it briefly by RTC alarm to
  # look at the charge, and hibernates when 5 % is left.

  # Balanced / power-saver / performance profiles. nixos-hardware's Surface README advises
  # against TLP, and thermald (from the Surface profile) already handles the thermals.
  services.power-profiles-daemon.enable = true;

  # The shared niri config (ashd: modules/desktop/niri/input.nix) says `disable-power-key-handling` (on the desktop the key powers
  # off through logind), so logind decides here as well: the key and the lid put it to sleep.
  services.logind.settings.Login = {
    HandlePowerKey = "suspend-then-hibernate";
    HandlePowerKeyLongPress = "poweroff";
    HandleLidSwitch = "suspend-then-hibernate";
    HandleLidSwitchExternalPower = "suspend";
    HandleLidSwitchDocked = "ignore";
    # After a resume logind waits this long before it reacts to the lid: 30 s by default, so
    # that a dock and its displays are found first. The shell locks only when logind announces
    # the sleep, so a lid closed within that time left the laptop awake and unlocked until the
    # time was over. No dock is used with this laptop; 3 s is past the end of an unlock and
    # still leaves the lid switch time to report "open" after a wake.
    HoldoffTimeoutSec = "3s";
  };

  # NixOS reloads logind when its unit changes, not when logind.conf does: without this a
  # changed setting above would wait for the next boot.
  systemd.services.systemd-logind.restartTriggers = [
    config.environment.etc."systemd/logind.conf".source
  ];
}
