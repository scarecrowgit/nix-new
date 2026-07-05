{ pkgs, lib, ... }:

let
  kimi-code = pkgs.callPackage ../../packages/kimi-code { };
in

{
  environment.systemPackages = with pkgs; [
    firefox
    kitty
    opencode
    obsidian
    proton-vpn
    github-desktop
    mattermost-desktop
    thunderbird
    ayugram-desktop
    octo-browser
    dolphin-anty
    morgen
    notion-app-enhanced
    obs-studio
    remmina
    pfetch
    gemini-cli
    lmstudio
    (python3.withPackages (ps: with ps; [ pyftpdlib ]))
    ansible
    bind
    codex
    k9s
    awscli2
    terraform
    kubectl
    kubernetes-helm
    argocd
    postgresql
    rclone
    nodejs_22
    claude-code
    kimi-code
  ];
}
