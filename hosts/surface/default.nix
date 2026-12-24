{ config, hostVars, inputs, pkgs, lib, ... }:

{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.disko.nixosModules.disko
    # services.gaze and security.pam.services.<name>.gaze, used by ./face.nix.
    inputs.gaze.nixosModules.default

    # The same base, apps and ashd desktop as Ivant-main.
    ../../modules/base
    ../../modules/base/openvpn
    ../../modules/apps
    ../../modules/desktop

    ./hardware-configuration.nix
    ./disko.nix
    ./surface.nix
    ./power.nix
    ./lid-wake.nix
    ./face.nix
    ./touch.nix
    ./remote-build.nix
    ./psr.nix
    ./desktop.nix
    ./packages.nix
    ./installer.nix
  ];

  # Two base modules assume the desktop's disks (/mnt/storage, /mnt/archive): the cargo
  # target dir and build limits (build-priority) and the disk-hygiene timers (cleanup).
  # The laptop gets its own versions of the parts that make sense here, below.
  disabledModules = [
    ../../modules/base/cleanup
    ../../modules/base/build-priority.nix
  ];

  nixpkgs.overlays = [
    (import ../../overlays/discord.nix)
    (import ../../overlays/ashd.nix inputs)
  ];

  networking.hostName = hostVars.hostName;
  networking.networkmanager = {
    enable = true;
    wifi.powersave = true;
  };

  # iPhone tethering over the cable: with usbmuxd running, plugging the phone in (Personal
  # Hotspot on, "Trust this computer" once) brings up an ethernet link that NetworkManager
  # prefers over Wi-Fi (metric 100 against 600). That leaves the one Wi-Fi radio free for a
  # LAN without internet. idevicepair (libimobiledevice) is there to check or redo the trust.
  services.usbmuxd.enable = true;
  # The module starts it as `usbmuxd -U usbmux -v`, which forks into the background (checked
  # 2026-12-20 on usbmuxd 1.1.1+date=2025-12-06); a Type=simple unit then counts as finished
  # and systemd kills what is left of it. -f keeps the daemon in the foreground.
  systemd.services.usbmuxd.serviceConfig.ExecStart = lib.mkForce
    "${config.services.usbmuxd.package}/bin/usbmuxd -U ${config.services.usbmuxd.user} -f";
  environment.systemPackages = [ pkgs.libimobiledevice ];

  hardware.graphics.enable = true;
  hardware.bluetooth.enable = true;

  users.users.${hostVars.userName} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "video" "input" "bluetooth" "networkmanager" "docker" ];
    shell = pkgs.zsh;
    # Only for the very first login (greeter, sudo): change it with `passwd` right away.
    initialPassword = "surface";
    openssh.authorizedKeys.keys = [
      # The desktop's key: deploys from Ivant-main (`nixos-rebuild --target-host`, see README).
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFbsTrHW3FsH99mVxfxLalT0OBi/Su9dFg7R7QMHJ/ZD itaruraev44@gmail.com"
      # Mac.pem (~/.ssh/Mac.pem on the desktop and here).
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC8lTVlA7g4l/48Yb4fOPLO86aCMDeYIEvxWSE0lhJsTenOoe3dyKS0DaIugrwjh/DOn/EzmbtKi1LW1kiYsEI47nB+JQKFaeGQhEYM+gqkOyl5qByU95CuvBrlluAZICnnJgH9Uc7oNfwSXj+DZuVQLG1lJe+evS/xnq+uEH1aDNn6Wn/T4onCiKBYQJvyi5viphxv8EvOCwCdjoFbME/W7GyvsXKXYBPHbPmxKcMWlTWky2871xmx7lF3ZYlF1uHhEheT8WFqYuSzuprlWn5vDibpWlkWazr4stCOiNqo9uzCIOXumI9SBVmst2ceaUegV+8yF2KsntVNjTFufim9"
    ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.${hostVars.userName} = {
      home.stateVersion = hostVars.stateVersion;
      # modules/base/zsh.nix points the alias at ~/nix-new#Ivant-main. Here the desktop builds
      # (`pc` is a Host in ~/.ssh/config: the desktop, user vxwwx, key Mac.pem) and the result
      # is copied back; only the switch runs here, so sudo asks for the password once.
      # nixos-rebuild asks for it itself: English layout first (modules/base/sudo-english.zsh).
      programs.zsh.shellAliases.rebuild = lib.mkForce "_ashd_english_layout; nixos-rebuild switch --flake ~/nix-new#${hostVars.hostName} --build-host pc --sudo --ask-sudo-password";
    };
  };

  system.stateVersion = hostVars.stateVersion;

  # Deploys from Ivant-main (`nixos-rebuild --target-host vxwwx@surface --sudo`) copy the
  # closure as vxwwx, and the daemon takes unsigned paths only from trusted users. wheel
  # already has sudo, so this gives it nothing new.
  nix.settings.trusted-users = [ "root" "@wheel" ];

  # Key-only SSH: a laptop goes on foreign networks.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  environment.enableAllTerminfo = true;

  services.tailscale = lib.mkIf (hostVars.tailscale or false) {
    enable = true;
    extraUpFlags = [ "--ssh" ];
    openFirewall = true;
  };
  networking.firewall.trustedInterfaces = lib.mkIf (hostVars.tailscale or false) [ "tailscale0" ];

  # Docker without the desktop's /mnt/archive data root; started on first use of the socket
  # rather than at boot, to spare the battery.
  virtualisation.docker = {
    enable = true;
    enableOnBoot = false;
  };

  # The laptop's share of the disabled base modules: compilers yield to the session, logs and
  # core dumps stay small, and the store collects garbage mid-build when the disk runs low.
  nix.daemonCPUSchedPolicy = "idle";
  systemd.services.nix-daemon.serviceConfig.MemoryHigh = "70%";
  nix.settings = {
    min-free = 5 * 1024 * 1024 * 1024;
    max-free = 15 * 1024 * 1024 * 1024;
  };
  services.journald.extraConfig = ''
    SystemMaxUse=500M
    MaxRetentionSec=1month
  '';
  systemd.coredump.settings.Coredump = {
    MaxUse = "500M";
    KeepFree = "10G";
  };
}
