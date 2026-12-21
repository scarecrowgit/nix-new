# Which disk holds what (docs/superpowers/specs/2026-12-11-disk-layout-design.md).
#
#   root    (sdb3, Kingston A400 SATA, DRAM-less) — the system only: /, /nix, /boot
#   storage (nvme0n1p2, Samsung NVMe)             — anything disk-speed bound: home, /tmp,
#                                                   nix build-dir, worktrees, swap file
#   archive (sda3, Crucial BX500 SATA)            — cold main storage: media, downloads,
#                                                   browser profiles, recordings, docker,
#                                                   games, projects (linked from storage)
#
# Read by ./storage.nix (mounts), ./archive-links.nix (home-manager links) and
# packages/disk-migrate (the one-shot data move). Paths below are relative to home.
{
  storageHome = "/mnt/storage/home/vxwwx";
  archiveHome = "/mnt/archive/home";

  # Moved from home to archive by `disk-migrate home`, then linked back.
  toArchive = [
    "Downloads"
    "Videos"
    "Pictures"
    "Documents"
    "Meetings"
  ];

  # Already living on archive behind hand-made links; now declared.
  keptOnArchive = [
    ".mozilla"
    ".Octo Browser"
    ".thunderbird"
    "minecraft"
    "multica_workspaces_desktop-api.multica.ai"
    ".local/share/AyuGramDesktop"
    ".config/dolphin_anty"
    ".config/adspower_global"
  ];

  # Hand-made links to archive that become real directories in home again:
  # a download cache, a harness's state and a harness's cargo target dir, all
  # disk-speed bound.
  backFromArchive = [
    ".cargo"
    ".local/share/opencode"
    ".harness/cargo-target"
  ];
}
