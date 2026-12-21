# Wake on opening the lid.
#
# On Surface devices the lid switch reaches the kernel as an ACPI GPE that nothing marks as a
# wake-up source; the in-tree driver `surface_gpe` does that, per model, from a DMI table. This
# laptop (Surface Laptop 4, Intel, 15", SKU Surface_Laptop_4_1978:1979) is not in the table:
#   surface_gpe: no compatible Microsoft Surface device found, exiting
# so opening the lid did not wake it and only the power key did. Its lid raises GPE 0x4B, the
# same as the 13" Intel model that the driver does know: the counter of gpe4B in
# /sys/firmware/acpi/interrupts/ goes up by one on every close and every open.
#
# The whole kernel takes hours to build, so instead of a kernel patch this builds the one
# driver again, out of tree and under another name (surface_gpe_sl4), from the same kernel
# source with the missing table entry added. The in-tree module still loads, finds no device and
# exits; this one is loaded by name. Drop this file once the entry is upstream or in the
# linux-surface patches.
{ config, pkgs, ... }:

let
  kernel = config.boot.kernelPackages.kernel;
  surfaceGpe = pkgs.stdenv.mkDerivation {
    pname = "surface-gpe-sl4";
    version = kernel.modDirVersion;
    src = kernel.src;
    nativeBuildInputs = kernel.moduleBuildDependencies;
    hardeningDisable = [ "pic" "format" ];
    unpackPhase = ''
      tar -xf "$src" --wildcards '*/drivers/platform/surface/surface_gpe.c' --strip-components=4
    '';
    patches = [ ./surface-gpe-laptop4-15.patch ];
    buildPhase = ''
      mv surface_gpe.c surface_gpe_sl4.c
      echo 'obj-m := surface_gpe_sl4.o' > Makefile
      make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build M="$PWD" modules
    '';
    installPhase = ''
      install -Dm444 surface_gpe_sl4.ko -t "$out/lib/modules/${kernel.modDirVersion}/extra"
    '';
  };
in
{
  boot.extraModulePackages = [ surfaceGpe ];
  boot.kernelModules = [ "surface_gpe_sl4" ];
}
