{
  appimageTools,
  dpkg,
  lib,
  libpng,
  libxkbfile,
  requireFile,
  stdenvNoCC,
}:

# nixpkgs' cisco-packet-tracer_9 pinned to 9.0.0, while netacad now serves only 9.2.0.
# The .deb sits behind a netacad.com login, so it is added by hand: download
# "Cisco Packet Tracer 9.2.0 - Ubuntu 64bit" from the URL below, then
# `nix-store --add-fixed sha256 CiscoPacketTracer_920_Ubuntu_64bit.deb`.

let
  version = "9.2.0";

  appimage = stdenvNoCC.mkDerivation {
    pname = "cisco-packet-tracer-appimage";
    inherit version;

    src = requireFile {
      name = "CiscoPacketTracer_920_Ubuntu_64bit.deb";
      hash = "sha256-vAr2GLLZC164n7FGFi70WE8IvsdP1j7V6nCouh+dkB0=";
      url = "https://www.netacad.com/resources/lab-downloads";
    };

    nativeBuildInputs = [ dpkg ];

    installPhase = ''
      runHook preInstall
      cp opt/pt/packettracer.AppImage $out
      runHook postInstall
    '';
  };
in
appimageTools.wrapType2 rec {
  pname = "cisco-packet-tracer";
  inherit version;

  src = appimage;

  extraPkgs = _: [
    libpng
    libxkbfile
  ];

  # Qt here has no usable wayland plugin; run it through XWayland.
  extraBwrapArgs = [ "--setenv QT_QPA_PLATFORM xcb" ];

  extraInstallCommands =
    let
      contents = appimageTools.extract { inherit pname version src; };
    in
    ''
      mv $out/bin/${pname} $out/bin/packettracer9

      install -Dm444 ${contents}/CiscoPacketTracer-${version}.desktop $out/share/applications/cisco-packet-tracer-9.desktop
      install -Dm444 ${contents}/CiscoPacketTracerPtsa-${version}.desktop $out/share/applications/cisco-packet-tracer-ptsa-9.desktop
      substituteInPlace $out/share/applications/* \
        --replace-fail "Exec=@EXEC_PATH@" "Exec=packettracer9" \
        --replace-fail "Icon=app" "Icon=cisco-packet-tracer-9"

      install -Dm444 ${contents}/usr/share/icons/hicolor/48x48/apps/app.png $out/share/icons/hicolor/48x48/apps/cisco-packet-tracer-9.png
      cp -r ${contents}/usr/share/icons/gnome/48x48/mimetypes $out/share/icons/hicolor/48x48/

      for desktop in $out/share/applications/*.desktop; do
        sed -i '/^\[Desktop Entry\]/a StartupWMClass=PacketTracer' "$desktop"
      done
    '';

  meta = {
    description = "Network simulation tool from Cisco";
    homepage = "https://www.netacad.com/courses/packet-tracer";
    license = lib.licenses.unfree;
    mainProgram = "packettracer9";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
