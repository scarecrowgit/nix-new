{ config, lib, ... }:

let
  riceShell = lib.attrByPath [ "rice" "shell" "enable" ] false config;
in
{
  home-manager.sharedModules = [
    (_: {
      programs.tmux = {
        enable = true;
        terminal = "tmux-256color";
        historyLimit = 100000;
        escapeTime = 10;
        baseIndex = 1;
        mouse = true;
        clock24 = true;
        extraConfig = ''
          set -as terminal-features ",xterm-kitty:RGB"
          set -g set-clipboard on
          set -g renumber-windows on
        '';
      };

      # Start (or reuse) a detached tmux session running `claude remote-control` for the
      # current directory, so it survives closing the shell. Implemented by the rice CLI
      # (was the bash script `claude-rc`); `rice` is on PATH only when rice.shell.enable.
      programs.zsh.shellAliases = lib.mkIf riceShell { claude-rc = "rice claude-rc"; };
    })
  ];
}
