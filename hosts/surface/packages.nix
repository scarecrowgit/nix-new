{ pkgs, inputs, ... }:

# The desktop's set (../abyss/packages.nix), copied rather than imported so
# the laptop can drift from it. Left out: runpod-cli, whose source is a git+file input on
# the desktop's /mnt/storage, so a rebuild on the laptop itself could not fetch it.

let
  flakePkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  environment.systemPackages = with pkgs; [
    # Communication
    thunderbird
    ayugram-desktop
    discord

    # Desktop apps
    obsidian
    (obs-studio.override { browserSupport = false; })
    spotify
    proton-vpn
    zoom-us

    # AI assistants
    opencode
    codex
    jq

    # Terminal
    kitty
    tmux
    fastfetch
    cava

    # DevOps / cloud
    awscli2
    yandex-cloud
    terraform
    kubectl
    talosctl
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
    zed-editor
    delta
    lazygit
    lazydocker

    # System utilities
    blueman
    pavucontrol
    unzip
    zip
    p7zip
    flameshot
    btop
    wireguard-tools

    # Laptop
    powertop # what drains the battery: `sudo powertop`
    acpi
  ] ++ (with flakePkgs; [
    octo-browser
    dolphin-anty
    adspower
    learnharness
    multica
    jcode
    jcode-desktop
    relax
    cisco-packet-tracer # 9.2.0; its .deb is added to the store by hand, see the package
    packet-tracer-mcp # `pt-mcp`, the Packet Tracer MCP server Claude Code runs
  ]);

  # Flatpak, for Sober (Roblox): it is closed source and shipped only through Flathub. The app
  # itself is not declared here, it lives in the user's installation (`flatpak update` updates it):
  #   flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  #   flatpak install --user flathub org.vinegarhq.Sober
  services.flatpak.enable = true;

  # Octo Browser's fixed local API port (see the desktop's packages.nix).
  boot.kernel.sysctl."net.ipv4.ip_local_reserved_ports" = "58888";
}
