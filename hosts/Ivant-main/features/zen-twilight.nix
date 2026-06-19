{ hostVars, lib, pkgs, ... }:

let
  enabled = hostVars.features.zenTwilight or false;
in
{
  config = lib.mkIf enabled {
    environment.systemPackages = with pkgs; [
      twilight
    ];
  };
}
