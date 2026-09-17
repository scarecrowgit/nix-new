{ lib
, stdenv
, fetchFromGitHub
, dbus
, fontconfig
, freetype
, libX11
, libXext
, libXft
, libXinerama
}:

stdenv.mkDerivation rec {
  pname = "vxwm";
  version = "unstable-2026-06-15";

  src = fetchFromGitHub {
    owner = "wh1tepearll";
    repo = "vxwm";
    rev = "b2ec2558895b9a55c18682a8e6dab3bdcca95683";
    hash = "sha256-W6BS8V34wCsNj2S9eg+c2YQZ80PX0MDmVZDQkSF68mA=";
  };

  patches = [
    ./floating-size.patch
    ./bar-redesign.patch
    ./bar-tick.patch
    # updatewindowtype() only inspected the first atom in a client's
    # (possibly multi-valued) _NET_WM_STATE property. Apps that advertise
    # fullscreen alongside other states (e.g. flameshot's capture overlay
    # sets ABOVE, FULLSCREEN, STAYS_ON_TOP in that order) were never
    # recognized as fullscreen and got tiled/floated at whatever geometry
    # instead of covering the screen. See modules/desktop/vxwm.nix.
    ./multi-state-fullscreen.patch
  ];

  buildInputs = [
    dbus
    fontconfig
    freetype
    libX11
    libXext
    libXft
    libXinerama
  ];

  postPatch = ''
    cp ${./config.h} config.h
    cp ${./modules.h} modules.h

    substituteInPlace config.mk \
      --replace-fail 'PREFIX = /usr/local' 'PREFIX = ${placeholder "out"}' \
      --replace-fail 'X11INC = /usr/X11R6/include' 'X11INC = ${libX11.dev}/include' \
      --replace-fail 'X11LIB = /usr/X11R6/lib' 'X11LIB = ${libX11.out}/lib' \
      --replace-fail 'FREETYPEINC = /usr/include/freetype2' 'FREETYPEINC = ${freetype.dev}/include/freetype2' \
      --replace-fail 'LIBS = -L''${X11LIB} -lX11 ''${XINERAMALIBS}' 'LIBS = -L''${X11LIB} -lX11 -lXext ''${XINERAMALIBS}'

    substituteInPlace rvx \
      --replace-fail '#!/bin/bash' '#!${stdenv.shell}'
  '';

  installPhase = ''
    runHook preInstall
    make install
    install -Dm755 rvx $out/bin/rvx
    runHook postInstall
  '';

  meta = {
    description = "Versatile X11 window manager forked from dwm";
    homepage = "https://codeberg.org/wh1tepearl/vxwm";
    license = lib.licenses.mit;
    maintainers = [ ];
    platforms = lib.platforms.linux;
    mainProgram = "vxwm";
  };
}
