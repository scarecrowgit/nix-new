{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    firefox
    kitty
    opencode
    (callPackage ../../packages/claude-code { })
  ];
}
