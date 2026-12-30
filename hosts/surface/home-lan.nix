# The home network (192.168.77.0/24) from anywhere. Its router, asus-openwrt, is on the tailnet
# and advertises the network there, so the machines at home need no tailscale of their own. The
# route has to be approved in the tailscale admin console once.
{
  lib,
  pkgs,
  hostVars,
  ...
}:

lib.mkIf (hostVars.tailscale or false) {
  services.tailscale = {
    # Linux ignores advertised routes unless told otherwise.
    extraSetFlags = [ "--accept-routes" ];
    useRoutingFeatures = "client";
  };

  # Tailscale's own table is looked up (rule 5270) before the main one, so at home the traffic
  # to the desktop would take the detour through the router's tailscale. This rule comes first
  # and answers only from the main table's real networks (its default route is skipped): a
  # network this laptop is connected to is reached directly, everything else goes on as before.
  systemd.services.local-networks-first = {
    description = "Directly connected networks before tailscale routes";
    wantedBy = [ "multi-user.target" ];
    before = [ "tailscaled.service" ];
    path = [ pkgs.iproute2 ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ip -4 rule del priority 5200 2>/dev/null || true
      ip -4 rule add priority 5200 lookup main suppress_prefixlength 0
    '';
    preStop = "ip -4 rule del priority 5200 || true";
  };
}
