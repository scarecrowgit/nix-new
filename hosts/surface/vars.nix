{
  hostName = "surface";
  userName = "vxwwx";
  timeZone = "Asia/Tbilisi";
  locale = "en_GB.UTF-8";
  # First install on 26.11 (nixos-unstable as pinned in flake.lock). Never change it later.
  stateVersion = "26.11";
  kbdLayouts = [ "us" "ru" ];
  # Left Alt and left Super swapped (the right ones stay). The layout switch is a niri bind, not
  # an XKB option, as on the desktop (see ../Ivant-main/vars.nix).
  xkbOptions = "altwin:swap_lalt_lwin";
  layoutSwitchKey = "Ctrl+Space";
  terminal = "kitty";
  browser = "zen-twilight";
  fileManager = "ashd-fm";
  tailscale = true;

  # The disk disko partitions. Surface Laptop 4: one M.2 2230 NVMe. Check with `lsblk` on
  # the live USB before installing: disko wipes it.
  disk = "/dev/nvme0n1";

  # Swap file on btrfs, the overflow behind zram (modules/base/memory.nix).
  swapSize = "8G";

  # Face unlock (./face.nix). The IR camera is the "Surface IR" interface (USB 1.2) of the
  # front camera, seen in the installer as video2; `device` is its stable by-path link, so a
  # different video* numbering between boots does not matter. The IR LEDs light up on their
  # own (checked 2026-12-17: every other frame is lit), so `emitter` stays false;
  # `emitterDevice` is the video* name linux-enable-ir-emitter would wait for.
  face = {
    enable = true;
    device = "/dev/v4l/by-path/pci-0000:00:14.0-usb-0:6:1.2-video-index0";
    emitterDevice = "video2";
    emitter = false;
    # For sudo and polkit the face is accepted only this long after the password was last
    # typed there (and not at all after a reboot until it has been typed once). 8 hours.
    passwordEverySeconds = 8 * 3600;
    # Who answers in PAM (lock screen, sudo, polkit): "howdy" or "gaze". Gaze since
    # 2026-12-29 (the user's choice; its trial on 12-24 recognised 10 of 10 at the desk,
    # 0.7-3.0 s, about 1 s typically). `gaze` installs its daemon and the `gaze` CLI; with
    # backend "howdy" they stay installed next to Howdy and guard nothing.
    # `gazeCamera` is the front camera's USB id; Gaze finds the mono (IR) node of it itself.
    backend = "gaze";
    gaze = true;
    gazeCamera = "usb:045e:0990";
  };
}
