# Overlay to bump Discord stable past the version shipped in the pinned nixpkgs.
#
# nixpkgs pins Discord's release in sources.json, which lags slightly behind the
# live "stable" build, so the packaged client reports itself as outdated. This
# overlay overrides the `discord` package with the current upstream distro
# sources (1.0.156) and all its native modules.
#
# To refresh these hashes, copy `sources."linux-stable"` from:
#   https://raw.githubusercontent.com/NixOS/nixpkgs/master/pkgs/applications/networking/instant-messengers/discord/sources.json
final: prev:
let
  v = "1.0.156";
  base = "https://stable.dl2.discordapp.net/distro/app/stable/linux/x64/${v}";
  source = {
    version = v;
    kind = "distro";
    distro = {
      hash = "sha256-vvQ7e7rsk85mPCbNeb00d3OCUWUzUkFNYVctPYvBGRE=";
      url = "${base}/full.distro";
    };
    modules = {
      discord_arborium = { hash = "sha256-JUA2EDfYcRaVnU4zzhOKZ8Q0X8YafPhKJcUd0J+MztU="; url = "${base}/discord_arborium/1/full.distro"; version = 1; };
      discord_cloudsync = { hash = "sha256-J+lGNUKZJ+DtbQ8pXLUuw07T6MH7fyzblKr6fQ9bb2s="; url = "${base}/discord_cloudsync/1/full.distro"; version = 1; };
      discord_desktop_core = { hash = "sha256-21p4kuV4dJUvxNVWgYsVIxkyYohak7NxgscIYdlD0a0="; url = "${base}/discord_desktop_core/1/full.distro"; version = 1; };
      discord_dispatch = { hash = "sha256-P5FQFCzWsgrDNu7OoyI1mjStfBP5nM6C45fu42MoYv4="; url = "${base}/discord_dispatch/1/full.distro"; version = 1; };
      discord_erlpack = { hash = "sha256-nfgYCt0rHjlZUedu40sRThxp1TEdfB+9TXz31RFZ60k="; url = "${base}/discord_erlpack/1/full.distro"; version = 1; };
      discord_game_utils = { hash = "sha256-gAB1QY8QjHl6xogqQr1uxgYuuywQV+VcqMB5cAC0vNc="; url = "${base}/discord_game_utils/1/full.distro"; version = 1; };
      discord_krisp = { hash = "sha256-bmMDt2FshcCZA3eDZ+uVmxzCqgkTI81Zc6Wrrw3ZK/0="; url = "${base}/discord_krisp/1/full.distro"; version = 1; };
      discord_modules = { hash = "sha256-YVhJEFMOo8AmGFpET5sdTdLiRLO407t5Z6KCixKEjGk="; url = "${base}/discord_modules/1/full.distro"; version = 1; };
      discord_rpc = { hash = "sha256-Av9sjzLybZV9OD5WEteV0sHRDzNp8LiBUOb1V63oZv8="; url = "${base}/discord_rpc/1/full.distro"; version = 1; };
      discord_spellcheck = { hash = "sha256-O0p451X8HYslCd9QWJ/SbjQ+tIs3otCfxzBPmZjM6LI="; url = "${base}/discord_spellcheck/1/full.distro"; version = 1; };
      discord_sysimg = { hash = "sha256-9HxsiEhAPIpTRPoYYvsyakWJT6GaT+3/L1dvtxNZNhA="; url = "${base}/discord_sysimg/1/full.distro"; version = 1; };
      discord_utils = { hash = "sha256-qsB1dfte6qoD+nT0rZ+mJnn6L0p6OSeGVMWQobc9WM4="; url = "${base}/discord_utils/1/full.distro"; version = 1; };
      discord_voice = { hash = "sha256-icxv/ISGtR5d7ZdQaFzrspulK8KRYZfMzxzatX7/xhI="; url = "${base}/discord_voice/1/full.distro"; version = 1; };
      discord_zstd = { hash = "sha256-tndzE1U8DA+K4XGbX9jII7zrSiybG1qAqSzCwypSYYo="; url = "${base}/discord_zstd/1/full.distro"; version = 1; };
    };
  };
in
{
  discord = prev.discord.override { inherit source; };
}
