{ appimageTools, fetchurl, lib }:

let
  pname = "dolphin-anty";
  version = "latest";
  src = fetchurl {
    url = "https://app.dolphin-anty-mirror3.net/anty-app/dolphin-anty-linux-x86_64-latest.AppImage";
    hash = "sha256-NjtCFQWCLNNhQiowqXlHzT990hyaDTk4IIKIMqeDc1w=";
  };
in
appimageTools.wrapType2 {
  inherit pname version src;
}
