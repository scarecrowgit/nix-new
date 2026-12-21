{ inputs, pkgs, ... }:

{
  imports = [ inputs.claude-desktop.nixosModules.default ];

  programs.claude-desktop.enable = true;
  # Upstream flake lags Anthropic's apt repo; bump the .deb here until it catches up.
  # Latest: curl -s https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages
  programs.claude-desktop.package =
    inputs.claude-desktop.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop.overrideAttrs (old: rec {
      version = "19.39161.7";
      src = pkgs.fetchurl {
        url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_amd64.deb";
        sha256 = "e16e367db914e2976f631c686d8faeb0572fc1f78382d10f33526883730c6dba";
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
