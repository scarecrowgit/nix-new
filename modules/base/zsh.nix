{ inputs, pkgs, config, ... }:

let
  self = inputs.self;
in
{
  programs.zsh.enable = true;

  home-manager.sharedModules = [
    (
      { config, ... }:
      {
        programs.zsh = {
          enable = true;
          autosuggestion.enable = false;
          syntaxHighlighting.enable = false;
          enableCompletion = false;
          history.size = 100000;
          history.path = "${config.xdg.dataHome}/zsh/history";
          dotDir = "${config.xdg.configHome}/zsh";
          plugins = [
            {
              name = "nix-zsh-completions";
              src = pkgs.nix-zsh-completions;
            }
          ];
          initContent = ''
            fpath=(${pkgs.nix-zsh-completions}/share/zsh/site-functions $fpath)

            source ${pkgs.zsh-defer}/share/zsh-defer/zsh-defer.plugin.zsh

            zsh-defer -c 'autoload -Uz compinit && compinit -C'
            zsh-defer -c 'source ${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh'
            zsh-defer -c 'source ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh; ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#6c7086"'
            zsh-defer -c 'source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh'
            zsh-defer -c 'source ${pkgs.zsh-history-substring-search}/share/zsh-history-substring-search/zsh-history-substring-search.zsh; bindkey "^[[A" history-substring-search-up; bindkey "^[[B" history-substring-search-down'
            zsh-defer -c 'eval "$(direnv hook zsh)"' 2>/dev/null
            zsh-defer -c 'eval "$(zoxide init zsh)"' 2>/dev/null

            sudo-command-line() {
              [[ -z $BUFFER ]] && zle up-history
              if [[ $BUFFER == sudo\ * ]]; then
                LBUFFER="''${LBUFFER#sudo }"
              else
                LBUFFER="sudo $LBUFFER"
              fi
            }
            zle -N sudo-command-line
            bindkey '\e\e' sudo-command-line

            bindkey '^a' beginning-of-line
            bindkey '^e' end-of-line
            bindkey '^[[1;5D' beginning-of-line
            bindkey '^[[1;5C' end-of-line
            forward-3-chars() { zle forward-char; zle forward-char; zle forward-char }
            backward-3-chars() { zle backward-char; zle backward-char; zle backward-char }
            zle -N forward-3-chars
            zle -N backward-3-chars
            bindkey '^[[1;2D' backward-3-chars
            bindkey '^[[1;2C' forward-3-chars

            unsetopt menu_complete
            unsetopt flowcontrol

            setopt prompt_subst
            setopt always_to_end
            setopt append_history
            setopt auto_menu
            setopt complete_in_word
            setopt extended_history
            setopt hist_expire_dups_first
            setopt hist_ignore_dups
            setopt hist_ignore_space
            setopt hist_verify
            setopt inc_append_history
            setopt share_history

            # ---- Catppuccin Mocha syntax highlight styles ----
            typeset -A ZSH_HIGHLIGHT_STYLES
            ZSH_HIGHLIGHT_STYLES[comment]='fg=#6c7086,italic'
            ZSH_HIGHLIGHT_STYLES[alias]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[suffix-alias]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[global-alias]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[function]='fg=#89b4fa'
            ZSH_HIGHLIGHT_STYLES[command]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[precommand]='fg=#a6e3a1,italic'
            ZSH_HIGHLIGHT_STYLES[autodirectory]='fg=#fab387,italic'
            ZSH_HIGHLIGHT_STYLES[single-hyphen-option]='fg=#fab387'
            ZSH_HIGHLIGHT_STYLES[double-hyphen-option]='fg=#fab387'
            ZSH_HIGHLIGHT_STYLES[back-quoted-argument]='fg=#cba6f7'
            ZSH_HIGHLIGHT_STYLES[builtin]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[reserved-word]='fg=#cba6f7'
            ZSH_HIGHLIGHT_STYLES[commandseparator]='fg=#cba6f7'
            ZSH_HIGHLIGHT_STYLES[command-substitution-delimiter]='fg=#cdd6f4'
            ZSH_HIGHLIGHT_STYLES[back-quoted-argument-delimiter]='fg=#cba6f7'
            ZSH_HIGHLIGHT_STYLES[back-double-quoted-argument]='fg=#fab387'
            ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument]='fg=#cdd6f4'
            ZSH_HIGHLIGHT_STYLES[dollar-double-quoted-argument]='fg=#cdd6f4'
            ZSH_HIGHLIGHT_STYLES[assign]='fg=#cdd6f4'
            ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=#f38ba8'
            ZSH_HIGHLIGHT_STYLES[path]='fg=#cdd6f4,underline'
            ZSH_HIGHLIGHT_STYLES[path_pathseparator]='fg=#cba6f7,underline'
            ZSH_HIGHLIGHT_STYLES[globbing]='fg=#f9e2af'
            ZSH_HIGHLIGHT_STYLES[history-expansion]='fg=#cba6f7'
            ZSH_HIGHLIGHT_STYLES[back-quoted-argument-unclosed]='fg=#f38ba8'
            ZSH_HIGHLIGHT_STYLES[single-quoted-argument-unclosed]='fg=#f38ba8'
            ZSH_HIGHLIGHT_STYLES[double-quoted-argument-unclosed]='fg=#f38ba8'
            ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument-unclosed]='fg=#f38ba8'
            ZSH_HIGHLIGHT_STYLES[redirection]='fg=#fab387'
            ZSH_HIGHLIGHT_STYLES[arg0]='fg=#a6e3a1'
            ZSH_HIGHLIGHT_STYLES[default]='fg=#cdd6f4'

            zsh-defer -c '
              zstyle ":completion:*" menu select
              zstyle ":completion:*" list-colors "''${(s.:.)LS_COLORS}"
              zstyle ":completion:*" verbose yes
              zstyle ":completion:*:descriptions" format "%F{#cba6f7}-- %d --%f"
              zstyle ":completion:*:messages" format "%F{#89b4fa}-- %d --%f"
              zstyle ":completion:*:warnings" format "%F{#f38ba8}-- no matches found --%f"
              zstyle ":completion:*" group-name ""
              zstyle ":completion:*:*:-command-:*:*" group-order aliases builtins functions commands
              zstyle ":completion:*" matcher-list "m:{a-zA-Z}={A-Za-z}" "r:|[._-]=* r:|=*" "l:|=* r:|=*"
              zstyle ":completion:*" extra-verbose yes
              zstyle ":completion:*" use-cache on
              zstyle ":completion:*" cache-path "$XDG_CACHE_HOME/zsh/.zcompcache"
              zstyle ":completion:*" file-list all
              zstyle ":completion:*:options" description yes
              zstyle ":completion:*:options" auto-description "%d"
            '
          '';
          envExtra = ''
            export EDITOR="nvim"
            export VISUAL="nvim"
            export GNUPGHOME="$HOME/.private/gnupg"

            export XMONAD_CONFIG_DIR="''${XDG_CONFIG_HOME:-$HOME/.config}/xmonad"
            export XMONAD_DATA_DIR="''${XDG_DATA_HOME:-$HOME/.local/share}/xmonad"
            export XMONAD_CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/xmonad"

            export FZF_DEFAULT_OPTS=" \
            --color=bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#f38ba8 \
            --color=fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc \
            --color=marker:#a6e3a1,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8"
          '';
          shellGlobalAliases = {
            UUID = "$(uuidgen | tr -d \\n)";
            G = "| grep";
          };
          shellAliases = {
            ".." = "cd ..";
            "..." = "cd ../..";
            lf = ''
                {
                  tmp="$(mktemp)"
                  command lf -last-dir-path="$tmp" "$@"
                  if [ -f "$tmp" ]; then
                      dir="$(cat "$tmp")"
                      rm -f "$tmp"
                      if [ -d "$dir" ]; then
                          if [ "$dir" != "$(pwd)" ]; then
                              cd "$dir"
                          fi
                      fi
                  fi
                }
            '';
            cls = "clear";
            tml = "tmux list-sessions";
            tma = "tmux attach";
            l = "${pkgs.eza}/bin/eza -lh  --icons=auto";
            ls = "${pkgs.eza}/bin/eza -1   --icons=auto";
            ll = "${pkgs.eza}/bin/eza -lha --icons=auto --sort=name --group-directories-first";
            la = "${pkgs.eza}/bin/eza -la  --icons=auto";
            ld = "${pkgs.eza}/bin/eza -lhD --icons=auto";
            tree = "${pkgs.eza}/bin/eza --icons=auto --tree";
            v = "nvim";
            vim = "nvim";
            nv = "nvim";
            vc = "code --disable-gpu";
            cp = "cp -iv";
            mv = "mv -iv";
            rm = "rm -vI";
            bc = "bc -ql";
            mkd = "mkdir -pv";
            grep = "grep --color=always";

            wttr = "curl wttr.in/Batumi";

            g   = "git";
            gs  = "git status";
            ga  = "git add";
            gc  = "git commit";
            gp  = "git push";
            gl  = "git log";
            gd  = "git diff";
            gco = "git checkout";
            gb  = "git branch";

            rebuild = "sudo nixos-rebuild switch --flake ~/nix-new#Ivant-main";
            update  = "nix flake update";
            clean   = "sudo nix-collect-garbage -d";
            list-gens = "nixos-rebuild list-generations";
            update-input = "nix flake update $@";
          };
        };
      }
    )
  ];
}
