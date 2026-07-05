{ lib, stdenv, fetchurl, dpkg, copyDesktopItems, makeDesktopItem }:

let
  pname = "adspower";
  version = "8.6.3";
  src = fetchurl {
    url = "https://version.adspower.net/software/linux-x64-global/${version}/AdsPower-Global-${version}-x64.deb";
    hash = "sha256-GtT/tXILyh+cycYAI733VML7CBLObxg09Yl+OQe+nGM=";
  };
  desktopItem = makeDesktopItem {
    name = pname;
    exec = "adspower %U";
    desktopName = "AdsPower Global";
    comment = "Anti-detect browser for multi-accounting";
    categories = [ "Network" "WebBrowser" ];
  };
in
stdenv.mkDerivation {
  inherit pname version;

  src = src;

  nativeBuildInputs = [ dpkg copyDesktopItems ];

  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    dpkg-deb -x $src .
  '';

  installPhase = ''
    mkdir -p $out/bin $out/opt
    cp -r opt/AdsPower\ Global $out/opt/

    cat > $out/bin/adspower << WRAPPER
#! /usr/bin/env bash
exec "$out/opt/AdsPower Global/adspower_global" "\$@"
WRAPPER
    chmod +x $out/bin/adspower
  '';

  desktopItems = [ desktopItem ];

  meta = {
    description = "Anti-detect browser for multi-accounting";
    homepage = "https://www.adspower.com";
    license = lib.licenses.unfree;
    mainProgram = "adspower";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
