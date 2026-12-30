# NixOS VM test of what decides at the login screen: greetd, its PAM services and the face
# module's place in them (ashd: modules/desktop/session.nix; here: hosts/surface/face.nix).
#
#   nix build .#checks.x86_64-linux.greeter-pam -L     # no GPU needed; without KVM it runs
#                                                      # too, only slower
#
# Two machines: `face` has ashd.greeter.face.enable = true through the laptop's own face.nix,
# `plain` has it off (the desktop). greetd, PAM, logind and the generated /etc/pam.d are the
# real ones. Stood in for, inside this test only:
#   - the greeter: a script instead of niri + ashd-greeter (nothing can draw here), which
#     speaks greetd's protocol like ashd-greeter does and takes its orders from a file;
#   - pam_howdy.so: answers what /run/fake-howdy/mode says and counts its calls. Its setcred
#     answers PAM_IGNORE, like the real one. The file can be taken away ("missing").
# So real howdy, the camera and the drawn greeter are NOT covered.
{ pkgs, inputs }:

let
  inherit (pkgs) lib;

  fakeHowdyModule = pkgs.runCommandCC "fake-pam-howdy" { buildInputs = [ pkgs.linux-pam ]; } ''
    cat > fake.c <<'C'
    #include <stdio.h>
    #include <string.h>
    #include <security/pam_modules.h>
    #include <security/pam_ext.h>

    int pam_sm_authenticate(pam_handle_t *pamh, int flags, int argc, const char **argv) {
      const char *user = NULL;
      const void *service = NULL;
      char mode[32] = "";
      pam_get_user(pamh, &user, NULL);
      pam_get_item(pamh, PAM_SERVICE, &service);
      FILE *f = fopen("/run/fake-howdy/calls", "a");
      if (f) { fprintf(f, "%s %s\n", (const char *)service, user); fclose(f); }
      f = fopen("/run/fake-howdy/mode", "r");
      if (f) { if (fscanf(f, "%31s", mode) != 1) mode[0] = 0; fclose(f); }
      pam_info(pamh, "Attempting facial authentication");
      if (!strcmp(mode, "match")) return PAM_SUCCESS;
      if (!strcmp(mode, "unavailable")) return PAM_AUTHINFO_UNAVAIL;
      if (!strcmp(mode, "ignore")) return PAM_IGNORE;
      return PAM_AUTH_ERR;
    }
    int pam_sm_setcred(pam_handle_t *pamh, int flags, int argc, const char **argv) {
      return PAM_IGNORE;
    }
    C
    mkdir -p $out
    $CC -shared -fPIC -Wall -o $out/pam_howdy.so fake.c -lpam
  '';

  # services.howdy.package: the module is reached through /run, so that it can go missing.
  fakeHowdy = pkgs.runCommand "fake-howdy" { } ''
    mkdir -p $out/lib/security
    ln -s /run/fake-howdy/pam_howdy.so $out/lib/security/pam_howdy.so
  '';

  # The user's session: says who it is, ends on `logout`.
  session = pkgs.writeShellScript "stand-in-session" ''
    PATH=${lib.makeBinPath [ pkgs.coreutils ]}
    echo "$(id -un) $XDG_SESSION_ID" > /run/stand-in-session/who
    until [ -e /run/stand-in-session/logout ]; do sleep 0.2; done
    rm -f /run/stand-in-session/who
  '';

  # Orders come as /run/stand-in/job, answers go to /run/stand-in/result.
  greeter = pkgs.writers.writePython3 "stand-in-greeter" { doCheck = false; } ''
    import json, os, pathlib, socket, struct, sys, time

    run = pathlib.Path("/run/stand-in")
    scan = pathlib.Path("/run/ashd-greeter/scan")
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.connect(os.environ["GREETD_SOCK"])

    def recv(n):
        data = b""
        while len(data) < n:
            part = sock.recv(n - len(data))
            if not part:
                sys.exit("greetd closed the connection")
            data += part
        return data

    def ask(**request):
        body = json.dumps(request).encode()
        sock.sendall(struct.pack("=I", len(body)) + body)
        return json.loads(recv(struct.unpack("=I", recv(4))[0]))

    def start():
        return ask(type="start_session", cmd=["${session}"], env=[])

    def done(**result):
        (run / "result.new").write_text(json.dumps(result))
        (run / "result.new").rename(run / "result")

    def login(job):
        # As ashd-greeter does: a request for a scan right before the conversation, or none.
        if scan.parent.is_dir():
            scan.unlink(missing_ok=True)
            if job.get("scan"):
                scan.write_text(job["scan"])
        prompts = 0
        reply = ask(type="create_session", username=job["user"])
        while reply["type"] == "auth_message":
            if reply["auth_message_type"] in ("secret", "visible"):
                prompts += 1
                if "early" in job:  # try to start with the question unanswered
                    reply = start()
                    break
                reply = ask(type="post_auth_message_response", response=job.get("password", ""))
            else:
                reply = ask(type="post_auth_message_response", response=None)
        granted = reply["type"] == "success"
        late = None
        if granted:
            reply = start()
            if reply["type"] != "success":
                sys.exit(f"granted, but not started: {reply}")
        else:
            late = start()["type"]  # and try to start after the refusal
            ask(type="cancel_session")
        done(granted=granted, prompts=prompts, reply=reply, start_after_refusal=late)
        return granted

    with open(run / "starts", "a") as f:
        f.write(f"{os.getpid()} {os.getuid()} {os.environ.get('XDG_SESSION_ID')}\n")
    while True:
        try:
            job = json.loads((run / "job").read_text())
        except FileNotFoundError:
            time.sleep(0.1)
            continue
        (run / "job").unlink()
        if job.get("exit"):
            sys.exit(0)
        elif job.get("start_only"):
            done(reply=start())
        elif login(job):
            sys.exit(0)
  '';

  common = { config, lib, pkgs, ... }: {
    imports = [
      # The ashd.* options without the rest of the desktop, and the module under test.
      ({ config, lib, pkgs, inputs, ... }@args: removeAttrs (import "${inputs.ashd}/modules/desktop" args) [ "imports" ])
      "${inputs.ashd}/modules/desktop/session.nix"
    ];

    ashd = {
      enable = true;
      greeter.kind = "ashd";
      # Named in the generated files only, never run here.
      package = pkgs.emptyDirectory;
      niriPackage = pkgs.emptyDirectory;
    };
    services.greetd.settings.default_session.command = lib.mkForce "${greeter}";
    # In the `login` stack of both hosts (ashd: modules/desktop/portals.nix).
    services.gnome.gnome-keyring.enable = true;

    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
      password = "right-in-this-vm";
    };
    users.users.bob = {
      isNormalUser = true;
      uid = 1001;
      password = "bob-in-this-vm";
    };

    # The test framework gives root an empty password, which `login` (nullok) lets in.
    users.users.root = {
      hashedPasswordFile = null;
      hashedPassword = "!";
    };

    environment.systemPackages = [ pkgs.pamtester ];
    systemd.tmpfiles.rules = [
      "d /run/stand-in 0755 greeter greeter - -"
      "d /run/stand-in-session 1777 root root - -"
      "d /run/fake-howdy 0755 root root - -"
      "L+ /run/fake-howdy/pam_howdy.so - - - - ${fakeHowdyModule}/pam_howdy.so"
    ];
    virtualisation = {
      memorySize = 1024;
      cores = 2;
    };
  };

  # Why the first version of the face rules broke the greeter (2026-12-25): that stack and
  # cuts of it, asked for setcred with and without an authentication before it.
  exec = control: "auth ${control} ${pkgs.linux-pam}/lib/security/pam_exec.so quiet seteuid ${pkgs.coreutils}/bin/false";
  howdy = control: "auth ${control} ${fakeHowdy}/lib/security/pam_howdy.so";
  permit = "auth required ${pkgs.linux-pam}/lib/security/pam_permit.so";
  login = "auth substack login";
  one = module: "auth [default=ok] ${pkgs.linux-pam}/lib/security/${module}";
  traps = {
    # One module, whatever it answers is the stack's answer.
    one-exec = [ (exec "[default=ok]") ];
    one-howdy = [ (howdy "[default=ok]") ];
    one-permit = [ (one "pam_permit.so") ];
    one-unix = [ (one "pam_unix.so likeauth nullok") ];
    one-deny = [ (one "pam_deny.so") ];
    only-login = [ login ];
    shipped = [ (exec "[success=ignore default=1]") (howdy "[success=1 default=ignore]") login permit ];
    no-exec = [ (howdy "[success=1 default=ignore]") login permit ];
    no-login = [ (exec "[success=ignore default=1]") (howdy "[success=1 default=ignore]") permit ];
    no-permit = [ (exec "[success=ignore default=1]") (howdy "sufficient") login ];
    exec-ignored = [ (exec "[success=ignore ignore=ignore default=1]") (howdy "sufficient") login ];
  };
in
pkgs.testers.runNixOSTest {
  name = "ashd-greeter-pam";

  node.specialArgs = {
    inherit inputs;
    # The greeter's face sign-in is Howdy's (the ashd module knows no other), so the test keeps
    # that backend whatever answers at the laptop's lock screen and sudo (Gaze since 2026-12-29).
    hostVars = lib.recursiveUpdate (import ../hosts/surface/vars.nix) {
      face = { backend = "howdy"; gaze = false; };
    };
  };

  nodes.face = {
    # face.nix names services.gaze even when it is off; the laptop imports its module in default.nix.
    imports = [ common inputs.gaze.nixosModules.default ../hosts/surface/face.nix ];
    services.howdy.package = fakeHowdy;
    # Whatever the laptop has at the moment: this machine is about the face.
    ashd.greeter.face.enable = lib.mkForce true;
    environment.etc = lib.mapAttrs' (name: lines: lib.nameValuePair "pam.d/trap-${name}" {
      text = lib.concatLines lines;
    }) traps;
  };
  nodes.plain = common;

  testScript = ''
    import json

    RIGHT = "right-in-this-vm"


    def ok(m, what):
        print(f"PROVEN [{m.name}] {what}")


    def starts(m):
        return len(m.succeed("cat /run/stand-in/starts 2>/dev/null || true").splitlines())


    def restarts(m):
        return int(m.succeed("systemctl show -P NRestarts greetd").strip())


    def greeter_up(m, count):
        """The greeter runs for the count-th time, in a logind session of its own."""
        try:
            m.wait_until_succeeds(f"[ $(cat /run/stand-in/starts | wc -l) -eq {count} ]", timeout=300)
        except Exception:
            print(m.execute("journalctl -b --no-pager -u greetd; systemctl status greetd; cat /etc/pam.d/greetd*")[1])
            raise
        pid, uid, sid = m.succeed("tail -n1 /run/stand-in/starts").split()
        assert uid == m.succeed("id -u greeter").strip()
        m.succeed(f"kill -0 {pid}")
        show = m.succeed(f"loginctl show-session {sid} -p Class -p Name")
        assert "Class=greeter" in show and "Name=greeter" in show, show
        m.succeed("systemctl is-active greetd")
        assert m.succeed("systemctl show -P Result greetd").strip() == "success"


    def order(m, **job):
        m.succeed("rm -f /run/stand-in/result")
        m.succeed(f"echo '{json.dumps(job)}' > /run/stand-in/job.new && mv /run/stand-in/job.new /run/stand-in/job")


    def result(m):
        m.wait_until_succeeds("test -e /run/stand-in/result", timeout=300)
        return json.loads(m.succeed("cat /run/stand-in/result"))


    def calls(m):
        return m.succeed("cat /run/fake-howdy/calls 2>/dev/null || true").split("\n")[:-1]


    def refused(m, what, scanned=0, **job):
        before, count = calls(m), starts(m)
        order(m, **job)
        r = result(m)
        assert not r["granted"], f"{what}: {r}"
        assert r["start_after_refusal"] == "error", f"{what}: {r}"
        assert len(calls(m)) - len(before) == scanned, f"{what}: {calls(m)}"
        # The same greeter goes on, and nobody got a session.
        assert starts(m) == count, what
        m.fail("test -e /run/stand-in-session/who")
        ok(m, f"refused: {what}")


    def signs_in(m, what, scanned=0, prompts=1, **job):
        """In, a session as that user, out again, and the greeter is back."""
        before, count, r0 = calls(m), starts(m), restarts(m)
        m.succeed("rm -f /run/stand-in-session/*")
        order(m, **job)
        r = result(m)
        assert r["granted"], f"{what}: {r}"
        assert r["prompts"] == prompts, f"{what}: {r}"
        assert len(calls(m)) - len(before) == scanned, f"{what}: {calls(m)}"
        m.wait_until_succeeds("test -s /run/stand-in-session/who", timeout=300)
        who, sid = m.succeed("cat /run/stand-in-session/who").split()
        assert who == job["user"], who
        show = m.succeed(f"loginctl show-session {sid} -p Class -p Name")
        assert "Class=user" in show and f"Name={who}" in show, show
        m.succeed("touch /run/stand-in-session/logout")
        greeter_up(m, count + 1)
        assert restarts(m) == r0, "greetd itself had to be restarted"
        ok(m, f"signed in: {what}; after the log out the greeter is back")


    def mode(m, value):
        m.succeed(f"echo {value} > /run/fake-howdy/mode")


    start_all()
    for m in (face, plain):
        # The driver gives a machine five minutes from the first command on; without KVM on a
        # busy host a boot takes longer, so let the console say that it is there.
        m.wait_for_console_text("Reached target.*Multi-User System")
        m.wait_for_unit("multi-user.target")
        print(m.succeed("tail -n +1 /etc/pam.d/greetd* /etc/pam.d/login"))

    for m in (face, plain):
        with subtest(f"{m.name}: the greeter's session"):
            greeter_up(m, 1)
            assert restarts(m) == 0
            ok(m, "greetd starts the greeter, no restart")
            # A greeter that ends without a login (a crash): greetd ends too and systemd
            # starts it again, once.
            for n in (1, 2):
                order(m, exit=True)
                greeter_up(m, n + 1)
                assert restarts(m) == n
            m.sleep(8)
            assert starts(m) == 3 and restarts(m) == 2
            m.fail("systemctl is-failed greetd")
            ok(m, "a greeter that exits is started again, once each time")

    for m in (face, plain):
        with subtest(f"{m.name}: password, no face asked for"):
            mode(m, "match")  # must not matter
            signs_in(m, "right password", user="alice", password=RIGHT)
            refused(m, "wrong password", user="alice", password="wrong")
            refused(m, "empty password", user="alice", password="")
            refused(m, "another user's password", user="bob", password=RIGHT)
            refused(m, "unknown user", user="nobody-here", password=RIGHT)
            refused(m, "the greeter's own user", user="greeter", password="")
            signs_in(m, "right password after refusals", user="alice", password=RIGHT)

        with subtest(f"{m.name}: greetd's protocol gives no way round PAM"):
            refused(m, "start with the password question open", user="alice", early=True)
            order(m, start_only=True)
            assert result(m)["reply"]["type"] == "error"
            m.fail("test -e /run/stand-in-session/who")
            ok(m, "refused: start without any authentication")

    with subtest("face: asked for, but it does not recognise anyone"):
        for how in ("no-match", "unavailable", "ignore"):
            mode(face, how)
            signs_in(face, f"face {how}, right password", scanned=1, user="alice", scan="alice", password=RIGHT)
            refused(face, f"face {how}, wrong password", scanned=1, user="alice", scan="alice", password="wrong")

    with subtest("face: asked for, but the module is missing"):
        mode(face, "match")
        face.succeed("mv /run/fake-howdy/pam_howdy.so /run/fake-howdy/away")
        signs_in(face, "face module missing, right password", user="alice", scan="alice", password=RIGHT)
        refused(face, "face module missing, wrong password", user="alice", scan="alice", password="wrong")
        face.succeed("mv /run/fake-howdy/away /run/fake-howdy/pam_howdy.so")

    with subtest("face: asked for and recognised"):
        signs_in(face, "face recognised, no password asked", scanned=1, prompts=0, user="alice", scan="alice")
        # One request is one scan, for the user it names.
        refused(face, "the request is used up", user="alice", password="wrong")
        refused(face, "the request names someone else", user="alice", scan="bob", password="wrong")
        face.fail("test -e /run/ashd-greeter/scan")

    with subtest("plain: a request changes nothing where the face is off"):
        plain.succeed("install -d -o greeter -g greeter /run/ashd-greeter")
        signs_in(plain, "request ignored, right password", user="alice", scan="alice", password=RIGHT)
        refused(plain, "request ignored, wrong password", user="alice", scan="alice", password="wrong")

    with subtest("the PAM services themselves"):
        for m in (face, plain):
            # Nothing in these stacks says yes by itself.
            m.fail("grep -E '^auth.*pam_permit' /etc/pam.d/greetd* /etc/pam.d/login")
        # The greeter's own service has no face in it and authenticates nobody without a password.
        plain.fail("test -e /etc/pam.d/greetd-greeter")
        assert face.succeed("cat /etc/pam.d/greetd-greeter") == plain.succeed("cat /etc/pam.d/greetd")
        ok(face, "greetd-greeter is the stack the greeter has where the face is off")
        n = len(calls(face))
        for user in ("alice", "greeter", "root"):
            face.succeed(f"echo -n {user} > /run/ashd-greeter/scan")
            face.fail(f"echo wrong | pamtester greetd-greeter {user} authenticate")
            face.fail(f"echo wrong | pamtester login {user} authenticate")
        assert len(calls(face)) == n, calls(face)
        face.succeed("rm /run/ashd-greeter/scan")
        ok(face, "refused: greetd-greeter and login with a wrong password; the face is not asked there")
        # setcred without an authentication (a greeter, greetd's initial_session).
        setcred = "'setcred(PAM_ESTABLISH_CRED)'"
        face.succeed(f"pamtester greetd-greeter greeter {setcred}")
        for m in (face, plain):
            m.succeed(f"pamtester greetd greeter {setcred}")
        journal = face.succeed("journalctl -b --no-pager -u greetd")
        assert "pam_unix(greetd-greeter:session): session opened for user greeter" in journal
        assert "pam_unix(greetd:session): session opened for user alice" in journal
        assert "pam_unix(greetd-greeter:session): session opened for user alice" not in journal
        assert "pam_unix(greetd:session): session opened for user greeter" not in journal
        # greetd's own setcred calls, at the start and at the end of every session above.
        for m in (face, plain):
            assert "pam_setcred" not in m.succeed("journalctl -b --no-pager -u greetd")
        ok(face, "greeter sessions go through greetd-greeter, users' through greetd")

    with subtest("why the first version of the face rules broke the greeter"):
        IGNORED = "should be ignored by PAM dispatch"
        SET = "credential info has successfully been set"

        def probe(name, auth=""):
            cmd = f"echo {RIGHT} | pamtester trap-{name} alice {auth} 'setcred(PAM_ESTABLISH_CRED)' 2>&1"
            out = face.execute(cmd)[1].strip().splitlines()[-1]
            print(f"CAUSE setcred {'after authenticate' if auth else 'alone':18} trap-{name:12} -> {out}")
            return out

        answers = {name: probe(name) for name in "${lib.concatStringsSep " " (lib.attrNames traps)}".split()}
        for name in ("one-exec", "one-howdy", "shipped", "no-login", "no-permit"):
            assert IGNORED in answers[name], name
        for name in ("one-permit", "one-unix", "only-login", "no-exec", "exec-ignored"):
            assert SET in answers[name], name
        assert SET not in answers["one-deny"] and IGNORED not in answers["one-deny"]
        for name in ("shipped", "no-permit", "exec-ignored"):
            assert SET in probe(name, "authenticate"), name
  '';
}
