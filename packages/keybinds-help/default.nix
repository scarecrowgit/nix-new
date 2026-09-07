{ writeShellApplication, yad, procps }:

writeShellApplication {
  name = "vxwm-keybinds";
  runtimeInputs = [ yad procps ];
  text = ''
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
      "Super a / space / p"   "Application launcher (rofi drun)" \
      "Super v"               "Clipboard history" \
      "Super e"               "File manager (thunar)" \
      "Super Return"          "Launch terminal (kitty)" \
      "Super t"               "Launch browser (firefox)" \
      "Super Shift Return"    "Launch terminal (kitty)" \
      "Super / , Super ?"     "Show this keybind list" \
      "Super b"               "Toggle bar" \
      "" "" \
      "Super ← ↑ ↓ →"         "Focus window by direction" \
      "Super h/j/k/l"         "Focus window by direction" \
      "Alt ← ↑ ↓ →"           "Focus window by direction" \
      "Super Shift Ctrl ← ↑ ↓ →"   "Move window in tiled layout" \
      "Super Shift Ctrl h/j/k/l"   "Move window in tiled layout" \
      "Super Tab"             "Focus next window in stack" \
      "Super Shift Tab"       "Focus previous window in stack" \
      "Super Shift j/k"       "Focus next/prev in stack" \
      "Super Ctrl Return"     "Swap focused window with master" \
      "" "" \
      "Super q"               "Close window" \
      "Super Shift c"         "Close window" \
      "Super Alt F4"          "Force close window" \
      "Super w"               "Toggle floating" \
      "Super Shift space"     "Toggle floating" \
      "Super Shift f"         "Toggle fullscreen" \
      "Alt Return"            "Toggle fullscreen" \
      "Super Alt l"           "Lock screen" \
      "" "" \
      "Super f"               "Floating layout" \
      "Super Ctrl t"          "Tiled layout" \
      "Super m"               "Monocle layout" \
      "Super Ctrl space"      "Cycle layout" \
      "Super i / Super d"     "Increase / decrease master count" \
      "Super Ctrl h / Super Ctrl l"  "Shrink / grow master area" \
      "Super - / Super ="     "Decrease / increase gaps" \
      "Super Shift ="         "Reset gaps" \
      "" "" \
      "Super Ctrl ← ↑ ↓ →"    "Resize window" \
      "Super Left-drag"       "Move window (mouse)" \
      "Super Right-drag"      "Resize window (mouse)" \
      "Super Middle-click"    "Toggle floating (mouse)" \
      "" "" \
      "Super 1-9"             "View tag 1-9" \
      "Super Shift 1-9"       "Move window to tag 1-9" \
      "Super Ctrl 1-9"        "Toggle tag 1-9 into view" \
      "Super Ctrl Shift 1-9"  "Toggle window's tag 1-9" \
      "Super 0"               "View all tags" \
      "Super Shift 0"         "Move window to all tags" \
      "" "" \
      "Super , / Super ."     "Focus previous / next monitor" \
      "Super Shift , / ."     "Send window to prev / next monitor" \
      "" "" \
      "Super r"               "Reset canvas to home (infinite tags)" \
      "Super Shift ← ↑ ↓ →"   "Pan canvas (infinite tags)" \
      "Super Shift d"         "Center window on canvas" \
      "Super Ctrl z"          "Pin window on canvas" \
      "Super Shift Left-drag" "Pan canvas with mouse" \
      "" "" \
      "Super Delete"          "Quit vxwm (back to tty)" \
      "Super Backspace"       "Quit vxwm (back to tty)" \
      "Super Shift q"         "Quit vxwm (back to tty)"
  '';
}
