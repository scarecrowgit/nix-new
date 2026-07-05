{ pkgs, ... }:

{
  # System-wide zsh + oh-my-zsh (no home-manager needed). Writes /etc/zshrc,
  # so any login shell = zsh picks this up without a per-user ~/.zshrc.
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestions.enable = true;
    syntaxHighlighting.enable = true;

    ohMyZsh = {
      enable = true;
      theme = "robbyrussell";
      plugins = [ "git" "sudo" ];
    };

    # A couple of sane defaults; extend as you like.
    shellAliases = {
      ll = "ls -alh";
      la = "ls -A";
    };
  };

  # zsh must be enabled (above) for it to be a valid login shell.
  users.defaultUserShell = pkgs.zsh;

  environment.systemPackages = [ pkgs.zsh ];
}
