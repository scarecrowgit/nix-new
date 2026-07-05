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
    # Pinned to a commit; upstream 'main' is a moving target and its tarball
    # hash drifts on every push. Bump rev + hash to update.
    url = "https://codeberg.org/wh1tepearl/vcompmgr/archive/78565596f522c7bbaf98c2d9e1571d6a03d75eda.tar.gz";
    hash = "sha256-DsXypIHGfUZMS2bjhrcdSM4z7vxhx/6XVTR1ute+Etc=";
  };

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

  # Upstream now paints override_redirect panels (e.g. the vxwm bar) un-zoomed
  # on top of the zoom natively via zoom_paint_panels(), so the old
  # win_is_vxwm_bar source patch is obsolete. We only drop in our config.h.
  postPatch = ''
    cp ${./config.h} config.h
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
