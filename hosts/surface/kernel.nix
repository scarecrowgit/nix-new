# The kernel side of the Surface, shared by the host (./surface.nix) and the installer image
# (./installer.nix), so both boot the very same linux-surface build and only one is compiled.
# nixos-hardware's Surface module itself comes from the importer: the host takes
# microsoft-surface-pro-intel (which includes the common one), the image only the common one;
# importing common here as well would declare its options twice.
{ ... }:

{
  # "longterm" (6.18 LTS) is the default; "stable" tracks the newest kernel.
  hardware.microsoft-surface.kernelVersion = "longterm";

  # The Laptop 3/4 keyboard is not USB: it sits behind the Surface Aggregator, whose drivers
  # are not in the initrd by default, so the LUKS prompt would see no keys (linux-surface
  # wiki, "Disk encryption"). pinctrl_tigerlake is the GPIO controller of 11th-gen Intel;
  # intel_lpss is built in, listing it is harmless. If the prompt still ignores the
  # keyboard, any USB keyboard works there.
  boot.initrd.kernelModules = [
    "surface_aggregator"
    "surface_aggregator_registry"
    "surface_aggregator_hub"
    "surface_hid_core"
    "surface_hid"
    "intel_lpss"
    "intel_lpss_pci"
    "8250_dw"
    "pinctrl_tigerlake"
  ];
}
