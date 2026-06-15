{ lib
, stdenv
, fetchzip
, perl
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

  nativeBuildInputs = [ perl pkg-config ];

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

    perl -0pi -e 's@static void\nrun_fades\(Display \*dpy\)\n\{@static Bool\nwin_is_vxwm_bar(win *w)\n{\n\tif (!w || !w->a.override_redirect)\n\t\treturn False;\n\n\treturn (w->wm_name  && strcmp(w->wm_name,  "vxwm") == 0) ||\n\t       (w->wm_class && strcmp(w->wm_class, "vxwm") == 0);\n}\n\nstatic void\nrun_fades(Display *dpy)\n{@s' vcompmgr.c

    perl -0pi -e 's@if \(w->windowType == winDesktopAtom\) continue;\n\t\tif \(w->zoom_excluded\)           continue;@if (w->windowType == winDesktopAtom) continue;\n\t\tif (win_is_vxwm_bar(w))         continue;\n\t\tif (w->zoom_excluded)           continue;@' vcompmgr.c

    perl -0pi -e 's@if \(!w->zoom_excluded && !zoom_is_fullscreen\(w\)\) continue;@if (!win_is_vxwm_bar(w) && !w->zoom_excluded && !zoom_is_fullscreen(w))\n\t\t\tcontinue;@' vcompmgr.c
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
