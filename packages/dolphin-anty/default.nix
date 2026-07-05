{ appimageTools, fetchurl, lib }:

let
  pname = "dolphin-anty";
  version = "latest";
  src = fetchurl {
    url = "https://app.dolphin-anty-mirror3.net/anty-app/dolphin-anty-linux-x86_64-latest.AppImage";
    hash = "sha256-maK6vzT9EkWK0wEW8EClu8OzRyOi0EJr9DxneDKO9sg=";
  };
in
appimageTools.wrapType2 {
  inherit pname version src;
}
