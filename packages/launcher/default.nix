{ writeShellApplication, rofi, procps }:

writeShellApplication {
  name = "launcher";
  runtimeInputs = [ rofi procps ];
  text = ''
    # toggle: close rofi if it's already open
    if pidof rofi >/dev/null 2>&1; then
      pkill rofi || true
      exit 0
    fi

    case "''${1:-drun}" in
      drun)
        rofi -show drun \
          -theme /etc/xdg/rofi/styles/launcher.rasi
        ;;
      help | --help | -h)
        echo "Usage: launcher [drun]"
        echo "  drun    Application launcher (default)"
        ;;
      *)
        exec "$0" drun
        ;;
    esac
  '';
}
