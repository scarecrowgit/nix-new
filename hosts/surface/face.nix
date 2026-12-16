# Face unlock with the Windows Hello IR camera: Howdy (PAM) + linux-enable-ir-emitter.
#
# On the Surface Laptop 4 the front camera is a plain USB (UVC) device with two interfaces,
# colour (video0) and IR (video2), as seen from the installer on this very laptop; no IPU6
# driver is involved. Whether the IR LEDs light up on their own is still to be seen.
# Steps after the first boot (README, "Вход по лицу"):
#
#   1. `sudo howdy test`: a grey IR picture means vars.nix `face.device` is right.
#   2. If `sudo howdy test` shows a dark picture: `sudo linux-enable-ir-emitter configure`,
#      then `face.emitter = true` in vars.nix and rebuild (the service replays it on boot
#      and after sleep).
#   3. `sudo howdy add` to record the face model (several times, with/without glasses).
#
# Howdy is "sufficient", never "required": a face lets you in, the password always still
# works, and without a model or camera Howdy just gives way to the password. It can be
# fooled by a good photo, so it only covers the session-level prompts below; the disk
# (LUKS) and SSH stay password/key only (and Howdy aborts by itself over SSH and with the
# lid closed).
{ hostVars, lib, pkgs, ... }:

let
  face = hostVars.face;
in
lib.mkIf face.enable {
  services.howdy = {
    enable = true;
    control = "sufficient";
    settings = {
      video = {
        device_path = face.device;
        # IR frames are darker than webcam ones; Howdy skips frames darker than this
        # (percent of black pixels). 60 often drops every IR frame.
        dark_threshold = 90;
      };
      core = {
        detection_notice = true; # "Attempting face detection" in the greeter / sudo
        abort_if_ssh = true;
        abort_if_lid_closed = true;
      };
    };
  };

  # Howdy's own default would put it in front of every PAM service (su, chsh, passwd,
  # ...). Only these:
  security.pam.howdy.enable = false;
  security.pam.services = lib.genAttrs [
    # The ashd greeter: greetd's PAM service is only `substack login`, so it goes here (the
    # tty login gets it too). greetd runs PAM before asking, so a face skips the password.
    "login"
    "ashd-lock" # the lock screen: it only calls PAM after Enter with something typed (see README)
    "sudo"
    "polkit-1"
  ] (_: { howdy.enable = true; });

  services.linux-enable-ir-emitter = lib.mkIf face.emitter {
    enable = true;
    device = face.emitterDevice;
  };

  # `v4l2-ctl --list-devices` to find the IR node.
  environment.systemPackages = [ pkgs.v4l-utils ];
}
