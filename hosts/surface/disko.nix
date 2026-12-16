# The whole NVMe: a 1 GiB ESP and LUKS2 with btrfs subvolumes inside.
#
# nixos-anywhere runs this at install time (see README). The LUKS passphrase is read from
# /tmp/secret.key on the target only while formatting (`--disk-encryption-keys`); at boot it
# is typed in, on the Surface keyboard thanks to the initrd modules in ./surface.nix.
{ hostVars, ... }:

let
  btrfsOpts = [ "compress=zstd" "noatime" ];
in
{
  disko.devices.disk.main = {
    type = "disk";
    device = hostVars.disk;
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "fmask=0077" "dmask=0077" ];
          };
        };
        luks = {
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            passwordFile = "/tmp/secret.key";
            settings.allowDiscards = true;
            content = {
              type = "btrfs";
              extraArgs = [ "-f" ];
              subvolumes = {
                "@root" = { mountpoint = "/"; mountOptions = btrfsOpts; };
                "@home" = { mountpoint = "/home"; mountOptions = btrfsOpts; };
                "@nix" = { mountpoint = "/nix"; mountOptions = btrfsOpts; };
                "@log" = { mountpoint = "/var/log"; mountOptions = btrfsOpts; };
                "@swap" = {
                  mountpoint = "/swap";
                  swap.swapfile.size = hostVars.swapSize;
                };
              };
            };
          };
        };
      };
    };
  };

  # Weekly scrub: btrfs checksums catch bit rot only when the data is read.
  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
    fileSystems = [ "/" ];
  };
}
