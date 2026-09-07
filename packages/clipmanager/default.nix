{ writeShellApplication, rofi, haskellPackages, procps }:

writeShellApplication {
  name = "clipmanager";
  runtimeInputs = [ rofi procps ];
  text = ''
    # toggle: close rofi if it's already open
    if pidof rofi >/dev/null 2>&1; then
      pkill rofi || true
      exit 0
    fi

    # selecting an entry copies it back to the clipboard via greenclip
    rofi -modi "clipboard:${haskellPackages.greenclip}/bin/greenclip print" \
      -show clipboard \
      -run-command '{cmd}' \
      -theme /etc/xdg/rofi/styles/clipboard.rasi
  '';
}
