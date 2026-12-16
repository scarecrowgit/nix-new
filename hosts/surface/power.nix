# Battery, lid and sleep. The desktop never sleeps; this one should.
#
# ashd already does its part: the battery panel reads UPower, quick settings show the
# network through NetworkManager, and the shell locks on logind's PrepareForSleep, so a
# suspended laptop always wakes to the lock screen.
{ ... }:

{
  services.upower = {
    enable = true;
    percentageLow = 15;
    percentageCritical = 7;
    percentageAction = 4;
    criticalPowerAction = "PowerOff";
  };

  # Balanced / power-saver / performance profiles. nixos-hardware's Surface README advises
  # against TLP, and thermald (from the Surface profile) already handles the thermals.
  services.power-profiles-daemon.enable = true;

  # The shared niri config (modules/desktop/niri/input.nix) says `disable-power-key-handling` (on the desktop the key powers
  # off through logind), so logind decides here as well: the key and the lid suspend.
  services.logind.settings.Login = {
    HandlePowerKey = "suspend";
    HandlePowerKeyLongPress = "poweroff";
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "suspend";
    HandleLidSwitchDocked = "ignore";
  };
}
