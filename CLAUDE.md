# Rules for agents in this repository

Two machines share this repository: the desktop `Ivant-main` and the laptop `surface`.
Several agents may work on either of them at the same time. These rules keep them out of
each other's way and keep work from being lost.

## Where to work

- `~/nix-new` is only for `rebuild`: always on `master`, always clean. Do not edit files,
  switch branches or commit there.
- One task = one worktree + one branch, started from a fresh `origin/master`. The branch is
  `surface/<task>` or `pc/<task>`, after the machine it is started on.

  ```sh
  cd ~/nix-new && git fetch origin
  # laptop
  git worktree add ~/worktrees/<task>/nix-new -b surface/<task> origin/master
  # desktop (worktree-trim cleans this directory; it keeps uncommitted and unpushed work)
  git worktree add /mnt/storage/worktrees/<task>/nix-new -b pc/<task> origin/master
  ```

- Changes you did not make belong to another session or to the user: do not commit, stash,
  restore or delete them.

## Not losing work

- Commit after every finished step and push your own branch; never end a turn with
  uncommitted changes. If something is unfinished, commit it as `wip: ...` on your branch.
- Files move between the machines only through git. `rsync` is for builds only, into a
  directory of its own per task (`~/builds/nix-new-<task>` on the desktop), never over a
  checkout.

## Getting into master

Only when the user has asked for it, one branch at a time:

1. `git fetch origin && git rebase origin/master`
2. check: `nix eval` of both hosts' `config.system.build.toplevel.drvPath`; `cargo test` when
   `ashd/` changed (heavy builds run on the desktop)
3. `git push origin HEAD:master`, never with force. Rejected means the other machine was
   first: start again from 1.
4. `git pull --ff-only` in `~/nix-new` on both machines, then remove the worktree and branch.

Conflict in `flake.lock`: take the version from `master` and run
`nix flake update <input>` again for the input you were bumping. Do not merge it by hand.

## Activating a system

- `rebuild` (`nixos-rebuild switch`) only from `~/nix-new` on `master`; from a task branch it
  would roll back what another task has already activated.
- To try a branch, run `nixos-rebuild test --flake .#<host>` from its worktree, one task at a
  time per machine. A reboot or the next `rebuild` undoes it.
