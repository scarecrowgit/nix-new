{ pkgs, ... }:

{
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

    shellAliases = {
      ll = "ls -alh";
      la = "ls -A";
    };
  };

  users.defaultUserShell = pkgs.zsh;

  environment.systemPackages = [ pkgs.zsh ];
}
