# Face unlock with the Windows Hello IR camera: Howdy (PAM) + linux-enable-ir-emitter.
#
# On the Surface Laptop 4 the front camera is a plain USB (UVC) device with two interfaces,
# colour (video0) and IR (video2), as seen from the installer on this very laptop; no IPU6
# driver is involved. The IR LEDs strobe on their own while the IR node streams (checked on
# the laptop: frames alternate dark / lit), so linux-enable-ir-emitter is not needed and
# `face.emitter` stays false. What is left after the first boot (README, "Вход по лицу"):
#
#   1. `sudo howdy add` to record the face model (several times, with/without glasses).
#   2. `sudo howdy test`: a grey IR picture with a frame around the face.
#
# Howdy is "sufficient", never "required": a face lets you in, the password always still
# works, and without a model or camera Howdy just gives way to the password. It can be
# fooled by a good photo, so it only covers the session-level prompts below; the disk
# (LUKS) and SSH stay password/key only (and Howdy aborts by itself over SSH and with the
# lid closed).
#
# The login screen takes the face too, right after a boot (the user's choice, 2026-12-22;
# ashd.greeter.face, modules/desktop/session.nix). The tty takes the password only, and for
# sudo and polkit the face counts only for a while after the password was last typed (the
# rule phones use): see security.pam.services below.
{ config, hostVars, lib, pkgs, ... }:

let
  face = hostVars.face;

  # See security.pam.services below. Run by pam_exec as root (sudo and polkit's helper are
  # setuid), with PAM_USER in the environment and nothing else to rely on.
  faceFresh = pkgs.writeShellApplication {
    name = "face-fresh";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      dir=/run/face-fresh
      max=${toString face.passwordEverySeconds}
      user=''${PAM_USER:-}
      case "$user" in
        "" | *[!a-zA-Z0-9_.-]* | .*) exit 1 ;;
      esac
      case "''${1:-}" in
        check)
          rm -f "$dir/$user.pending"
          [ -f "$dir/$user" ] || exit 1
          age=$(( $(date +%s) - $(stat -c %Y "$dir/$user") ))
          [ "$age" -ge 0 ] && [ "$age" -lt "$max" ]
          ;;
        pending)
          mkdir -p "$dir"
          : > "$dir/$user.pending"
          ;;
        commit)
          if [ -e "$dir/$user.pending" ]; then
            rm -f "$dir/$user.pending"
            touch "$dir/$user"
          fi
          ;;
        *) exit 1 ;;
      esac
    '';
  };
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
  # Where the face is accepted:
  #   ashd-lock         always (the lock screen of a session someone already logged into; it
  #                     starts the check on a key press or after a resume, see README)
  #   sudo, polkit-1    only while the password is "fresh", see below
  #   greetd            off for now, see ashd.greeter.face below; else when the greeter asks for a
  #                     scan: once after a boot, on a key after a log out, on a click on the avatar
  #   login             never: the tty takes the password only
  security.pam.services =
    { ashd-lock.howdy.enable = true; }
    // lib.genAttrs [ "sudo" "polkit-1" ] (name: {
      howdy.enable = true;
      # The phone rule: the face only counts for a while after the password was typed.
      # /run/face-fresh/<user> is touched when a password is accepted for sudo or polkit and
      # is gone after a reboot (/run is a tmpfs), so the first sudo after a boot and the first
      # one after `face.passwordEverySeconds` (vars.nix) ask for the password; in between the
      # face is enough.
      #
      # The three rules only ever skip Howdy or leave a marker; none of them can fail the
      # authentication, and pam_unix keeps its place and its control, so a mistake here costs
      # the face, never the password:
      #   check   (before howdy)  clears a stale marker; skips howdy unless the stamp is fresh
      #   pending (after howdy)   reached only when the face did not log in: a password is next
      #   commit  (account)       runs after a successful login: a marker left by `pending`
      #                           means the password did it, so the stamp is renewed
      rules.auth.face-fresh-check = {
        order = config.security.pam.services.${name}.rules.auth.howdy.order - 50;
        control = "[success=ignore default=1]";
        modulePath = "${pkgs.linux-pam}/lib/security/pam_exec.so";
        args = [ "quiet" "seteuid" "${faceFresh}/bin/face-fresh" "check" ];
      };
      rules.auth.face-fresh-pending = {
        order = config.security.pam.services.${name}.rules.auth.howdy.order + 50;
        control = "optional";
        modulePath = "${pkgs.linux-pam}/lib/security/pam_exec.so";
        args = [ "quiet" "seteuid" "${faceFresh}/bin/face-fresh" "pending" ];
      };
      rules.account.face-fresh-commit = {
        order = config.security.pam.services.${name}.rules.account.unix.order + 50;
        control = "optional";
        modulePath = "${pkgs.linux-pam}/lib/security/pam_exec.so";
        args = [ "quiet" "seteuid" "${faceFresh}/bin/face-fresh" "commit" ];
      };
    });
  # Off for now. The first PAM stack for it kept greetd from starting the login screen; the present
  # one is proven by tests/greeter-pam.nix (`checks.x86_64-linux.greeter-pam`). `true` again once the
  # new login screen has been seen to work here with the password: one new thing at a time.
  ashd.greeter.face.enable = false;
  systemd.tmpfiles.rules = [ "d /run/face-fresh 0755 root root -" ];

  services.linux-enable-ir-emitter = lib.mkIf face.emitter {
    enable = true;
    device = face.emitterDevice;
  };

  # `v4l2-ctl --list-devices` to find the IR node.
  environment.systemPackages = [ pkgs.v4l-utils ];
}
