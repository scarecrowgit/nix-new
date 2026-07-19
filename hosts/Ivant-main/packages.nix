{ pkgs, inputs, ... }:

let
  flakePkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
in

{
  environment.systemPackages = with pkgs; [
    # Browsers
    firefox

    # Communication
    thunderbird
    mattermost-desktop
    ayugram-desktop
    discord

    # Desktop apps
    obsidian
    morgen
    obs-studio
    spotify
    spicetify-cli
    github-desktop
    proton-vpn
    lmstudio

    # AI assistants
    opencode
    gemini-cli
    codex

    # Terminal & eye candy
    kitty
    fastfetch
    microfetch
    pfetch
    cava

    # DevOps / cloud
    awscli2
    terraform
    kubectl
    kubernetes-helm
    k9s
    argocd
    ansible
    postgresql
    rclone
    bind

    # Development
    nodejs_22
    (python3.withPackages (ps: with ps; [ pyftpdlib ]))

    # System utilities
    blueman
    pavucontrol
    unzip
    zip
    p7zip
  ] ++ (with flakePkgs; [
    # Anti-detect browsers (built from ./packages)
    octo-browser
    dolphin-anty
    adspower
  ]);
}
