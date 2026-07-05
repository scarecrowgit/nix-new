{
  lib,
  stdenv,
  fetchurl,
  patchelf,
  glibc,
  bubblewrap,
  socat,
  procps,
  makeWrapper,
}:
stdenv.mkDerivation rec {
  pname = "claude-code";
  version = "2.1.201";

  src = fetchurl {
    url = "https://downloads.claude.ai/claude-code-releases/${version}/linux-x64/claude";
    hash = "sha256-o0gJpoOf3v/yG5NH1/tba1jmqcwgil5ihT8pyD6xB6M=";
  };

  nativeBuildInputs = [
    patchelf
    makeWrapper
  ];

  buildInputs = [
    glibc
  ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 $src $out/lib/claude-code/claude

    patchelf --set-interpreter ${glibc}/lib/ld-linux-x86-64.so.2 $out/lib/claude-code/claude

    makeWrapper $out/lib/claude-code/claude $out/bin/claude \
      --set DISABLE_AUTOUPDATER 1 \
      --set-default FORCE_AUTOUPDATE_PLUGINS 1 \
      --set DISABLE_INSTALLATION_CHECKS 1 \
      --prefix PATH : ${lib.makeBinPath [
        procps
        bubblewrap
        socat
      ]}

    runHook postInstall
  '';

  meta = {
    description = "Agentic coding tool that lives in your terminal, understands your codebase, and helps you code faster";
    homepage = "https://github.com/anthropics/claude-code";
    license = lib.licenses.unfree;
    mainProgram = "claude";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
