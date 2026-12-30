# abyss builds for this laptop (its side: ../abyss/remote-builder.nix). Every build
# the laptop's nix-daemon runs, `rebuild` and dev builds included, goes to the desktop over
# SSH; what the desktop already has (the linux-surface kernel, ashd) is not rebuilt at all, it
# is just copied back. When the desktop is unreachable, builds run here as before.
#
# The connection goes to the desktop's fixed address on the home network. Away from home that
# network is reached over tailscale through the router (./home-lan.nix); the laptop needs
# `sudo tailscale up` once. root's nix-daemon logs in with this
# laptop's own SSH host key, which the desktop accepts for the nix-builder user only.
{ ... }:

let
  # Reserved for the desktop in the router's DHCP.
  desktopIp = "192.168.77.10";
  desktopHostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDieQ7r5YHbU74zb4VmjeTvbZDLO2u2ZiQRGm2R7bNkK";
in
{
  nix.distributedBuilds = true;
  nix.buildMachines = [
    {
      hostName = "abyss";
      sshUser = "nix-builder";
      sshKey = "/etc/ssh/ssh_host_ed25519_key";
      protocol = "ssh-ng";
      system = "x86_64-linux";
      # The desktop's own limits apply on its side (max-jobs 4, cores 12).
      maxJobs = 4;
      speedFactor = 4;
      supportedFeatures = [ "big-parallel" "nixos-test" "benchmark" ];
    }
  ];
  nix.settings = {
    # The desktop fetches from cache.nixos.org itself instead of going through the laptop.
    builders-use-substitutes = true;
    # Local slots only for what cannot go to the desktop (or when it is offline).
    max-jobs = 2;
  };

  programs.ssh.extraConfig = ''
    Host abyss
      HostName ${desktopIp}
  '';
  programs.ssh.knownHosts.abyss = {
    # 100.105.6.124 is its tailscale address, for when tailscale runs there too.
    hostNames = [ "abyss" desktopIp "100.105.6.124" ];
    publicKey = desktopHostKey;
  };
}
