{ lib
, stdenv
, fetchzip
, pkg-config
, libdrm
, libX11
, libXcomposite
, libXdamage
, libXext
, libXfixes
, libXrender
, xorgproto
}:

stdenv.mkDerivation rec {
  pname = "vcompmgr";
  version = "unstable-2026-06-15";

  src = fetchzip {
    url = "https://codeberg.org/wh1tepearl/vcompmgr/archive/main.tar.gz";
    hash = "sha256-4i7kEnSbTUy84Z6honAwvZir71qJW7faSWfKjPVxPQk=";
  };

  sourceRoot = "source/vcompmgr";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    libdrm
    libX11
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libXrender
    xorgproto
  ];

  postPatch = ''
    cp ${./config.h} config.h

    substituteInPlace vcompmgr.c \
      --replace-fail 'if (!w->a.override_redirect && !w->zoom_excluded && !zoom_is_fullscreen(w)) continue;' 'if (!w->zoom_excluded && !zoom_is_fullscreen(w)) continue;'
  '';

  makeFlags = [ "PREFIX=$(out)" ];

  meta = {
    description = "Lightweight X11 compositor with zoom support";
    homepage = "https://codeberg.org/wh1tepearl/vcompmgr";
    license = lib.licenses.mit;
    maintainers = [ ];
    platforms = lib.platforms.linux;
    mainProgram = "vcompmgr";
  };
}
