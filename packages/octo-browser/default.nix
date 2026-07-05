{ lib, stdenv, fetchurl, gnutar, copyDesktopItems, makeDesktopItem }:

let
  pname = "octo-browser";
  version = "latest";
  src = fetchurl {
    url = "https://binaries.octobrowser.org/releases/installer/OctoBrowser.linux.tar.gz";
    hash = "sha256-PC64xz2IcQOXQ26kCGOgmbJSfYa2ZGllwsz6/GmKMrQ=";
  };
  desktopItem = makeDesktopItem {
    name = pname;
    exec = "octo-browser %U";
    desktopName = "Octo Browser";
    comment = "Anti-detect browser for multi-accounting";
    categories = [ "Network" "WebBrowser" ];
  };
in
stdenv.mkDerivation {
  inherit pname version;

  src = src;

  nativeBuildInputs = [ gnutar copyDesktopItems ];

  sourceRoot = ".";

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    mkdir -p $out/bin $out/libexec/octo-browser
    install -Dm755 OctoBrowser.AppImage $out/libexec/octo-browser/octo-browser

    cat > $out/bin/octo-browser << WRAPPER
#! /usr/bin/env bash
exec "$out/libexec/octo-browser/octo-browser" "\$@"
WRAPPER
    chmod +x $out/bin/octo-browser
  '';

  desktopItems = [ desktopItem ];

  meta = {
    description = "Anti-detect browser for multi-accounting";
    homepage = "https://octobrowser.net";
    license = lib.licenses.unfree;
    mainProgram = "octo-browser";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
