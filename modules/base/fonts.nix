{ pkgs, ... }:

let
  # CozetteCrossedSeven + Cozette bitmap fonts, bundled from the dots repo
  # (the rice's primary UI font for st / rofi / dunst / lemonbar).
  cozette-crossedseven = pkgs.runCommand "cozette-crossedseven" { } ''
    mkdir -p $out/share/fonts/misc $out/share/fonts/truetype
    cp ${../../dotfiles/fonts/cozette}/*.otb $out/share/fonts/misc/ 2>/dev/null || true
    cp ${../../dotfiles/fonts/cozette}/*.ttf $out/share/fonts/truetype/ 2>/dev/null || true
  '';
in
{
  fonts.enableDefaultPackages = true;
  fonts.packages = [
    cozette-crossedseven
    pkgs.cozette
    pkgs.nerd-fonts.jetbrains-mono
  ];
}
