# Antigravity 2.0, Google's desktop app for running coding agents (not the IDE, which nixpkgs
# has as `antigravity`). After nixpkgs' antigravity-hub, which our locked nixpkgs does not have
# yet; since 2.43 the binary is `antigravity-app` and so is the window's app-id.
# The app's own updater only works in the AppImage; to bump, take the version and build id from
# https://antigravity-hub-auto-updater-974169037036.us-central1.run.app/manifest/latest-x64-linux.yml
{
  lib,
  stdenv,
  fetchurl,
  alsa-lib,
  asar,
  at-spi2-atk,
  at-spi2-core,
  atk,
  autoPatchelfHook,
  cairo,
  copyDesktopItems,
  cups,
  dbus,
  expat,
  glib,
  gsettings-desktop-schemas,
  gtk3,
  libGL,
  libgbm,
  libnotify,
  libpulseaudio,
  libsecret,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  makeDesktopItem,
  makeShellWrapper,
  nspr,
  nss,
  pango,
  pipewire,
  systemdLibs,
  wrapGAppsHook3,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "antigravity-hub";
  version = "2.43.1";
  buildId = "4643048328658944";

  src = fetchurl {
    url = "https://storage.googleapis.com/antigravity-public/antigravity-hub/${finalAttrs.version}-${finalAttrs.buildId}/linux-x64/Antigravity.tar.gz";
    hash = "sha256-Ku1ZvFvoxQ32s7dQC6ebhz3M132AhgbofOVPGXHM5Eo=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    asar
    autoPatchelfHook
    copyDesktopItems
    makeShellWrapper
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    glib
    gsettings-desktop-schemas
    gtk3
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    systemdLibs
  ];

  # Opened with dlopen(), so autoPatchelfHook cannot find them by itself.
  runtimeDependencies = map lib.getLib [
    libnotify
    libpulseaudio
    libsecret
    pipewire
  ];
  appendRunpaths = [ "${lib.getLib libGL}/lib" ];

  dontConfigure = true;
  dontBuild = true;
  # Wrapped in postFixup instead, to add the flags.
  dontWrapGApps = true;

  desktopItems = [
    (makeDesktopItem {
      name = "antigravity-app"; # the app's own desktopName
      desktopName = "Antigravity";
      comment = "Manage multiple autonomous agents across independent projects";
      exec = "antigravity %U";
      icon = "antigravity";
      categories = [ "Development" ];
      mimeTypes = [ "x-scheme-handler/antigravity" ]; # sign-in comes back through it
      startupWMClass = "antigravity-app";
    })
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/antigravity
    cp -r . $out/share/antigravity

    asar extract-file resources/app.asar icon.png
    install -Dm644 icon.png $out/share/icons/hicolor/512x512/apps/antigravity.png

    runHook postInstall
  '';

  # makeShellWrapper: the binary wrapper of wrapGAppsHook3 cannot expand variables in flags.
  # The password store: Chromium does not know XDG_CURRENT_DESKTOP=niri and would fall back to
  # basic_text (see modules/apps/claude-desktop.nix).
  postFixup = ''
    makeShellWrapper $out/share/antigravity/antigravity-app $out/bin/antigravity \
      "''${gappsWrapperArgs[@]}" \
      --add-flags "--password-store=gnome-libsecret" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations}}"
  '';

  meta = {
    description = "Desktop app for managing multiple autonomous agents across independent projects";
    homepage = "https://antigravity.google";
    license = lib.licenses.unfree;
    mainProgram = "antigravity";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
