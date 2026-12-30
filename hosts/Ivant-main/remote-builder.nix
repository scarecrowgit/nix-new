# This machine builds for the surface laptop (hosts/surface/remote-build.nix): its nix-daemon
# connects as nix-builder over SSH (to 192.168.77.10, see there) and runs `nix-daemon --stdio` here, so the
# laptop's rebuilds and dev builds compile on this CPU and only the results travel back.
#
# nix-builder is a system user that can do nothing but that: the only key it accepts is the
# laptop's SSH host key (which root's nix-daemon on the laptop uses), forced to the daemon
# command with no shell, forwarding or tty. It is trusted by this nix-daemon because a remote
# builder has to add the laptop's derivations and inputs to this store. The interactive user
# (vxwwx) is not touched.
{ config, ... }:

let
  surfaceHostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEtYYZ4RCPt7QTiTixDbvVpCi1IFrU1y1U9wqVB1Ep4Q root@surface";
in
{
  users.groups.nix-builder = { };
  users.users.nix-builder = {
    isSystemUser = true;
    group = "nix-builder";
    description = "Remote nix builds for the surface laptop";
    # sshd runs the forced command through the user's shell.
    useDefaultShell = true;
    openssh.authorizedKeys.keys = [
      ''command="${config.nix.package}/bin/nix-daemon --stdio",restrict ${surfaceHostKey}''
    ];
  };

  nix.settings.trusted-users = [ "nix-builder" ];

  # One derivation may use 12 of the 16 threads (default 6, modules/base/build-priority.nix):
  # single big builds, like the linux-surface kernel, are what the laptop waits on. Builds
  # stay SCHED_IDLE, so the session keeps its share.
  nix.settings.cores = 12;
}
