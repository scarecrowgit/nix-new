#!/usr/bin/env bash
# Tests for packages/disk-migrate on a throwaway directory tree.
#   nix build .#disk-migrate && bash tests/disk-migrate.sh ./result/bin/disk-migrate
set -u
BIN=$(realpath "$1")
[ -x "$BIN" ] || { echo "no executable at $1"; exit 2; }
pass=0 fail=0

ok()  { echo "PASS $1"; pass=$((pass + 1)); }
bad() { echo "FAIL $1: $2"; fail=$((fail + 1)); }
expect() { # name condition-command...
  local name=$1; shift
  if "$@"; then ok "$name"; else bad "$name" "$*"; fi
}

setup() {
  T=$(mktemp -d)
  H=$T/home S=$T/storage/home/u A=$T/archive
  mkdir -p "$H/.config" "$H/Downloads" "$H/Meetings" \
    "$A/Meetings" "$A/.mozilla" "$A/.config/dolphin_anty" "$A/.cargo/registry" "$T/storage/home"
  echo foo >"$H/.config/foo"
  echo a >"$H/Downloads/a"
  echo new >"$H/Meetings/new"
  echo old >"$A/Meetings/old"
  echo p >"$A/.mozilla/prefs"
  echo d >"$A/.config/dolphin_anty/profile"
  echo x >"$A/.cargo/registry/x"
  ln -s "$A/.mozilla" "$H/.mozilla"
  ln -s "$A/.config/dolphin_anty" "$H/.config/dolphin_anty"
  ln -s "$A/.cargo" "$H/.cargo"
  export DM_SKIP_CHECKS=1 DM_USER=$(id -un) DM_HOME=$H DM_STORAGE_HOME=$S DM_ARCHIVE_HOME=$A \
    DM_TO_ARCHIVE=$'Downloads\nMeetings' DM_KEPT=$'.mozilla\n.config/dolphin_anty' DM_BACK=.cargo \
    DM_OLD_HOME=$H
}
run() { "$BIN" "$@" >"$T/out" 2>&1; }

test_home() {
  setup
  run home || { bad test_home "exit $? $(tail -3 "$T/out")"; return; }
  expect home:copies-dotfiles      test "$(cat "$S/.config/foo" 2>/dev/null)" = foo
  expect home:cold-not-in-storage  test ! -e "$S/Downloads" -a ! -L "$S/Downloads"
  expect home:cold-on-archive      test "$(cat "$A/Downloads/a" 2>/dev/null)" = a
  expect home:kept-link-dropped    test ! -e "$S/.mozilla" -a ! -L "$S/.mozilla"
  expect home:nested-kept-dropped  test ! -e "$S/.config/dolphin_anty" -a ! -L "$S/.config/dolphin_anty"
  expect home:back-is-real-dir     test -d "$S/.cargo" -a ! -L "$S/.cargo"
  expect home:back-has-content     test "$(cat "$S/.cargo/registry/x" 2>/dev/null)" = x
  expect home:marker               test -f "$S/.disk-migrate-done"
  expect home:source-untouched     test "$(cat "$H/Downloads/a" 2>/dev/null)" = a
}

test_cold_merge() {
  setup
  run home || { bad test_cold_merge "exit $?"; return; }
  expect merge:keeps-old test -f "$A/Meetings/old"
  expect merge:adds-new  test -f "$A/Meetings/new"
}

test_rerun() {
  setup
  run home && run home || { bad test_rerun "exit $? $(tail -3 "$T/out")"; return; }
  expect rerun:same-result test "$(cat "$S/.config/foo")" = foo -a -d "$S/.cargo" -a ! -e "$S/Downloads"
}

test_cleanup_refuses_without_marker() {
  setup
  run home
  rm -f "$S/.disk-migrate-done"
  if run cleanup --yes; then bad refuse:exit "cleanup succeeded without marker"; else ok refuse:exit; fi
  expect refuse:old-home-intact test -f "$H/.config/foo"
  expect refuse:archive-back-kept test -f "$A/.cargo/registry/x"
}

test_cleanup_refuses_newer_old_home() {
  setup
  run home
  echo late >"$H/.config/written-after-copy"
  echo cmd >>"$H/.zsh_history"
  if run cleanup --yes; then bad newer:exit "cleanup ignored a file written after the copy"; else ok newer:exit; fi
  expect newer:lists-file grep -q written-after-copy "$T/out"
  expect newer:old-home-intact test -f "$H/.config/written-after-copy"
  run cleanup --yes --force || { bad newer:force "exit $?"; return; }
  expect newer:force-empties test -z "$(ls -A "$H")"
}

test_cleanup_ignores_zsh_history() {
  setup
  run home
  echo cmd >>"$H/.zsh_history"
  run cleanup --yes || { bad zsh-history "exit $? $(tail -3 "$T/out")"; return; }
  ok zsh-history
}

test_cleanup() {
  setup
  run home
  run cleanup --yes || { bad test_cleanup "exit $? $(tail -3 "$T/out")"; return; }
  expect cleanup:old-home-empty   test -d "$H" -a -z "$(ls -A "$H")"
  expect cleanup:archive-back-gone test ! -e "$A/.cargo"
  expect cleanup:archive-cold-kept test -f "$A/Downloads/a"
  expect cleanup:storage-intact    test -f "$S/.config/foo"
}

test_home
test_cold_merge
test_rerun
test_cleanup_refuses_without_marker
test_cleanup_refuses_newer_old_home
test_cleanup_ignores_zsh_history
test_cleanup
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
