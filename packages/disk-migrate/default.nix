# One-shot data move for the disk layout in hosts/Ivant-main/disk-layout.nix.
{
  lib,
  writeShellApplication,
  rsync,
  util-linux,
  procps,
  systemd,
  coreutils,
  findutils,
  gnused,
  hostname,
  layout,
  userName,
}:

writeShellApplication {
  name = "disk-migrate";
  runtimeInputs = [ rsync util-linux procps systemd coreutils findutils gnused hostname ];
  # Defaults only: the script lets DM_* override them (tests run on a temp tree).
  runtimeEnv = {
    DM_DEFAULT_USER = userName;
    DM_DEFAULT_STORAGE_HOME = layout.storageHome;
    DM_DEFAULT_ARCHIVE_HOME = layout.archiveHome;
    DM_DEFAULT_TO_ARCHIVE = lib.concatStringsSep "\n" layout.toArchive;
    DM_DEFAULT_KEPT = lib.concatStringsSep "\n" layout.keptOnArchive;
    DM_DEFAULT_BACK = lib.concatStringsSep "\n" layout.backFromArchive;
  };
  text = builtins.readFile ./disk-migrate.sh;
}
