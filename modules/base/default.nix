{ pkgs, ... }:

{
  imports = [
    ./locale.nix
    ./boot.nix
    ./nix.nix
    ./zsh.nix
    ./starship.nix
    ./fonts.nix
  ];

  # Provide compatibility for running pre-built Linux binaries
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc
    zlib
    fuse3
    mesa
    libglvnd
    fontconfig
    freetype
  ];
}
