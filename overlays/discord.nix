# Overlay to bump Discord stable past the version shipped in the pinned nixpkgs.
#
# nixpkgs pins Discord's release in sources.json, which lags slightly behind the
# live "stable" build, so the packaged client reports itself as outdated. This
# overlay overrides the `discord` package with the current upstream distro
# sources (1.0.177) and all its native modules.
#
# To refresh, read Discord's own update manifest (nixpkgs' sources.json can lag too):
#   https://discord.com/api/updates/distributions/app/manifests/latest?channel=stable&platform=linux&arch=x64
# `full.host_version` is the version; each `package_sha256` (hex) converts to SRI with
# `nix hash convert --hash-algo sha256 --to sri <hex>`. Keep the module list in sync with it.
final: prev:
let
  v = "1.0.177";
  base = "https://stable.dl2.discordapp.net/distro/app/stable/linux/x64/${v}";
  source = {
    version = v;
    kind = "distro";
    distro = {
      hash = "sha256-gDRxPuHigKG9K+8famQC8VyN9VunMSvd/l6eAkI4HvA=";
      url = "${base}/full.distro";
    };
    modules = {
      discord_cloudsync = { hash = "sha256-/AzUWQdxZiBZvpbnIgaos/MYB3mdlarpmhK1jbTB4Ks="; url = "${base}/discord_cloudsync/1/full.distro"; version = 1; };
      discord_desktop_core = { hash = "sha256-rFODvaCKEwwyWwb3GaC0ozPLSj5Vt5DqsoO89tzjXOE="; url = "${base}/discord_desktop_core/1/full.distro"; version = 1; };
      discord_dispatch = { hash = "sha256-SshlHjJmvbBP2F4e1jhxA4VtRTWFH5hJJ0caaXKo6/M="; url = "${base}/discord_dispatch/1/full.distro"; version = 1; };
      discord_erlpack = { hash = "sha256-AMnTDt/OVdr8Z4Xqkz8J9dfLWFTi8X+P9m7Qc61wm5U="; url = "${base}/discord_erlpack/1/full.distro"; version = 1; };
      discord_game_utils = { hash = "sha256-Rd6D/AJ3KjDcCe/39aj8FMGkRe5F+FjmW8M1Li7GxPU="; url = "${base}/discord_game_utils/1/full.distro"; version = 1; };
      discord_krisp = { hash = "sha256-w6crnnaZjcIgwKi7qUoZRGBx7xHKpGxxbhOHRGMizqs="; url = "${base}/discord_krisp/1/full.distro"; version = 1; };
      discord_modules = { hash = "sha256-er7y0lH/0wMYXuFRrucTgIrrrAtQxaJ6a8Aq9o9XB+8="; url = "${base}/discord_modules/1/full.distro"; version = 1; };
      discord_ndi = { hash = "sha256-T/MceBMYurqOj6j03/AGXBNH1Znth+5UebXjhCVGTao="; url = "${base}/discord_ndi/1/full.distro"; version = 1; };
      discord_rpc = { hash = "sha256-E7IDAhllVoiuxY7UNVPilpzwVHNcbY3xmFaJIP5P3xY="; url = "${base}/discord_rpc/1/full.distro"; version = 1; };
      discord_spellcheck = { hash = "sha256-aUSw53kBHXv5QHUlKrYzaqLseIrrnYjWdQU/6bBdEsI="; url = "${base}/discord_spellcheck/1/full.distro"; version = 1; };
      discord_sysimg = { hash = "sha256-E2VMwVyloPqN+qysMwiE+1oN4uDtNZUVAhMItTbgwbw="; url = "${base}/discord_sysimg/1/full.distro"; version = 1; };
      discord_utils = { hash = "sha256-ldEGaAhR3x9SoBkwFUIoeCjNdAvFTxMojnofwOYRl4o="; url = "${base}/discord_utils/1/full.distro"; version = 1; };
      discord_voice = { hash = "sha256-b32xHMPcgF0142X9K51Tn+8l0fGOrmNxcSAXM93VA6w="; url = "${base}/discord_voice/1/full.distro"; version = 1; };
      discord_zstd = { hash = "sha256-gyR0kXb24rnlP2d4MDsquH/maDsom6iFFflRcGyRkic="; url = "${base}/discord_zstd/1/full.distro"; version = 1; };
    };
  };
  # Since 1.0.171 the updater no longer loads modules from ~/.config/discord/<ver>/modules
  # ("Cannot find module 'discord_desktop_core'"). Turn it off in build_info.json and point
  # Discord at the modules in the store, like nixpkgs#596428. This also stops the "manual
  # update required" prompt without relying on SKIP_HOST_UPDATE in settings.json, which the
  # nixpkgs wrapper cannot write when that file is empty or malformed.
  # Drop this once the pinned nixpkgs has that change.
  manifest = builtins.toJSON (
    prev.lib.mapAttrs (_: m: { installedVersion = m.version; }) source.modules
  );
  discordBase = prev.discord.override { inherit source; };
  unwrapped = discordBase.unwrappedDiscord.overrideAttrs (old: {
    nativeBuildInputs = old.nativeBuildInputs ++ [ final.jq ];
    postInstall = (old.postInstall or "") + ''
      d=$out/opt/Discord
      echo ${prev.lib.escapeShellArg manifest} > $d/modules/installed.json
      mkdir -p $d/modules/pending
      jq --arg root "$d/modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
        $d/resources/build_info.json > build_info.json
      install -m444 build_info.json $d/resources/build_info.json
    '';
  });
in
{
  discord = discordBase.override { unwrappedDiscord = unwrapped; };
}
