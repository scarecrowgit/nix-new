{ pkgs, lib, stdenv, fetchurl, glibc, patchelf, zlib, openssl, curl, makeWrapper }:

stdenv.mkDerivation rec {
  pname = "kimi-code";
  version = "0.19.0";

  src = fetchurl {
    url = "https://code.kimi.com/kimi-code/binaries/${version}/kimi-code-linux-x64";
    sha256 = "sha256-2kVQuQtWEe2faAXU+PBA0k+6YgrqZypW5OirjylPTlk=";
  };

  dontUnpack = true;
  dontStrip = true;

  nativeBuildInputs = [ patchelf ];

  installPhase = ''
    mkdir -p $out/bin
    install -m 755 $src $out/bin/kimi

    patchelf \
      --set-interpreter "${glibc}/lib/ld-linux-x86-64.so.2" \
      --set-rpath "${lib.makeLibraryPath [ stdenv.cc.cc.lib zlib openssl curl ]}" \
      $out/bin/kimi
  '';

  meta = {
    description = "Kimi Code CLI by Moonshot AI";
    homepage = "https://kimi.com/code";
  };
}
