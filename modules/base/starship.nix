{ ... }:
{
  home-manager.sharedModules = [
    (_: {
      programs.starship = {
        enable = true;
        settings = {
          add_newline = true;
          command_timeout = 500;
          palette = "monochrome";

          palettes.monochrome = {
            rosewater = "#c9b890";
            flamingo  = "#B7A699";
            pink      = "#ACA097";
            mauve     = "#c9b890";
            red       = "#978479";
            maroon    = "#978479";
            peach     = "#CB9779";
            yellow    = "#CB9779";
            green     = "#AC8B7A";
            teal      = "#ACA097";
            sky       = "#c5c3c2";
            sapphire  = "#B7A699";
            blue      = "#AF9789";
            lavender  = "#B7A699";
            text      = "#c5c3c2";
            subtext1  = "#978479";
            subtext0  = "#6f615b";
            overlay2  = "#6f615b";
            overlay1  = "#6f615b";
            overlay0  = "#6f615b";
            surface2  = "#444444";
            surface1  = "#444444";
            surface0  = "#241a14";
            base      = "#19120e";
            mantle    = "#19120e";
            crust     = "#0e0b08";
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
