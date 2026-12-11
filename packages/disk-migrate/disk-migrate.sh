# disk-migrate: one-shot move of home onto the NVMe, cold folders onto archive.
# Spec and runbook: docs/superpowers/specs/2026-12-11-disk-layout-design.md
#
#   disk-migrate home             copy home to storage, cold folders to archive
#   disk-migrate cleanup [--yes] [--force]
#                                 after the reboot: delete the old home copy on root
#
# Defaults come from hosts/Ivant-main/disk-layout.nix (DM_DEFAULT_*); every DM_*
# can be overridden, and DM_SKIP_CHECKS=1 skips the root/mount/process checks
# (tests only).

DM_USER=${DM_USER:-$DM_DEFAULT_USER}
DM_HOME=${DM_HOME:-/home/$DM_USER}
DM_STORAGE_HOME=${DM_STORAGE_HOME:-$DM_DEFAULT_STORAGE_HOME}
DM_ARCHIVE_HOME=${DM_ARCHIVE_HOME:-$DM_DEFAULT_ARCHIVE_HOME}
DM_TO_ARCHIVE=${DM_TO_ARCHIVE-$DM_DEFAULT_TO_ARCHIVE}
DM_KEPT=${DM_KEPT-$DM_DEFAULT_KEPT}
DM_BACK=${DM_BACK-$DM_DEFAULT_BACK}
DM_SKIP_CHECKS=${DM_SKIP_CHECKS:-0}
MARKER=$DM_STORAGE_HOME/.disk-migrate-done
ROOT_VIEW=/run/disk-migrate/root

mapfile -t TO_ARCHIVE < <(printf '%s\n' "$DM_TO_ARCHIVE" | sed '/^$/d')
mapfile -t KEPT < <(printf '%s\n' "$DM_KEPT" | sed '/^$/d')
mapfile -t BACK < <(printf '%s\n' "$DM_BACK" | sed '/^$/d')

die() { echo "disk-migrate: $*" >&2; exit 1; }
copy() { rsync -aHAX --numeric-ids "$@"; }

require_root_and_disks() {
  [ "$(id -u)" -eq 0 ] || die "run as root"
  mountpoint -q /mnt/storage || die "/mnt/storage is not mounted"
  mountpoint -q /mnt/archive || die "/mnt/archive is not mounted"
}

# The user manager lingers (users.users.*.linger), so logging out is not enough.
# Runs from a TTY login + sudo: only this script's own chain of parents (login
# shell, sudo) is spared; anything else of the user, in this session or not,
# blocks the copy because it could keep writing to the old home.
own_scope() { sed -n 's|.*/\(session-[^/]*\.scope\)$|\1|p' /proc/self/cgroup; }

ancestors() {
  local pid=$$
  while [ "$pid" -gt 1 ]; do
    echo "$pid"
    pid=$(ps -o ppid= -p "$pid" | tr -d ' ')
  done
}

stop_user() {
  local uid own own_id s pid left=()
  own=$(own_scope)
  [ -n "$own" ] || die "run from a TTY login session (Ctrl+Alt+F3), not from the graphical session"
  own_id=${own#session-}
  own_id=${own_id%.scope}
  uid=$(id -u "$DM_USER")
  systemctl stop "user@$uid.service" || true
  for s in $(loginctl list-sessions --no-legend | awk -v u="$DM_USER" '$3 == u { print $1 }'); do
    [ "$s" = "$own_id" ] || loginctl terminate-session "$s" || true
  done
  sleep 3
  local keep
  keep=" $(ancestors | tr '\n' ' ') "
  for pid in $(pgrep -u "$DM_USER"); do
    [[ $keep == *" $pid "* ]] || left+=("$pid")
  done
  if [ "${#left[@]}" -gt 0 ]; then
    ps -o pid,cmd -p "${left[@]}" >&2 || true
    die "processes of $DM_USER are still running; stop them and retry"
  fi
}

cmd_home() {
  if [ "$DM_SKIP_CHECKS" != 1 ]; then
    require_root_and_disks
    ! mountpoint -q "$DM_HOME" || die "$DM_HOME is already a mount point: home was migrated"
    stop_user
  fi

  # Everything except the paths handled below. --delete makes reruns converge;
  # excluded paths are never deleted on the destination.
  local p excludes=()
  for p in "${TO_ARCHIVE[@]}" "${KEPT[@]}" "${BACK[@]}"; do excludes+=(--exclude "/$p"); done
  mkdir -p "$DM_STORAGE_HOME"
  echo "home -> $DM_STORAGE_HOME"
  copy --delete "${excludes[@]}" "$DM_HOME/" "$DM_STORAGE_HOME/"

  # Cold folders: merged into archive (never --delete), linked back by home-manager.
  for p in "${TO_ARCHIVE[@]}"; do
    if [ -d "$DM_HOME/$p" ] && [ ! -L "$DM_HOME/$p" ]; then
      echo "$p -> $DM_ARCHIVE_HOME/$p"
      mkdir -p "$DM_ARCHIVE_HOME/$p"
      copy "$DM_HOME/$p/" "$DM_ARCHIVE_HOME/$p/"
    fi
  done

  # Links to archive that become real directories on storage again.
  # (KEPT links are left out on purpose: home-manager recreates them.)
  local src
  for p in "${BACK[@]}"; do
    src=$DM_HOME/$p
    if [ -L "$src" ]; then src=$(readlink -f "$src"); fi
    if [ -d "$src" ]; then
      echo "$p: $src -> $DM_STORAGE_HOME/$p"
      mkdir -p "$DM_STORAGE_HOME/$p"
      copy --delete "$src/" "$DM_STORAGE_HOME/$p/"
    fi
  done

  date -Is >"$MARKER"
  chown --reference="$DM_STORAGE_HOME" "$MARKER"
  cat <<EOF

Copied. The old home on root is untouched until 'disk-migrate cleanup'.
Next:
  nixos-rebuild boot --flake /home/$DM_USER/nix-new#$(hostname)
  reboot
  # then check: findmnt $DM_HOME; findmnt /tmp
  disk-migrate cleanup
EOF
}

cmd_cleanup() {
  local yes=0 force=0 arg
  for arg in "$@"; do
    case "$arg" in
      --yes) yes=1 ;;
      --force) force=1 ;;
      *) die "usage: disk-migrate cleanup [--yes] [--force]" ;;
    esac
  done
  [ -f "$MARKER" ] || die "no $MARKER: run 'disk-migrate home' first"

  local old
  if [ "$DM_SKIP_CHECKS" = 1 ]; then
    old=$DM_OLD_HOME
  else
    require_root_and_disks
    mountpoint -q "$DM_HOME" || die "$DM_HOME is not a mount point: the storage bind is not active"
    local src dev
    src=$(findmnt -n -o SOURCE "$DM_HOME")
    dev=$(findmnt -n -o SOURCE /mnt/storage)
    local expected="${dev}[${DM_STORAGE_HOME#/mnt/storage}]"
    [ "$src" = "$expected" ] || die "$DM_HOME comes from '$src', expected $expected"
    # A non-recursive bind of / shows what lies under the home mount point.
    mkdir -p "$ROOT_VIEW"
    mount --bind / "$ROOT_VIEW"
    trap 'umount "$ROOT_VIEW"' EXIT
    old=$ROOT_VIEW$DM_HOME
    [ "$(stat -c %d "$old")" != "$(stat -c %d "$DM_STORAGE_HOME")" ] \
      || die "$old is on the storage disk, refusing"
  fi
  [ -d "$old" ] || die "$old does not exist"
  ! [ "$old" -ef "$DM_STORAGE_HOME" ] || die "$old is the storage home itself, refusing"

  # Anything written to the old home after the copy is not on storage. Shell
  # history from the rebuild/reboot commands is expected and not worth stopping for.
  local newer
  newer=$(find "$old" -xdev -newer "$MARKER" ! -type d ! -name '.zsh_history*' -print | head -20)
  if [ -n "$newer" ] && [ "$force" != 1 ]; then
    echo "$newer" >&2
    die "these files in the old home changed after 'disk-migrate home' and are not on storage; copy what you need, then rerun with --force"
  fi

  echo "old home copy: $old ($(du -sh "$old" | cut -f1))"
  if [ "$yes" != 1 ]; then
    read -r -p "Delete it? [y/N] " answer
    [ "$answer" = y ] || die "aborted"
  fi
  find "$old" -mindepth 1 -maxdepth 1 -exec rm -rf --one-file-system {} +

  local p
  for p in "${BACK[@]}"; do
    if [ -d "$DM_STORAGE_HOME/$p" ] && [ ! -L "$DM_STORAGE_HOME/$p" ]; then
      echo "removing archive copy $DM_ARCHIVE_HOME/$p"
      rm -rf --one-file-system "${DM_ARCHIVE_HOME:?}/$p"
    fi
  done
  df -h / | tail -1
}

case "${1:-}" in
  home) cmd_home ;;
  cleanup) shift; cmd_cleanup "$@" ;;
  *) die "usage: disk-migrate home | cleanup [--yes] [--force]" ;;
esac
