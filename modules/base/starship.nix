{ pkgs, ... }:
let
  toml = pkgs.formats.toml { };

  # Colors come from iNiR's generated ~/.config/starship/ii-palette.toml
  # ([palettes.ii]); this monochrome set is used until/unless iNiR writes it.
  fallbackPalette = {
    primary = "#c9b890";
    secondary = "#B7A699";
    tertiary = "#ACA097";
    foreground = "#c5c3c2";
    background = "#19120e";
    red = "#978479";
    green = "#AC8B7A";
    yellow = "#CB9779";
    blue = "#AF9789";
    magenta = "#ACA097";
    cyan = "#ACA097";
    white = "#c5c3c2";
  };

  settings = {
    add_newline = true;
    command_timeout = 500;
    palette = "ii";
    format = ''
      [┌───────────────────────────────────────────────────>](bold primary)
      [│](bold primary)$directory$git_branch$git_status$python$kubernetes$rust$golang$docker_context$nix_shell
      [└─>](bold primary) '';
    character = {
      success_symbol = "[➜](bold primary)";
      error_symbol = "[✗](bold red)";
    };
    directory = {
      truncation_length = 3;
      truncate_to_repo = true;
      format = "[$path]($style)[$read_only]($read_only_style) ";
      style = "bold foreground";
      read_only = " 🔒";
      truncation_symbol = "…/";
    };
    git_branch = {
      symbol = "🌱 ";
      format = "on [$symbol$branch]($style) ";
      style = "bold primary";
    };
    git_status = {
      format = ''([\[$all_status$ahead_behind\]]($style) )'';
      style = "bold yellow";
      conflicted = "🏳";
      ahead = "⇡\${count}";
      behind = "⇣\${count}";
      diverged = "⇕⇡\${ahead_count}⇣\${behind_count}";
      untracked = "🤷";
      stashed = "📦";
      modified = "📝";
      staged = ''[++\($count\)](green)'';
      renamed = "👅";
      deleted = "🗑";
    };
    python = {
      symbol = "🐍 ";
      format = ''via [$\{symbol}$\{pyenv_prefix}($\{version} )(\($virtualenv\) )]($style)'';
      style = "bold yellow";
      pyenv_version_name = false;
    };
    nodejs.disabled = true;
    kubernetes = {
      symbol = "☸ ";
      format = ''via [$symbol$context( \($namespace\))]($style) '';
      style = "bold blue";
      disabled = false;
    };
    rust = {
      symbol = "🦀 ";
      format = "via [$symbol($version )]($style)";
      style = "bold yellow";
    };
    golang = {
      symbol = "🐹 ";
      format = "via [$symbol($version )]($style)";
      style = "bold cyan";
    };
    docker_context = {
      symbol = "🐳 ";
      format = "via [$symbol$context]($style) ";
      style = "bold blue";
      only_with_files = true;
    };
    cmd_duration = {
      min_time = 500;
      format = "took [$duration]($style) ";
      style = "bold yellow";
    };
    nix_shell = {
      symbol = "❄️ ";
      format = "[$symbol]($style)";
      style = "bold blue";
    };
  };

  # Starship can't include files, so interactive zsh points STARSHIP_CONFIG at a
  # cached merge of these settings and iNiR's palette, rebuilt when either changes.
  # ~/.config/starship.toml keeps the full config with the fallback palette.
  baseConfig = toml.generate "starship-base.toml" settings;
  fallbackConfig = toml.generate "starship-palette-fallback.toml" { palettes.ii = fallbackPalette; };
in
{
  home-manager.sharedModules = [
    (_: {
      programs.starship = {
        enable = true;
        settings = settings // { palettes.ii = fallbackPalette; };
      };

      programs.zsh.initContent = ''
        export STARSHIP_CONFIG="''${XDG_CACHE_HOME:-$HOME/.cache}/starship/inir.toml"
        _inir_starship_sync() {
          local base=${baseConfig} pal=$HOME/.config/starship/ii-palette.toml first=""
          [[ -f $pal ]] || pal=${fallbackConfig}
          [[ -f $STARSHIP_CONFIG ]] && read -r first < $STARSHIP_CONFIG
          [[ $first == "# $base" && $STARSHIP_CONFIG -nt $pal ]] && return
          mkdir -p ''${STARSHIP_CONFIG:h}
          print -r -- "# $base"$'\n'"$(<$base)"$'\n\n'"$(<$pal)" > $STARSHIP_CONFIG.tmp \
            && mv -f $STARSHIP_CONFIG.tmp $STARSHIP_CONFIG
        }
        autoload -Uz add-zsh-hook
        add-zsh-hook precmd _inir_starship_sync
        _inir_starship_sync
      '';
    })
  ];
}
