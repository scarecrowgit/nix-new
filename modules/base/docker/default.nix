{ hostVars, pkgs, ... }:

{
  virtualisation.docker = {
    enable = true;
    # On the archive SATA SSD: images and volumes are bulk data, and the NVMe
    # (home, swap, nix builds) ran out of room.
    daemon.settings = {
      data-root = "/mnt/archive/docker";
    };
    # Reclaim disk space automatically: stopped containers, networks, build
    # cache and every image no container uses, once older than a week.
    # Volumes are never touched (they hold data).
    autoPrune = {
      enable = true;
      dates = "weekly";
      flags = [ "--all" "--filter" "until=168h" ];
    };
  };

  # /mnt/archive is mounted `nofail`: without it docker must not start and
  # lay down a fresh empty data-root on the root disk.
  systemd.services.docker.unitConfig.RequiresMountsFor = [ "/mnt/archive" ];

  users.users.${hostVars.userName}.extraGroups = [ "docker" ];

  environment.systemPackages = with pkgs; [
    docker-compose
  ];
}
