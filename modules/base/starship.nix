{ ... }:
{
  home-manager.sharedModules = [
    (_: {
      programs.starship = {
        enable = true;
        settings = {
          add_newline = true;
          command_timeout = 500;
          palette = "catppuccin_mocha";

          palettes.catppuccin_mocha = {
            rosewater = "#f5e0dc";
            flamingo  = "#f2cdcd";
            pink      = "#f5c2e7";
            mauve     = "#cba6f7";
            red       = "#f38ba8";
            maroon    = "#eba0ac";
            peach     = "#fab387";
            yellow    = "#f9e2af";
            green     = "#a6e3a1";
            teal      = "#94e2d5";
            sky       = "#89dceb";
            sapphire  = "#74c7ec";
            blue      = "#89b4fa";
            lavender  = "#b4befe";
            text      = "#cdd6f4";
            subtext1  = "#bac2de";
            subtext0  = "#a6adc8";
            overlay2  = "#9399b2";
            overlay1  = "#7f849c";
            overlay0  = "#6c7086";
            surface2  = "#585b70";
            surface1  = "#45475a";
            surface0  = "#313244";
            base      = "#1e1e2e";
            mantle    = "#181825";
            crust     = "#11111b";
          };

          format = ''
            [┌───────────────────────────────────────────────────>](bold mauve)
            [│](bold mauve)$directory$git_branch$git_status$python$kubernetes$rust$golang$docker_context$nix_shell
            [└─>](bold mauve) '';
          character = {
            success_symbol = "[➜](bold mauve)";
            error_symbol = "[✗](bold red)";
          };
          directory = {
            truncation_length = 3;
            truncate_to_repo = true;
            format = "[$path]($style)[$read_only]($read_only_style) ";
            style = "bold sky";
            read_only = " 🔒";
            truncation_symbol = "…/";
          };
          git_branch = {
            symbol = "🌱 ";
            format = "on [$symbol$branch]($style) ";
            style = "bold mauve";
          };
          git_status = {
            format = ''([\[$all_status$ahead_behind\]]($style) )'';
            style = "bold peach";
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
            style = "bold sapphire";
            disabled = false;
          };
          rust = {
            symbol = "🦀 ";
            format = "via [$symbol($version )]($style)";
            style = "bold peach";
          };
          golang = {
            symbol = "🐹 ";
            format = "via [$symbol($version )]($style)";
            style = "bold teal";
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
      };
    })
  ];
}
