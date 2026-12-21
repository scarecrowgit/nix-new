"""Trim stale agent worktrees.

Layout: <root>/<task>/<repo or loose files>. A <repo> is a git worktree of
a main repository elsewhere (a `.git` file) or a standalone clone (a `.git`
directory). A task is stale once nothing in it has changed for --max-age
days: file mtimes (the .git internals and dependency/build dirs aside) and
the repo's HEAD reflog. A task with a process working inside is never stale.

In a stale task each repo goes only if it holds nothing unique:

  worktree  clean (no modified or untracked files) and HEAD on some branch
            or remote ref; removed with `git worktree remove`, so its branch
            and commits stay in the main repository.
  clone     clean, no stash, every local branch and HEAD contained in a
            remote ref; deleted.

When every repo in a stale task is gone, what is left of it (runbooks,
scripts, logs: hand work git never saw) moves to <root>/.attic/<task> and is
deleted from there after --attic-days. Media, archives and files over 2 MiB
are outputs, not hand work, and are deleted instead. A task that keeps a repo is left whole
and listed, so it can be dealt with by hand.
"""

import argparse
import os
import shutil
import subprocess
import sys
import time

# Not walked for the age check: generated, big, and touched by tooling.
SKIP_DIRS = {".git", "node_modules", "target", ".venv", "venv", "dist",
             ".next", ".turbo", "__pycache__", ".cache", "build"}

# Loose files dropped instead of kept in the attic.
LOOSE_MAX = 2 * 2**20
BULK_EXT = {".mp4", ".webm", ".mov", ".mkv", ".avi", ".png", ".jpg", ".jpeg",
            ".webp", ".gif", ".wav", ".mp3", ".zip", ".tar", ".gz", ".zst",
            ".xz", ".bz2", ".7z", ".iso", ".img", ".qcow2", ".safetensors",
            ".ckpt", ".pt", ".bin", ".pyc"}


def git(*args, cwd=None, git_dir=None):
    cmd = ["git"]
    if git_dir:
        cmd.append(f"--git-dir={git_dir}")
    cmd += list(args)
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    return r.returncode, r.stdout.strip(), r.stderr.strip()


def find_repos(task):
    """Repos at depth 0..2 under the task; a repo is not searched inside."""
    out = []
    stack = [(task, 0)]
    while stack:
        d, depth = stack.pop()
        if os.path.lexists(os.path.join(d, ".git")):
            out.append(d)
            continue
        if depth >= 2:
            continue
        try:
            for e in os.scandir(d):
                if e.is_dir(follow_symlinks=False) and e.name not in SKIP_DIRS:
                    stack.append((e.path, depth + 1))
        except OSError:
            pass
    return sorted(out)


def git_dirs(repo):
    """(per-repo git dir, common git dir) or (None, None) if broken."""
    rc, out, _ = git("rev-parse", "--absolute-git-dir", "--git-common-dir",
                     cwd=repo)
    if rc != 0:
        return None, None
    gdir, common = out.splitlines()
    return gdir, os.path.normpath(os.path.join(repo, common))


def last_change(task, repos):
    newest = os.lstat(task).st_mtime
    stack = [task]
    while stack:
        d = stack.pop()
        try:
            entries = list(os.scandir(d))
        except OSError:
            continue
        for e in entries:
            # Skipped whole, own mtime included: `git status` rewrites the
            # index and so touches a clone's .git dir.
            if e.name in SKIP_DIRS:
                continue
            try:
                st = e.stat(follow_symlinks=False)
            except OSError:
                continue
            newest = max(newest, st.st_mtime)
            if e.is_dir(follow_symlinks=False):
                stack.append(e.path)
    for r in repos:
        gdir, _ = git_dirs(r)
        if gdir:
            for f in ("HEAD", "logs/HEAD"):
                try:
                    newest = max(newest, os.stat(os.path.join(gdir, f)).st_mtime)
                except OSError:
                    pass
    return newest


def busy_paths():
    """Working directories of every process we can see."""
    out = []
    for pid in os.listdir("/proc"):
        if pid.isdigit():
            try:
                out.append(os.readlink(f"/proc/{pid}/cwd"))
            except OSError:
                pass
    return out


def is_busy(task, cwds):
    pre = task.rstrip("/") + "/"
    return any(c == task or c.startswith(pre) for c in cwds)


def unique_state(repo):
    """Why the repo must stay, or None if it holds nothing unique."""
    rc, out, err = git("status", "--porcelain", cwd=repo)
    if rc != 0:
        return f"git status failed: {err.splitlines()[0] if err else rc}"
    if out:
        return f"{len(out.splitlines())} uncommitted"
    rc, out, _ = git("for-each-ref", "--contains", "HEAD",
                     "refs/heads", "refs/remotes", cwd=repo)
    if rc != 0 or not out:
        return "HEAD on no branch"
    # A clone's refs die with it; a worktree's branches and stash live in
    # the main repository and stay.
    if os.path.isdir(os.path.join(repo, ".git")):
        rc, out, _ = git("stash", "list", cwd=repo)
        if out:
            return "stash"
        rc, out, _ = git("rev-list", "--count", "--branches", "--not",
                         "--remotes", cwd=repo)
        if rc != 0 or out != "0":
            return f"{out} unpushed commits"
    return None


def keep_loose(path):
    """Worth the attic: small files that are not media or archives (those
    are outputs and downloads, not hand work)."""
    if os.path.splitext(path)[1].lower() in BULK_EXT:
        return False
    try:
        return os.lstat(path).st_size <= LOOSE_MAX
    except OSError:
        return False


def remove_empty_dirs(path):
    """Delete empty directories under and including path, bottom-up."""
    for d, _, _ in sorted(os.walk(path), key=lambda w: -len(w[0])):
        try:
            os.rmdir(d)
        except OSError:
            pass


def du(path):
    total, stack = 0, [path]
    while stack:
        p = stack.pop()
        try:
            st = os.lstat(p)
        except OSError:
            continue
        total += st.st_blocks * 512
        if os.path.isdir(p) and not os.path.islink(p):
            try:
                stack.extend(e.path for e in os.scandir(p))
            except OSError:
                pass
    return total


def human(n):
    for unit in ("B", "K", "M", "G"):
        if n < 1024 or unit == "G":
            return f"{n:.0f}{unit}" if unit == "B" else f"{n:.1f}{unit}"
        n /= 1024


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("root")
    ap.add_argument("--max-age", type=float, default=10, help="days")
    ap.add_argument("--attic-days", type=float, default=90)
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    root = os.path.realpath(a.root)
    if not os.path.isdir(root):
        return 0
    attic = os.path.join(root, ".attic")
    verb = "would remove" if a.dry_run else "remove"
    stale_before = time.time() - a.max_age * 86400
    cwds = busy_paths()
    freed, kept, prune = 0, [], set()

    tasks = [e.path for e in os.scandir(root)
             if e.is_dir(follow_symlinks=False) and e.name[0] != "."]
    for task in sorted(tasks):
        name = os.path.basename(task)
        repos = find_repos(task)
        if is_busy(task, cwds):
            continue
        if last_change(task, repos) >= stale_before:
            continue

        stays, gone = [], 0
        for r in repos:
            rel = os.path.relpath(r, root)
            why = unique_state(r)
            if why:
                stays.append(f"{rel} ({why})")
                continue
            size = du(r)
            if not a.dry_run:
                if os.path.isfile(os.path.join(r, ".git")):
                    _, common = git_dirs(r)
                    rc, _, err = git("worktree", "remove", r, git_dir=common)
                    if rc != 0:
                        stays.append(f"{rel} (worktree remove: {err})")
                        continue
                    prune.add(common)
                else:
                    shutil.rmtree(r)
            print(f"{verb} {rel} {human(size)}")
            gone += size

        freed += gone
        if stays:
            kept.append((name, stays))
            continue
        # Loose files (runbooks, scripts, logs) are hand work git never saw:
        # they go to the attic, minus dependency/build dirs.
        if a.dry_run:
            print(f"would attic {name}/")
            continue
        for d, subdirs, files in os.walk(task, topdown=True):
            for s in [s for s in subdirs if s in SKIP_DIRS]:
                shutil.rmtree(os.path.join(d, s), ignore_errors=True)
            subdirs[:] = [s for s in subdirs if s not in SKIP_DIRS]
            for f in files:
                p = os.path.join(d, f)
                if not keep_loose(p):
                    os.unlink(p)
        remove_empty_dirs(task)
        if not os.path.exists(task):
            print(f"remove {name}/ (nothing loose)")
            continue
        dest = os.path.join(attic, name)
        if os.path.exists(dest):
            dest += time.strftime("-%Y%m%d-%H%M%S")
        os.makedirs(attic, exist_ok=True)
        os.rename(task, dest)
        os.utime(dest)  # attic age counts from here
        print(f"attic {name}/ {human(du(dest))}")

    if os.path.isdir(attic):
        drop_before = time.time() - a.attic_days * 86400
        for e in os.scandir(attic):
            if e.stat(follow_symlinks=False).st_mtime < drop_before:
                print(f"{verb} .attic/{e.name}")
                if not a.dry_run:
                    shutil.rmtree(e.path, ignore_errors=True)

    for common in sorted(prune):
        git("worktree", "prune", git_dir=common)

    for name, stays in kept:
        print(f"keep {name}: " + "; ".join(stays))
    print(f"{root}: freed {human(freed)}, {len(kept)} stale task(s) kept")
    return 0


if __name__ == "__main__":
    sys.exit(main())
