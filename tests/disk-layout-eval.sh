#!/usr/bin/env bash
# Eval-level checks for the disk layout (docs/superpowers/specs/2026-12-11-disk-layout-design.md).
# Run from the repo root: bash tests/disk-layout-eval.sh
set -u
c='.#nixosConfigurations.Ivant-main.config'
fail=0
check() { # name expected actual
  if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1: expected [$2] got [$3]"; fail=1; fi
}
ev() { nix eval --raw "$@" 2>&1 | tail -1; }
check home-bind   /mnt/storage/home/vxwwx "$(ev "$c.fileSystems.\"/home/vxwwx\".device")"
check home-nofail '[]' "$(nix eval --json "$c.fileSystems.\"/home/vxwwx\".options" --apply 'builtins.filter (o: o == "nofail")' 2>&1 | tail -1)"
check tmp-bind    /mnt/storage/tmp "$(ev "$c.fileSystems.\"/tmp\".device")"
check build-dir   /mnt/storage/nix-builds "$(ev "$c.nix.settings.build-dir")"
check storage-nofail '[]' "$(nix eval --json "$c.fileSystems.\"/mnt/storage\".options" --apply 'builtins.filter (o: o == "nofail")' 2>&1 | tail -1)"
check cargo-cap   yes "$(ev "$c.systemd.services.cargo-target-trim.serviceConfig.ExecStart" | grep -q -- '--max-size 10' && echo yes || echo no)"
links=$(nix eval --json "$c.home-manager.users.vxwwx.home.file" --apply 'f: builtins.filter (n: builtins.elem n ["Downloads" "Meetings" ".mozilla" ".Octo Browser" ".config/dolphin_anty"]) (builtins.attrNames f)' 2>&1 | tail -1)
check archive-links '[".Octo Browser",".config/dolphin_anty",".mozilla","Downloads","Meetings"]' "$links"
check no-cargo-link '[]' "$(nix eval --json "$c.home-manager.users.vxwwx.home.file" --apply 'f: builtins.filter (n: n == ".cargo" || n == ".local/share/opencode") (builtins.attrNames f)' 2>&1 | tail -1)"
# Pre-switch guard: on this machine the migration has not run yet, so `boot` and
# `switch` must be refused and `dry-activate` allowed.
# (preSwitchChecksScript is a getExe string: realise its derivation, then run it.)
psc=$(nix eval --raw "$c.system.preSwitchChecksScript" 2>/dev/null)
psc_drv=$(nix eval --raw "$c.system.preSwitchChecksScript" \
  --apply 'p: builtins.head (builtins.attrNames (builtins.getContext p))' 2>/dev/null)
nix build --no-link "$psc_drv^out" 2>/dev/null
[ -x "$psc" ] || { echo "FAIL guard: cannot build pre-switch checks"; exit 1; }
guard() { "$psc" /nonexistent "$1" >/dev/null 2>&1 && echo allowed || echo refused; }
check guard-boot   refused "$(guard boot)"
check guard-switch refused "$(guard switch)"
check guard-dry    allowed "$(guard dry-activate)"
check harness-back yes "$(nix eval --json --file hosts/Ivant-main/disk-layout.nix backFromArchive | grep -q '.harness/cargo-target' && echo yes || echo no)"
exit $fail
