{ lib, buildGoModule, src }:

buildGoModule {
  pname = "runpod-cli";
  version = "0.5.0";
  inherit src;

  # Standard library only, nothing to vendor.
  vendorHash = null;

  ldflags = [
    "-s"
    "-w"
    "-X main.version=0.5.0"
  ];

  # The module builds as bin/runpod-cli; the command is `runpod`.
  postInstall = ''
    mv $out/bin/runpod-cli $out/bin/runpod
  '';

  meta = {
    description = "RunPod API CLI: pods, serverless endpoints, queue/workers, jobs";
    mainProgram = "runpod";
    platforms = lib.platforms.linux;
  };
}
