{ lib
, stdenv
, pkg-config
, ncurses
, libX11
, libXft
, freetype
, fontconfig
}:

# suckless st terminal, built from the dpatel0211/dots source (its config.h
# relies on that patchset's x.c, so we build the whole tree rather than
# overriding nixpkgs st). CozetteCrossedSeven font, monochrome scheme.
stdenv.mkDerivation {
  pname = "st";
  version = "0.9.2-dots";

  src = ../../dotfiles/st;

  nativeBuildInputs = [ pkg-config ncurses ];
  buildInputs = [ libX11 libXft freetype fontconfig ];

  postPatch = ''
    substituteInPlace config.mk \
      --replace-fail 'X11INC = /usr/X11R6/include' 'X11INC = ${libX11.dev}/include' \
      --replace-fail 'X11LIB = /usr/X11R6/lib' 'X11LIB = ${lib.getLib libX11}/lib'
  '';

  # st.info terminfo is installed via `tic`; direct it into $out.
  TERMINFO = "${placeholder "out"}/share/terminfo";
  preInstall = ''
    mkdir -p $out/share/terminfo
  '';

  makeFlags = [ "PREFIX=$(out)" ];

  meta = {
    description = "suckless simple terminal (dpatel0211/dots build)";
    license = lib.licenses.mit;
    mainProgram = "st";
    platforms = lib.platforms.linux;
  };
}
