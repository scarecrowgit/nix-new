# Google Antigravity: the desktop app (`antigravity`) and the terminal agent (`agy`).
{ inputs, pkgs, ... }:

{
  environment.systemPackages = [
    inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-hub

    # The locked nixpkgs is behind (1.1.19). Latest version, and its URL and sha512:
    # https://storage.googleapis.com/antigravity-public/antigravity-cli/latest, <version>/manifest.json
    (pkgs.antigravity-cli.overrideAttrs {
      version = "1.6.6";
      src = pkgs.fetchurl {
        url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.6-5246849309868032/linux-x64/cli_linux_x64.tar.gz";
        hash = "sha512-wJS8JvKOX+GAitncaDYssePTuqAt28dDHaha7naiQIh1Vss09BKBDMlThRsy5cuWZwE3ldV0sbz7tjfIn0nJag==";
      };
    })
  ];
}
