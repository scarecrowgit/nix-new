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
    # Icon= points at the 512px PNG: by theme name the dock gets the 32px one
    # upscaled to its 35px icon size (blurry); a file path is downscaled instead
    (symlinkJoin {
      name = "ayugram-desktop";
      paths = [ ayugram-desktop ];
      postBuild = ''
        f=$out/share/applications/com.ayugram.desktop.desktop
        cp --remove-destination "$(readlink -f "$f")" "$f"
        substituteInPlace "$f" --replace-fail "Icon=com.ayugram.desktop" \
          "Icon=${ayugram-desktop}/share/icons/hicolor/512x512/apps/com.ayugram.desktop.png"
      '';
    })
    discord

    # Desktop apps
    obsidian
    morgen
    obs-studio
    spotify
    # nixpkgs ships only the "spotify-client" icon, but the window's app-id
    # "Spotify" doesn't match spotify.desktop, so iNiR's dock asks for "spotify"
    (runCommand "spotify-icon-alias" { } ''
      cd ${spotify}/share/icons/hicolor
      for f in */apps/spotify-client.png; do
        mkdir -p "$out/share/icons/hicolor/$(dirname "$f")"
        ln -s "$PWD/$f" "$out/share/icons/hicolor/$(dirname "$f")/spotify.png"
      done
    '')
    spicetify-cli
    github-desktop
    proton-vpn
    lmstudio
    zoom-us

    # AI assistants
    opencode
    gemini-cli
    codex

    # Terminal & eye candy
    kitty
    tmux
    fastfetch
    microfetch
    pfetch
    cava

    # DevOps / cloud
    awscli2
    yandex-cloud   # `yc` - Yandex Cloud CLI (S3 backups live in the kz1 region)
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
    jetbrains.datagrip

    # System utilities
    blueman
    pavucontrol
    unzip
    zip
    p7zip
    flameshot
    btop
    wireguard-tools
  ] ++ (with flakePkgs; [
    # Anti-detect browsers (built from ./packages)
    octo-browser
    dolphin-anty
    adspower

    # Learning harness (AppImage, built from ./packages)
    learnharness

    # Multica desktop client for AI coding agents (AppImage, built from ./packages)
    multica
  ]);
}
