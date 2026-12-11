{
  writeShellApplication,
  pipewire,
  sherpa-onnx,
  ffmpeg-headless,
  tesseract,
  xwininfo,
  runCommandCC,
  libx11,
  libxcomposite,
  gawk,
  gnutar,
  bzip2,
  curl,
  jq,
  libnotify,
  systemd,
  coreutils,
  findutils,
  gnused,
  gnugrep,
  util-linux,
  # How my own (microphone) phrases are signed in the transcript.
  myName ? "Я",
}:

let
  # Reads a window's own contents, even with other windows on top (see the source).
  xwin-grab = runCommandCC "xwin-grab" { buildInputs = [ libx11 libxcomposite ]; } ''
    mkdir -p $out/bin
    $CC -O2 -Wall -o $out/bin/xwin-grab ${./xwin-grab.c} -lX11 -lXcomposite
  '';
in
writeShellApplication {
  name = "meetrec";
  runtimeInputs = [
    pipewire
    sherpa-onnx
    ffmpeg-headless
    # Reads the active speaker's name off the Zoom window; two languages, not all 120+.
    (tesseract.override { enableLanguages = [ "eng" "rus" ]; })
    xwininfo
    xwin-grab
    gawk
    gnutar
    bzip2
    curl
    jq
    libnotify
    systemd
    coreutils
    findutils
    gnused
    gnugrep
    util-linux
  ];
  runtimeEnv.MEETREC_ME_DEFAULT = myName;
  text = builtins.readFile ./meetrec.sh;
}
