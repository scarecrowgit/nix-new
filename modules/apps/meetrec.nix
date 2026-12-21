{ pkgs, inputs, ... }:

# Free, local stand-in for Fathom/Otter on Linux: `meetrec` records the mic and the
# call audio, then transcribes them locally (GigaAM v4 via sherpa-onnx, with the call
# split into speakers, named after the labels the Zoom window shows). Nothing records
# without being asked: when a Zoom meeting opens, the watcher shows a notification with
# «Записывать» / «Не записывать» buttons, and a recording it starts stops with the
# meeting; Mod+Alt+R toggles one by hand (any call app). Output lands in
# ~/Meetings/<date>_<time>/.
let
  meetrec = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.meetrec.override {
    myName = "Иван";
  };
in
{
  environment.systemPackages = [ meetrec ];

  systemd.user.services.meetrec-watch = {
    description = "Record and transcribe Zoom meetings (meetrec)";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" "pipewire.service" ];
    serviceConfig = {
      ExecStart = "${meetrec}/bin/meetrec watch";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
