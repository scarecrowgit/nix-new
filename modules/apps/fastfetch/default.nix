# fastfetch as on screens 08 and 09 of the "Lumen — terminal" board: a prism whose five rays end
# at the five groups of facts. `fastfetch` draws it as a picture (kitty), and
# `fastfetch -c ~/.config/fastfetch/text.jsonc` in line characters, which is also what a
# terminal without kitty's graphics gets.
{ inputs, lib, pkgs, ... }:

let
  white = "38;2;255;255;255";
  code = "38;2;212;212;212";
  subtle = "38;2;128;128;128";
  rays = {
    violet = "38;2;155;135;245";
    blue = "38;2;91;157;255";
    teal = "38;2;79;209;181";
    amber = "38;2;242;193;78";
    coral = "38;2;255;107;91";
  };

  # Twice the size of the 42 x 19 cells it covers on the laptop's screen (scale 1.5)
  prism = pkgs.runCommand "fastfetch-prism.png" { nativeBuildInputs = [ pkgs.librsvg ]; } ''
    rsvg-convert --zoom 2 ${./prism.svg} -o $out
  '';

  # The first fact of a group has the dot its ray ends in and stands out; the others are quiet.
  head = ray: key: module: module // {
    key = "{#${ray}}●{#${subtle}} ${key}";
    outputColor = "1;${white}";
  };
  fact = key: module: module // {
    key = "  ${key}";
  };
  run = name: text: {
    type = "command";
    text = "${pkgs.writeShellScript "fastfetch-${name}" text}";
  };

  # kitty names its font by the PostScript name, "GeistMono-Regular"; fontconfig knows the
  # family. The script always prints something: a missing row would move the groups below it
  # away from their rays.
  terminalFont = (run "terminal-font" ''
    if [ "$TERM" = xterm-kitty ]; then
      while IFS=': ' read -r key value; do
        case "$key" in font_family) name=$value ;; font_size) size=$value ;; esac
      done < <(${pkgs.kitty}/bin/kitten query-terminal --wait-for 1 font_family font_size 2>/dev/null)
    fi
    if [ -n "$name" ]; then
      family=$(${pkgs.fontconfig}/bin/fc-list ":postscriptname=$name" family | head -n 1)
    else
      family=$(${pkgs.fontconfig}/bin/fc-match -f '%{family}' monospace)
    fi
    family=''${family%%,*}
    echo "''${family:-$name}''${size:+ ''${size%.0}}"
  '') // { parallel = false; }; # it talks to the terminal, and so does fastfetch

  # The shell's font is a token of the current ashd theme; fastfetch reads only GTK and Qt
  tokens = builtins.fromJSON (builtins.readFile "${inputs.ashd}/ashd/tokens/tokens.json");
  interfaceFont = run "interface-font" ''
    state="''${ASHD_STATE_DIR:-''${XDG_STATE_HOME:-$HOME/.local/state}/ashd}"
    case "$(cat "$state/theme" 2>/dev/null)" in
    ${lib.concatStrings (lib.mapAttrsToList (name: theme: ''
      ${name}) echo "${theme.font.sans}" ;;
    '') tokens.themes)}
      *) ${pkgs.fontconfig}/bin/fc-match -f '%{family[0]}' sans-serif ;;
    esac
  '';

  # "11th Gen Intel(R) Core(TM) i7-1185G7 @ 3.00GHz" -> "Intel Core i7-1185G7"
  processor = run "processor" ''
    ${pkgs.gnused}/bin/sed -n '/^model name/{s/.*: //;s/([RTM]*)//g;s/^[0-9]*th Gen //;s/ @.*//;s/ [0-9]*-Core Processor.*//;p;q}' /proc/cpuinfo
  '';

  modules = [
    "break"
    (head rays.violet "system" { type = "os"; format = "{name} {version-id}"; })
    (fact "kernel" { type = "kernel"; format = "{release}"; })
    (fact "uptime" { type = "uptime"; })
    "break"
    (head rays.blue "desktop" { type = "wm"; format = "{pretty-name}"; })
    (fact "shell" { type = "shell"; format = "{pretty-name} {version}"; })
    (fact "terminal" { type = "terminal"; format = "{pretty-name} {version}"; })
    "break"
    (head rays.teal "type" terminalFont)
    (fact "interface" interfaceFont)
    (fact "cursor" { type = "cursor"; format = "{theme} {size}"; })
    "break"
    (head rays.amber "machine" { type = "host"; format = "{name}"; })
    (fact "processor" processor)
    (fact "memory" { type = "memory"; format = "{used} of {total}"; })
    "break"
    (head rays.coral "storage" { type = "disk"; folders = "/"; format = "{size-used} of {size-total}"; })
    (fact "battery" { type = "battery"; format = "{capacity}, {status}"; })
    (fact "graphics" { type = "gpu"; format = "{vendor} {name}"; })
  ];

  config = logo: builtins.toJSON {
    "$schema" = "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json";
    logo = {
      # the facts start one row below the command, and the logo with them
      padding = { top = 1; left = 2; right = 0; };
    } // logo;
    display = {
      separator = "";
      key.width = 16;
      color = { keys = subtle; output = code; };
      percent.color = { green = code; yellow = code; red = code; };
    };
    inherit modules;
  };
in
{
  home-manager.sharedModules = [
    (_: {
      xdg.configFile."fastfetch/config.jsonc".text = config {
        type = "kitty-direct";
        source = "${prism}";
        width = 42;
        height = 19;
      };
      xdg.configFile."fastfetch/text.jsonc".text = config {
        type = "file";
        source = "${./prism.txt}";
        color = {
          "1" = white;
          "2" = subtle;
          "3" = rays.violet;
          "4" = rays.blue;
          "5" = rays.teal;
          "6" = rays.amber;
          "7" = rays.coral;
        };
      };
      programs.zsh.initContent = ''
        # The picture needs kitty's graphics; anything else, tmux included, gets the text logo
        fastfetch() {
          if (( $# == 0 )) && [[ $TERM != xterm-kitty ]]; then
            command fastfetch -c "''${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch/text.jsonc"
          else
            command fastfetch "$@"
          fi
        }
      '';
    })
  ];
}
