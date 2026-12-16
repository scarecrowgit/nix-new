# Installer image for this laptop:
#
#   nix build .#nixosConfigurations.surface.config.system.build.installerIso
#
# The stock minimal ISO plus what a Surface install needs: the same linux-surface kernel as
# the system (./kernel.nix; built once, it is already in the store), so the keyboard and
# touchpad work in the live system, and root accepts the desktop's SSH key, so nixos-anywhere
# can start right away. On the laptop: boot it, `nmtui` for Wi-Fi, read the IP off the
# screen. The rest happens from Ivant-main (README, "Установка").
#
# The image is a separate NixOS system; it only borrows this host's inputs and SSH keys.
{ config, inputs, hostVars, lib, ... }:

let
  sshKeys = config.users.users.${hostVars.userName}.openssh.authorizedKeys.keys;

  image = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      "${inputs.nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
      inputs.nixos-hardware.nixosModules.microsoft-surface-common
      ./kernel.nix
      ({ lib, pkgs, ... }: {
        nixpkgs.hostPlatform = "x86_64-linux";

        networking.hostName = "surface-installer";
        users.users.root.openssh.authorizedKeys.keys = sshKeys;

        # The minimal profile builds ZFS for its kernel; for linux-surface that would be one
        # more module compile for a filesystem this install does not use.
        boot.supportedFilesystems.zfs = lib.mkForce false;

        # Wi-Fi firmware (Intel AX201) and the rest, as on the installed system.
        hardware.enableRedistributableFirmware = true;

        nix.settings.experimental-features = [ "nix-command" "flakes" ];
        environment.systemPackages = [ pkgs.git ];

        # Shown above the login prompt of the live system.
        services.getty.helpLine = lib.mkAfter ''

          Surface installer: `nmtui` for Wi-Fi, then `ip -4 a` for the address.
          Root already accepts the key of Ivant-main; continue there with nixos-anywhere.
        '';

        image.baseName = lib.mkForce "surface-installer";
        isoImage.squashfsCompression = "zstd -Xcompression-level 6";
      })
    ];
  };
in
{
  system.build.installerIso = image.config.system.build.isoImage;
}
