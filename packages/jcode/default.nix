{ lib, stdenv, fetchurl, autoPatchelfHook, makeWrapper }:

stdenv.mkDerivation rec {
  pname = "jcode";
  version = "1.1.8";

  # Official release build; the hash matches the release's SHA256SUMS.
  src = fetchurl {
    url = "https://github.com/1jehuang/jcode/releases/download/v${version}/jcode-linux-x86_64.tar.gz";
    hash = "sha256-zCfdsghnvfKlFIQFPEc2Mpr6iQ2ybNE+0Re3pyWa+5Y=";
  };

  sourceRoot = ".";

  nativeBuildInputs = [ autoPatchelfHook makeWrapper ];

  # The binary links only against glibc; the tarball's own sh launcher just
  # prepends its directory to LD_LIBRARY_PATH, which autoPatchelf makes moot.
  # The launcher entry comes from jcode-desktop; this is the terminal CLI only.
  installPhase = ''
    runHook preInstall
    install -Dm755 jcode-linux-x86_64.bin $out/libexec/jcode
    # Updates come from bumping this package, not from the store-path binary
    # rewriting itself. Usage telemetry (which includes the OAuth account email)
    # is on upstream by default; keep it off unless the user opts in.
    makeWrapper $out/libexec/jcode $out/bin/jcode \
      --set-default JCODE_NO_AUTO_UPDATE 1 \
      --set-default JCODE_NO_TELEMETRY 1 \
      --set-default JCODE_BROWSER_AUTO_UPDATE 0 \
      --set-default JCODE_BROWSER_AUTOLAUNCH 0
    runHook postInstall
  '';

  meta = {
    description = "High performance coding agent harness for multi-agent dev workflows";
    homepage = "https://github.com/1jehuang/jcode";
    license = lib.licenses.mit;
    mainProgram = "jcode";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
