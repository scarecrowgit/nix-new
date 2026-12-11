{ hostVars, lib, ... }:

# Cold folders live on the archive SSD; home (on the NVMe, ./storage.nix) only
# holds links to them. Lists: ./disk-layout.nix.

let
  layout = import ./disk-layout.nix;
  linked = layout.toArchive ++ layout.keptOnArchive;
in
{
  home-manager.users.${hostVars.userName} =
    { config, ... }:
    {
      home.file = lib.genAttrs linked (p: {
        source = config.lib.file.mkOutOfStoreSymlink "${layout.archiveHome}/${p}";
      });
    };

  # Link targets must exist even before anything is moved there.
  systemd.tmpfiles.rules = map (
    p: "d \"${layout.archiveHome}/${p}\" 0755 ${hostVars.userName} users -"
  ) layout.toArchive;
}
