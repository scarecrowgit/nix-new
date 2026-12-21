{ pkgs, hostVars, ... }:

# Automatic disk hygiene beyond the scheduled `nix.gc` in ../nix.nix.

let
  cargoTarget = "/mnt/storage/cargo-target"; # CARGO_TARGET_DIR, ../build-priority.nix

  cargoTargetTrim = pkgs.writers.writePython3Bin "cargo-target-trim" {
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ./cargo-target-trim.py);

  # Agent task worktrees (<task>/<repo>), on the archive SATA SSD: they are
  # throwaway checkouts and pile up (84 tasks, 7.5 GiB on 2026-12-15). The old
  # NVMe path stays as a link, since notes and habits still use it.
  worktrees = "/mnt/archive/worktrees";
  worktreeTrim = pkgs.writers.writePython3Bin "worktree-trim" {
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ./worktree-trim.py);
in
{
  # Nix: besides the nightly GC, collect garbage mid-build when the root disk
  # (a DRAM-less SATA SSD that stalls once nearly full) drops below 5 GiB free,
  # stopping once 15 GiB are free. Only dead paths go; generations stay.
  nix.settings = {
    min-free = 5 * 1024 * 1024 * 1024;
    max-free = 15 * 1024 * 1024 * 1024;
  };

  # journald: cap persistent logs (they had grown to ~4 GiB).
  services.journald.extraConfig = ''
    SystemMaxUse=1G
    MaxRetentionSec=1month
  '';

  # Core dumps: systemd keeps up to 10% of the disk by default. A crash-looping
  # Postgres container once left ~21k dumps (4 GiB) on the root disk.
  systemd.coredump.settings.Coredump = {
    MaxUse = "500M";
    KeepFree = "10G";
  };

  # The shared cargo target dir grows ~25 GiB a week (every feature/profile
  # combination of every project is its own unit). Daily: drop units unused for
  # 14 days, then least-recently-used ones until it fits in 10 GiB (Rust binaries
  # are built by nix and iterated with Relax, so little lands here; it shares the
  # NVMe with home and nix builds). Profiles
  # with a running cargo are skipped. Manual: `cargo-target-trim --dry-run <dir>`.
  environment.systemPackages = [ cargoTargetTrim worktreeTrim ];
  systemd.services.cargo-target-trim = {
    description = "Trim stale cargo build artefacts in ${cargoTarget}";
    serviceConfig = {
      Type = "oneshot";
      User = hostVars.userName;
      Nice = 19;
      IOSchedulingClass = "idle";
      ExecStart = "${cargoTargetTrim}/bin/cargo-target-trim ${cargoTarget} --max-age 14 --max-size 10";
    };
  };
  systemd.timers.cargo-target-trim = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      RandomizedDelaySec = "1h";
      Persistent = true;
    };
  };

  # Daily: tasks untouched for 10 days lose every worktree and clone that holds
  # nothing unique (branches stay in the main repos); their loose files go to
  # .attic for 90 days. Dirty or unpushed repos are kept and listed in the
  # journal. Manual: `worktree-trim --dry-run ${worktrees}`.
  systemd.tmpfiles.rules = [
    "d ${worktrees} 0755 ${hostVars.userName} users -"
    "L /mnt/storage/worktrees - - - - ${worktrees}"
  ];
  systemd.services.worktree-trim = {
    description = "Trim stale agent worktrees in ${worktrees}";
    unitConfig.RequiresMountsFor = [ "/mnt/archive" "/mnt/storage" ];
    path = [ pkgs.git ];
    serviceConfig = {
      Type = "oneshot";
      User = hostVars.userName;
      Nice = 19;
      IOSchedulingClass = "idle";
      ExecStart = "${worktreeTrim}/bin/worktree-trim ${worktrees} --max-age 10 --attic-days 90";
    };
  };
  systemd.timers.worktree-trim = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      RandomizedDelaySec = "1h";
      Persistent = true;
    };
  };
}
