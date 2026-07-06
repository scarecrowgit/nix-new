{ pkgs, inputs, ... }:

let
  flakePkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
in

{
  environment.systemPackages = with pkgs; [
    firefox
    fastfetch
    microfetch
    kitty
    opencode
    obsidian
    proton-vpn
    github-desktop
    mattermost-desktop
    thunderbird
    ayugram-desktop
    morgen
    obs-studio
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
    blueman
    pavucontrol
  ] ++ (with flakePkgs; [
    octo-browser
    dolphin-anty
    adspower
  ]);
}
