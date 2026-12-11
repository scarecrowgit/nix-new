{ inputs, pkgs, ... }:

{
  imports = [ inputs.claude-desktop.nixosModules.default ];

  programs.claude-desktop.enable = true;
  # Upstream flake lags Anthropic's apt repo; bump the .deb here until it catches up.
  # Latest: curl -s https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages
  programs.claude-desktop.package =
    inputs.claude-desktop.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop.overrideAttrs (old: rec {
      version = "19.9903.1";
      src = pkgs.fetchurl {
        url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_amd64.deb";
        sha256 = "8b615bee7356063648abccaf8e8213bfd0bea095f57fb25415d0ab207a333ae3";
      };
      # 4.x native binding links libpipewire (not in the flake's 2.x dep list)
      buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.pipewire ];
      # Chromium doesn't recognise XDG_CURRENT_DESKTOP=niri and falls back to
      # basic_text; the app then refuses to persist OAuth tokens, so every
      # restart (e.g. session logout) signs you out. Point it at gnome-keyring.
      preFixup = (old.preFixup or "") + ''
        gappsWrapperArgs+=(--add-flags "--password-store=gnome-libsecret")
      '';
    });
}
