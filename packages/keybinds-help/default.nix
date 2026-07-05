{ writeShellApplication, yad, procps }:

# A yad --list popup showing the vxwm keybindings, in the style of the old
# hyprland `keybinds-yad`. Bound to Super+/ and Super+? in vxwm config.h.
# Pressing the bind again closes it (toggle).
writeShellApplication {
  name = "vxwm-keybinds";
  runtimeInputs = [ yad procps ];
  text = ''
    # Toggle: if a popup is already open, close it and bail.
    if pidof yad >/dev/null 2>&1; then
      pkill yad || true
      exit 0
    fi

    yad \
      --center \
      --title="vxwm Keybinds" \
      --no-buttons \
      --list \
      --width=720 \
      --height=900 \
      --column="Key:" \
      --column="Action:" \
      "Super p"              "Application launcher (dmenu)" \
      "Super Shift Return"   "Launch terminal (kitty)" \
      "Super / , Super ?"    "Show this keybind list" \
      "Super b"              "Toggle bar" \
      "" "" \
      "Super j"              "Focus next window in stack" \
      "Super k"              "Focus previous window in stack" \
      "Alt ← ↑ ↓ →"          "Focus window by direction" \
      "Super Return"         "Swap focused window with master" \
      "Super Shift c"        "Close window" \
      "Super q"              "Toggle floating (enhanced)" \
      "Super Shift space"    "Toggle floating" \
      "Super Shift f"        "Toggle fullscreen" \
      "" "" \
      "Super t"              "Tiled layout" \
      "Super f"              "Floating layout" \
      "Super m"              "Monocle layout" \
      "Super space"          "Cycle to previous layout" \
      "Super i / Super d"    "Increase / decrease master count" \
      "Super h / Super l"    "Shrink / grow master area" \
      "Super - / Super ="    "Decrease / increase gaps" \
      "Super Shift ="        "Reset gaps" \
      "" "" \
      "Super ← ↑ ↓ →"        "Move window (keyboard)" \
      "Super Ctrl ← ↑ ↓ →"   "Resize window (keyboard)" \
      "Super Left-drag"      "Move window (mouse)" \
      "Super Right-drag"     "Resize window (mouse)" \
      "Super Middle-click"   "Toggle floating (mouse)" \
      "" "" \
      "Super 1-9"            "View tag 1-9" \
      "Super Ctrl 1-9"       "Toggle tag 1-9 into view" \
      "Alt 1-9"              "Move window to tag 1-9" \
      "Super Ctrl Shift 1-9" "Toggle window's tag 1-9" \
      "Super Tab"            "View all tags" \
      "Super 0"              "Restore previous tag selection" \
      "Super Shift 0"        "Pin window to all tags" \
      "" "" \
      "Super , / Super ."    "Focus previous / next monitor" \
      "Super Shift , / ."    "Send window to prev / next monitor" \
      "" "" \
      "Super r"              "Reset canvas to home (infinite tags)" \
      "Super Shift ← ↑ ↓ →"  "Pan canvas (infinite tags)" \
      "Super Shift d"        "Center window on canvas" \
      "Super Ctrl z"         "Pin window on canvas" \
      "Super Shift Left-drag" "Pan canvas with mouse" \
      "" "" \
      "Super Shift q"        "Quit vxwm (back to tty)"
  '';
}
