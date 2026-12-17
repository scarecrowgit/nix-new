# Surface Laptop 4, Intel (i7-1185G7, Tiger Lake, Iris Xe).
#
# nixos-hardware has no Laptop-4 profile; `microsoft-surface-pro-intel` is the Intel Surface
# one (its own note: "expected to work equally well on many other Surface models"). It brings
# the linux-surface kernel (LTS + patches: keyboard and touchpad through the Surface System
# Aggregator, touchscreen through IPTS), iptsd, surface-control, thermald with a Surface
# profile, and the Intel CPU/GPU modules.
#
# That kernel is built from source and is in no binary cache: about an hour on the laptop.
# Build it on Ivant-main and copy it over (nixos-anywhere / `--target-host`, see README).
# The kernel choice and the initrd keyboard modules are in ./kernel.nix, shared with the
# installer image (./installer.nix).
#
# Secure Boot: Surface UEFI accepts no custom keys, so lanzaboote (as on the desktop) cannot
# work here. Turn Secure Boot off in Surface UEFI (Volume Up + Power) before installing;
# systemd-boot from modules/base/boot.nix boots the system.
{ inputs, lib, ... }:

{
  imports = [
    inputs.nixos-hardware.nixosModules.microsoft-surface-pro-intel
    ./kernel.nix
  ];

  # Panel Self Refresh follows the power state: ./psr.nix.

  # Iris Xe: VA-API video decoding for browsers and mpv (intel-media-driver).
  hardware.intelgpu.vaapiDriver = lib.mkDefault "intel-media-driver";

  hardware.enableRedistributableFirmware = true;
}
