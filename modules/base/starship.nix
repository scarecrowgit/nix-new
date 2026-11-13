{ ... }:
let
  # Static Ash palette. `rice theme apply` may later write a different one; the shell
  # team points STARSHIP_CONFIG at a merged file for that (not done here on purpose).
  palette = {
    primary = "#E0A458";
    secondary = "#C2BEB4";
    tertiary = "#96938B";
    foreground = "#DAD7CF";
    background = "#1B1B19";
    red = "#E07A62";
    green = "#9DBF86";
    yellow = "#E6C25A";
    blue = "#8DB0D6";
    magenta = "#B79AC4";
    cyan = "#86BFB5";
    white = "#DAD7CF";
  };

  settings = {
    add_newline = true;
    command_timeout = 500;
    palette = "rice";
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
in
{
  home-manager.sharedModules = [
    (_: {
      programs.starship = {
        enable = true;
        settings = settings // { palettes.rice = palette; };
      };
    })
  ];
}
