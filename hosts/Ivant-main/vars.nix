{
  hostName = "Ivant-main";
  userName = "vxwwx";
  timeZone = "Asia/Tbilisi";
  locale = "en_GB.UTF-8";
  stateVersion = "25.05";
  videoDrivers = [ "amdgpu" ];
  kbdLayouts = [ "us" "ru" ];
  xkbOptions = "grp:ctrl_space_toggle";
  terminal = "kitty";
  browser = "zen-twilight";
  fileManager = "fm";
  # Connector -> mode. One 1920x1080@180 monitor on DP-2.
  outputs = {
    "DP-2" = { mode = "1920x1080@180"; };
  };
  tailscale = true;
}
