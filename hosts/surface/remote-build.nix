# Ivant-main builds for this laptop (its side: ../Ivant-main/remote-builder.nix). Every build
# the laptop's nix-daemon runs, `rebuild` and dev builds included, goes to the desktop over
# SSH; what the desktop already has (the linux-surface kernel, ashd) is not rebuilt at all, it
# is just copied back. When the desktop is unreachable, builds run here as before.
#
# The desktop has one address since 2026-12-31, 192.168.77.10: on the home network it is reached
# directly, away from home through tailscale, where the home router routes 192.168.77.0/24 (the
# laptop then needs `sudo tailscale set --accept-routes`). The desktop's own tailscale address
# is not used any more. root's nix-daemon logs in with this laptop's own SSH host key, which
# the desktop accepts for the nix-builder user only.
{ ... }:

let
  desktopAddress = "192.168.77.10";
  # Not an address to connect to any more; `Host pc` in ~/.ssh/config still checks the
  # desktop's host key under this name (HostKeyAlias), so it stays in the known hosts.
  desktopTailscaleIp = "100.105.6.124";
  desktopHostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDieQ7r5YHbU74zb4VmjeTvbZDLO2u2ZiQRGm2R7bNkK";
in
{
  nix.distributedBuilds = true;
  nix.buildMachines = [
    {
      hostName = "ivant-main";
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
    Host ivant-main
      HostName ${desktopAddress}
  '';
  programs.ssh.knownHosts.ivant-main = {
    hostNames = [
      "ivant-main"
      desktopAddress
      desktopTailscaleIp
    ];
    publicKey = desktopHostKey;
  };
}
