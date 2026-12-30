# Lets the home router wake the desktop from power-off with a magic packet:
#   ssh root@asus-openwrt 'etherwake -i br-lan d8:5e:d3:6d:a1:44'
# The BIOS has to allow it as well (ErP off).
#
# Not `networking.interfaces.eno1.wakeOnLan`: its link file matches the name eno1, while at boot
# the card is still called eth0. A link file of our own replaces systemd's 99-default.link for
# this card, so the naming policy is repeated here to keep the name eno1.
{ ... }:

{
  systemd.network.links."10-lan" = {
    matchConfig.PermanentMACAddress = "d8:5e:d3:6d:a1:44";
    linkConfig = {
      NamePolicy = "keep kernel database onboard slot path";
      AlternativeNamesPolicy = "database onboard slot path mac";
      MACAddressPolicy = "persistent";
      WakeOnLan = "magic";
    };
  };
}
