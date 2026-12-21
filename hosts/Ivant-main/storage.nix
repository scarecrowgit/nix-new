{ hostVars, lib, pkgs, ... }:

# Disk roles: see ./disk-layout.nix.
#
# Apply with `nixos-rebuild boot` + reboot, never `switch`: a live switch would
# mount over the running home and /tmp. Run `disk-migrate home` first (see the
# runbook in docs/superpowers/specs/2026-12-11-disk-layout-design.md), or the
# home bind below has no source and boot stops.

let
  layout = import ./disk-layout.nix;
  home = "/home/${hostVars.userName}";
in
{
  # No `nofail`: home lives here, and a boot that silently put home back on
  # root would be worse than one that stops.
  fileSystems."/mnt/storage" = {
    device = "/dev/disk/by-uuid/7740c17a-4306-4418-b825-b8fa4c8ebf60";
    fsType = "ext4";
    options = [ "defaults" ];
  };

  fileSystems."/mnt/archive" = {
    device = "/dev/disk/by-label/archive";
    fsType = "ext4";
    options = [ "defaults" "nofail" ];
  };

  # The whole home on the NVMe: harness state, caches, repos and worktrees all
  # get disk speed without per-directory rules, and the root A400 no longer fills
  # up from home (it did on 2026-11-23 and Claude Desktop lost its cookie jar).
  # Cold folders are links to archive (./archive-links.nix). No `nofail`, same
  # reason as /mnt/storage.
  fileSystems.${home} = {
    device = layout.storageHome;
    fsType = "none";
    options = [ "bind" ];
    depends = [ "/mnt/storage" ];
  };

  # /tmp on the NVMe as well: linkers and rustc write there. If storage is
  # missing, boot has already stopped at /mnt/storage above.
  fileSystems."/tmp" = {
    device = "/mnt/storage/tmp";
    fsType = "none";
    options = [ "bind" "nofail" ];
    depends = [ "/mnt/storage" ];
  };
  boot.tmp.cleanOnBoot = true;

  # Disk swap on the NVMe, not on the root A400 (sdb4, still listed by
  # hardware-configuration.nix, hence mkForce). Swapping back in from the A400
  # also starved / and /nix/store, so the whole session froze while it read.
  # zram (priority 100, ../../modules/base/memory.nix) still takes swap first;
  # this file is the overflow. NixOS creates it on first activation.
  swapDevices = lib.mkForce [
    {
      device = "/mnt/storage/swapfile";
      size = 12 * 1024; # MiB
      priority = 10;
    }
  ];

  # Nix >= 2.30 builds in build-dir (default /nix/var/nix/builds on root), not
  # $TMPDIR. On the NVMe instead: the biggest nix speed-up short of moving the
  # store itself. Root-owned and not world-writable, as Nix wants.
  nix.settings.build-dir = "/mnt/storage/nix-builds";

  # Guard against the one way this layout stops boot: activating it before
  # `disk-migrate home` has copied home to storage (the bind would have no
  # source). Until home is the bind: only `boot`/`dry-activate`, and `boot` only
  # once the migration marker exists. NIXOS_NO_CHECK=1 overrides.
  system.preSwitchChecks.disk-layout-home = ''
    if ! ${pkgs.util-linux}/bin/mountpoint -q ${home}; then
      case "$2" in
        dry-activate) ;;
        boot)
          if [ ! -f ${layout.storageHome}/.disk-migrate-done ]; then
            echo "disk layout: run 'disk-migrate home' first, or the next boot stops at the ${home} bind."
            echo "Runbook: docs/superpowers/specs/2026-12-11-disk-layout-design.md"
            exit 1
          fi ;;
        *)
          echo "disk layout: use 'nixos-rebuild boot' and reboot; '$2' would mount over the running ${home}."
          exit 1 ;;
      esac
    fi
  '';

  environment.systemPackages = [
    (pkgs.callPackage ../../packages/disk-migrate {
      inherit layout;
      inherit (hostVars) userName;
    })
  ];

  systemd.tmpfiles.rules = [
    "d /mnt/storage/tmp 1777 root root -"
    "d /mnt/storage/nix-builds 0755 root root -"
    "d /mnt/storage/home 0755 root root -"
  ];
}
