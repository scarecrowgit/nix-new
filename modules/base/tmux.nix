{ pkgs, ... }:

let
  # Start (or reuse) a detached tmux session running `claude remote-control` for the current
  # directory, so the session survives closing the shell. Connect from claude.ai/code or the app.
  claude-rc = pkgs.writeShellScriptBin "claude-rc" ''
    set -euo pipefail
    dir="$(pwd -P)"
    base="''${dir##*/}"
    name="claude-rc-''${base//[^A-Za-z0-9_-]/_}"
    if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      spawn="''${CLAUDE_RC_SPAWN:-worktree}"
    else
      spawn="''${CLAUDE_RC_SPAWN:-same-dir}"
    fi
    mode="''${CLAUDE_RC_PERMISSION_MODE:-acceptEdits}"

    if ${pkgs.tmux}/bin/tmux has-session -t "=$name" 2>/dev/null; then
      echo "already running: tmux session $name"
    else
      ${pkgs.tmux}/bin/tmux new-session -d -s "$name" -c "$dir" \
        "claude remote-control --name '$base' --spawn $spawn --permission-mode $mode; echo; echo \"remote-control exited (\$?)\"; exec \$SHELL"
      echo "started tmux session $name (spawn=$spawn, permission-mode=$mode)"
    fi
    echo "attach: tmux attach -t $name    detach: Ctrl-b d    stop: tmux kill-session -t $name"
  '';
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

      home.packages = [ claude-rc ];
    })
  ];
}
