{ lib, stdenv, fetchurl, dpkg, copyDesktopItems, makeDesktopItem, autoPatchelfHook, makeWrapper
, alsa-lib, at-spi2-atk, at-spi2-core, atk, cairo, cups, dbus, expat
, fontconfig, freetype, gdk-pixbuf, glib, gtk3, harfbuzz, libdrm, libglvnd
, libnotify, libpulseaudio, libxcb, libX11, libXcomposite, libXcursor
, libXdamage, libXext, libXfixes, libXi, libXrandr, libXrender
, libXScrnSaver, libXtst, libxkbcommon, mesa, nss, nspr, pango
, pipewire, libva, systemd, zlib, xdg-utils
, util-linux, libkrb5, curl, icu, libpng, libjpeg_turbo, openssl
, sqlite, bzip2, snappy, libvpx, brotli, zstd, wayland, libxshmfence
, libappindicator-gtk3, libthai, pciutils, vips
}:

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
  runtimeLibs = [
    alsa-lib at-spi2-atk at-spi2-core atk cairo cups dbus expat
    fontconfig freetype gdk-pixbuf glib gtk3 harfbuzz libdrm libglvnd
    libnotify libpulseaudio libxcb libX11 libXcomposite libXcursor
    libXdamage libXext libXfixes libXi libXrandr libXrender
    libXScrnSaver libXtst libxkbcommon mesa nss nspr pango
    pipewire libva systemd zlib stdenv.cc.cc
    util-linux libkrb5 curl icu libpng libjpeg_turbo openssl
    sqlite bzip2 snappy libvpx brotli zstd wayland libxshmfence
    libappindicator-gtk3 libthai pciutils vips
  ];
in
stdenv.mkDerivation {
  inherit pname version;

  src = src;

  nativeBuildInputs = [ dpkg copyDesktopItems autoPatchelfHook makeWrapper ];

  buildInputs = runtimeLibs;

  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    dpkg-deb -x $src .
  '';

  installPhase = ''
    mkdir -p $out/bin $out/opt $out/share
    cp -r opt/AdsPower\ Global $out/opt/

    # Remove platform-specific .node files for other OSes/ABIs
    find $out/opt \( -name "*.node" -o -name "*.so" \) \( \
      -path "*openbsd*" -o \
      -path "*freebsd*" -o \
      -path "*musl*" -o \
      -path "*linux_ia32*" -o \
      -path "*linux_arm*" -o \
      -path "*linux_riscv*" \
    \) -delete
    # Remove empty directories left behind
    find $out/opt -type d -empty -delete 2>/dev/null || true

    # Create vips compatibility symlink
    ln -sf ${lib.getLib vips}/lib/libvips-cpp.so "$out/opt/AdsPower Global/libvips-cpp.so.8.16.1"

    # The bundled Node backend (main.min.js) resolves v6-first and stalls 30s per
    # request on networks with a dead IPv6 route, which blocks browser-core downloads
    wrapProgram "$out/opt/AdsPower Global/adspower_global" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
      --set-default NODE_OPTIONS "--dns-result-order=ipv4first"

    makeWrapper "$out/opt/AdsPower Global/adspower_global" $out/bin/adspower

    install -Dm644 -t $out/share/applications ${desktopItem}/share/applications/*
  '';

  meta = {
    description = "Anti-detect browser for multi-accounting";
    homepage = "https://www.adspower.com";
    license = lib.licenses.unfree;
    mainProgram = "adspower";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
