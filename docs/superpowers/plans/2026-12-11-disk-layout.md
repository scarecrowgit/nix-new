# Disk Layout Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** home, `/tmp` and nix build-dir live on the NVMe (storage); cold folders are home-manager links to archive; a one-shot `disk-migrate` script moves the data.

**Architecture:** One data file (`hosts/Ivant-main/disk-layout.nix`) lists the paths; `storage.nix` reads it for mounts, a home-manager module for archive links, and the `disk-migrate` package for what to move. The script is run by the user as root from a TTY; nothing moves at rebuild time.

**Tech Stack:** NixOS modules, home-manager `mkOutOfStoreSymlink`, `writeShellApplication` (bash + shellcheck), rsync.

**Spec:** `docs/superpowers/specs/2026-12-11-disk-layout-design.md`

## Global Constraints

- No repartitioning; `/nix/store` stays on root.
- `/mnt/storage` and the `/home/vxwwx` bind have **no** `nofail`.
- Paths: home → `/mnt/storage/home/vxwwx`; `/tmp` → `/mnt/storage/tmp`; `nix.settings.build-dir = "/mnt/storage/nix-builds"`; archive root for links `/mnt/archive/home`.
- To archive: `Downloads Videos Pictures Documents Meetings`. Kept on archive: `.mozilla`, `.Octo Browser`, `.thunderbird`, `minecraft`, `multica_workspaces_desktop-api.multica.ai`, `.local/share/AyuGramDesktop`, `.config/dolphin_anty`, `.config/adspower_global`. Back from archive into home: `.cargo`, `.local/share/opencode`.
- cargo-target-trim `--max-size 10` (was 20).
- Do not `nixos-rebuild switch` this change: `boot` + reboot only (live bind over home/`/tmp`).
- Nothing is committed without the user's go-ahead; new files are `git add`ed so the flake sees them.

## Review Focus

1. `nixos-rebuild boot` + reboot **before** `disk-migrate home` → home bind source missing → boot stops. The script is runnable before the rebuild via `nix run .#disk-migrate`, and the runbook orders it first; `home` must create the storage copy so the bind succeeds.
2. Lingering user manager (`users.users.vxwwx.linger = true`) keeps processes alive after logout → `home` must stop `user@<uid>.service` and refuse while `pgrep -u vxwwx` finds anything. Test: SKIP_CHECKS covers only the test sandbox; the check function is called in the real path.
3. Rerunning `home` (e.g. after an aborted run) must be safe: rsync `--delete` into storage, merge into archive, never delete the source home.
4. A cold dir that already exists on archive (e.g. `Meetings` partially there) must be merged, not replaced. Test: `test_cold_merge`.
5. `cleanup` while home is **not** the bind (wrong boot, failed mount) would delete the only copy → must refuse unless `findmnt` shows `/home/vxwwx` sourced from storage and the done-marker exists. Test: `test_cleanup_refuses_without_marker`.

---

### Task 1: Layout data + mounts + build-dir + cargo cap

**Files:**
- Create: `hosts/Ivant-main/disk-layout.nix`
- Modify: `hosts/Ivant-main/storage.nix`, `modules/base/cleanup/default.nix:27-37`

**Interfaces:**
- Produces: `import ./disk-layout.nix` → `{ storageHome : str; archiveHome : str; toArchive : [str]; keptOnArchive : [str]; backFromArchive : [str]; }` (values from Global Constraints; `storageHome = "/mnt/storage/home/vxwwx"`, `archiveHome = "/mnt/archive/home"`).

- [ ] **Step 1: Failing checks** — each must print the expected value:
  ```bash
  c='.#nixosConfigurations.Ivant-main.config'
  nix eval --raw "$c.fileSystems.\"/home/vxwwx\".device"    # /mnt/storage/home/vxwwx
  nix eval --raw "$c.fileSystems.\"/tmp\".device"            # /mnt/storage/tmp
  nix eval --raw "$c.nix.settings.build-dir"                 # /mnt/storage/nix-builds
  nix eval --json "$c.fileSystems.\"/mnt/storage\".options"  # ["defaults"]
  nix eval --raw "$c.systemd.services.cargo-target-trim.serviceConfig.ExecStart" | grep -- '--max-size 10'
  ```
- [ ] **Step 2: Run them** — first three fail / differ now.
- [ ] **Step 3: Implement** — `disk-layout.nix` as above; in `storage.nix`: drop `nofail` from `/mnt/storage`; add `fileSystems."/home/vxwwx"` (bind, `depends = [ "/mnt/storage" ]`, no `nofail`); `/tmp` bind source → `/mnt/storage/tmp` (`depends` → `/mnt/storage`); `build-dir` → storage; tmpfiles `d /mnt/storage/tmp 1777 root root -`, `d /mnt/storage/nix-builds 0755 root root -`, `d /mnt/storage/home 0755 root root -`; remove the archive tmp/nix-builds rules; update comments (why: role split, boot-only apply). cleanup: `--max-size 10`, comment mentions Relax/nix-only Rust builds.
- [ ] **Step 4: Run Step 1 checks** — all print expected values.

### Task 2: Archive links (home-manager)

**Files:**
- Create: `hosts/Ivant-main/archive-links.nix`; Modify: `hosts/Ivant-main/default.nix` (imports)

**Interfaces:**
- Consumes: `disk-layout.nix` (`archiveHome`, `toArchive`, `keptOnArchive`).

- [ ] **Step 1: Failing check**
  ```bash
  nix eval --json '.#nixosConfigurations.Ivant-main.config.home-manager.users.vxwwx.home.file' \
    --apply 'f: builtins.filter (n: builtins.elem n ["Downloads" ".mozilla" ".config/dolphin_anty"]) (builtins.attrNames f)'
  # expect all three names
  ```
- [ ] **Step 2: Run** — returns `[]`.
- [ ] **Step 3: Implement** — `home.file.<p>.source = config.lib.file.mkOutOfStoreSymlink "${archiveHome}/${p}"` for every path in `toArchive ++ keptOnArchive`; tmpfiles `d "${archiveHome}/<p>" 0755 vxwwx users -` for `toArchive` so link targets exist. `.cargo`/opencode get no entry (they become real dirs; `~/.cargo/config.toml` stays managed by build-priority.nix).
- [ ] **Step 4: Run Step 1** — three names returned.

### Task 3: `disk-migrate` script

**Files:**
- Create: `packages/disk-migrate/default.nix`, `packages/disk-migrate/disk-migrate.sh`, `tests/disk-migrate.sh`
- Modify: `flake.nix` (packages: `disk-migrate`), `hosts/Ivant-main/storage.nix` (systemPackages)

**Interfaces:**
- Consumes: `disk-layout.nix`; package signature `{ writeShellApplication, rsync, util-linux, procps, systemd, layout }` where `layout` is that attrset; lists are baked in via `runtimeEnv` as newline-separated `DM_TO_ARCHIVE`, `DM_KEPT`, `DM_BACK`, plus `DM_STORAGE_HOME`, `DM_ARCHIVE_HOME`, `DM_USER=vxwwx`, `DM_HOME=/home/vxwwx`.
- Produces: `disk-migrate home | cleanup [--yes]`. Env overrides for tests: every `DM_*`, `DM_SKIP_CHECKS=1` (skip root/mount/process checks), `DM_OLD_HOME` (cleanup's view of the old home; default: `/` bind-mounted at `/run/disk-migrate/root` + `DM_HOME`).

Behaviour:
- `home`: checks (root; storage+archive are mountpoints; `DM_HOME` not a mountpoint; stop `user@uid` + `loginctl terminate-user`; no `pgrep -u`). `rsync -aHAX --numeric-ids --delete` home → storage, excluding `/<p>` for each `toArchive`; each `toArchive` dir → `rsync -aHAX` into `archive/<p>/` (merge, no delete); in the storage copy remove symlinks at `keptOnArchive` paths (HM recreates them); for each `backFromArchive`: if home has a symlink there, rsync `archive/<p>/` → `storage/<p>/` as a real dir. Write `$DM_STORAGE_HOME/.disk-migrate-done`. Print next steps.
- `cleanup`: refuse unless marker exists and (non-test) `findmnt -no SOURCE $DM_HOME` contains `/home/vxwwx` on the storage device; confirm (`--yes` skips); empty old home contents (keep the dir as mountpoint); delete `archive/<p>` for `backFromArchive`; print freed space.

- [ ] **Step 1: Write `tests/disk-migrate.sh <bin>`** — builds a fake tree in `mktemp -d` (home with `Downloads/a`, `Meetings/new`, `.mozilla` → fake archive link, `.cargo` → link to archive `.cargo/registry/x`, `.config/foo`), archive with `Meetings/old`; runs with `DM_SKIP_CHECKS=1` and overrides. Cases:
  - `test_home`: storage has `.config/foo`; no `Downloads`/`.mozilla` in storage; archive has `Downloads/a`; `.cargo` in storage is a real dir with `registry/x`; marker exists.
  - `test_cold_merge`: archive `Meetings` holds both `old` and `new`.
  - `test_rerun`: second `home` run exits 0, same result.
  - `test_cleanup_refuses_without_marker`: remove marker → `cleanup --yes` exits non-zero, old home untouched.
  - `test_cleanup`: with marker, `cleanup --yes` empties `DM_OLD_HOME`, removes archive `.cargo`, keeps archive `Downloads`.
- [ ] **Step 2: Run** `nix build .#disk-migrate` → fails (no package).
- [ ] **Step 3: Implement** package + script (shellcheck passes via writeShellApplication).
- [ ] **Step 4: Run** `nix build .#disk-migrate && bash tests/disk-migrate.sh ./result/bin/disk-migrate` → all cases PASS.

### Task 4: Whole-config check + runbook

**Files:** Modify: `docs/superpowers/specs/2026-12-11-disk-layout-design.md` (runbook section: exact commands below).

- [ ] **Step 1:** `git add` new files; `nix eval --raw .#nixosConfigurations.Ivant-main.config.system.build.toplevel.drvPath` → prints a `.drv` path.
- [ ] **Step 2:** Runbook in spec, in this order: log out → TTY as root → `nix run /home/vxwwx/nix-new#disk-migrate -- home` → `nixos-rebuild boot --flake /home/vxwwx/nix-new#Ivant-main` → `reboot` → check `findmnt /home/vxwwx`, `findmnt /tmp` → `sudo disk-migrate cleanup`.
