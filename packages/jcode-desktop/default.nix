{ lib, stdenv, fetchurl, autoPatchelfHook, makeWrapper
, alsa-lib, libxcb, libxkbcommon, openssl
, wayland, vulkan-loader, libGL
}:

stdenv.mkDerivation rec {
  pname = "jcode-desktop";
  version = "0.6.6-beta.19";

  # Closed-source binary build (only betas are published); the hash matches the
  # release's SHA256SUMS-linux.
  src = fetchurl {
    url = "https://github.com/1jehuang/jcode-desktop-releases/releases/download/desktop-v${version}/Jcode-${version}-linux-x86_64.tar.gz";
    hash = "sha256-j0SScq9RCRyyJuijUoAAb67QlqJQZzs31B6AlQnlsxQ=";
  };

  nativeBuildInputs = [ autoPatchelfHook makeWrapper ];

  # Linked: alsa, xcb, xkbcommon (desktop); openssl (the bundled jcode CLI).
  buildInputs = [ alsa-lib libxcb libxkbcommon openssl stdenv.cc.cc.lib ];

  # GPUI dlopens these at runtime: Wayland client/egl, Vulkan, EGL/GL.
  runtimeDependencies = [ wayland vulkan-loader libGL libxkbcommon ];

  # The app runs the jcode CLI it was released with, which lives next to it; JCODE_BIN
  # pins that copy so it never falls back to ~/.local/bin/jcode or the PATH one.
  installPhase = ''
    runHook preInstall
    install -Dm755 jcode-desktop $out/libexec/jcode-desktop/jcode-desktop
    install -Dm755 jcode $out/libexec/jcode-desktop/jcode
    install -Dm755 jcode-harness-api-bridge $out/libexec/jcode-desktop/jcode-harness-api-bridge
    install -Dm644 jcode.png $out/share/icons/hicolor/1024x1024/apps/jcode-desktop.png
    makeWrapper $out/libexec/jcode-desktop/jcode-desktop $out/bin/jcode-desktop \
      --set-default JCODE_BIN $out/libexec/jcode-desktop/jcode \
      --set-default JCODE_NO_AUTO_UPDATE 1 \
      --set-default JCODE_NO_TELEMETRY 1 \
      --set-default JCODE_BROWSER_AUTO_UPDATE 0 \
      --set-default JCODE_BROWSER_AUTOLAUNCH 0
    # Icon= by file path: the dock otherwise upscales a small theme icon
    install -Dm644 jcode.desktop $out/share/applications/jcode-desktop.desktop
    substituteInPlace $out/share/applications/jcode-desktop.desktop \
      --replace-fail 'Exec=jcode-desktop' "Exec=$out/bin/jcode-desktop" \
      --replace-fail 'Icon=jcode' "Icon=$out/share/icons/hicolor/1024x1024/apps/jcode-desktop.png"
    runHook postInstall
  '';

  meta = {
    description = "Native desktop client for jcode";
    homepage = "https://jcode.sh/desktop";
    license = lib.licenses.unfree;
    mainProgram = "jcode-desktop";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
