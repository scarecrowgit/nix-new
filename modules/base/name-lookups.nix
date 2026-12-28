# nsncd answers the user and group lookups of every program, with 8 workers. It also answered
# their host name lookups, and those can hang: after a resume the only resolver in
# /etc/resolv.conf (tailscale's 100.100.100.100) has no upstream for about ten seconds while
# Wi-Fi comes back. Eight hanging host lookups took all workers, and every user lookup then
# waited for glibc's 5 s nscd timeout: the lock screen stood still for 7 s after the face was
# recognised (pam_unix's account check asks twice), 2026-12-28.
#
# Host lookups are left to the program that asks (nsncd closes the request at once, glibc does
# the lookup itself: /etc/hosts, the own host name and DNS all work that way, tried on the
# laptop), so a slow resolver can no longer keep user lookups waiting.
{ lib, config, ... }:

{
  systemd.services.nscd.environment = lib.mkIf config.services.nscd.enableNsncd {
    NSNCD_IGNORE_HOSTS = "true";
  };
}
