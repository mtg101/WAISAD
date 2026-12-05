#!/usr/bin/env python3
"""How much Git LFS this project uses, and how much the next push would add.

GitHub's free plan gives each account 10 GiB of LFS storage (shared by all its repos), and every
version ever pushed stays stored. This checks before anything leaves the PC:

    python tools/lfs_size.py        # one line, plus a warning if a level is passed

- "stored": every LFS file in the history (all branches), plus LFS files not yet committed;
- "next push": LFS files that differ from origin/main (committed or not), i.e. what a push of
  everything here would upload.

Levels (WARN, STOP) are below. run_tests.py prints this line on every run. Exit code: 0 fine,
1 a warning, 2 a stop (don't push until it's talked about).
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MB = 1024 * 1024
GB = 1024 * MB
# (warn, stop) in bytes
PUSH_LEVELS = (250 * MB, 1 * GB)
TOTAL_LEVELS = (2 * GB, 5 * GB)
ALLOWANCE = 10 * GB


def git(*args, stdin=None):
    done = subprocess.run(["git", *args], cwd=ROOT, input=stdin, capture_output=True, text=True, encoding="utf-8")
    return done.stdout if done.returncode == 0 else ""


def lfs_only(paths):
    """The paths that .gitattributes sends through LFS."""
    if not paths:
        return []
    out = git("check-attr", "filter", "--stdin", "-z", stdin="\0".join(paths) + "\0")
    parts = out.split("\0")
    return [parts[i] for i in range(0, len(parts) - 2, 3) if parts[i + 2] == "lfs"]


def on_disk(paths):
    return sum((ROOT / p).stat().st_size for p in paths if (ROOT / p).is_file())


def history_bytes():
    """Every LFS object in the history, each counted once."""
    try:
        files = json.loads(git("lfs", "ls-files", "--all", "--json") or "{}").get("files") or []
    except json.JSONDecodeError:
        return 0
    return sum({f["oid"]: f.get("size", 0) for f in files}.values())


def changed_since(ref):
    """Files that differ from ref (committed or not), plus untracked ones."""
    names = set(git("diff", "--name-only", ref).splitlines())
    names |= set(git("ls-files", "--others", "--exclude-standard").splitlines())
    return sorted(n for n in names if n)


def size(n):
    return "%.1f GB" % (n / GB) if n >= GB else "%.0f MB" % (n / MB) if n >= MB else "%.1f MB" % (n / MB)


def level(n, levels):
    return 2 if n >= levels[1] else 1 if n >= levels[0] else 0


def main():
    git("fetch", "--quiet", "origin", "main")
    base = "origin/main" if git("rev-parse", "--verify", "--quiet", "origin/main") else "HEAD"
    uncommitted = lfs_only(changed_since("HEAD"))
    pending = lfs_only(changed_since(base))
    stored = history_bytes() + on_disk(uncommitted)
    push = on_disk(pending)
    worst = max(level(push, PUSH_LEVELS), level(stored, TOTAL_LEVELS))
    tag = ["", "  WARNING", "  STOP: don't push until this is talked about"][worst]
    print("LFS: %s stored (%.1f%% of the 10 GB allowance), next push adds %s in %d file%s%s" % (
        size(stored), 100.0 * stored / ALLOWANCE, size(push), len(pending), "" if len(pending) == 1 else "s", tag))
    if level(push, PUSH_LEVELS):
        print("     a push over %s is a warning, over %s a stop" % (size(PUSH_LEVELS[0]), size(PUSH_LEVELS[1])))
    if level(stored, TOTAL_LEVELS):
        print("     stored over %s is a warning, over %s a stop" % (size(TOTAL_LEVELS[0]), size(TOTAL_LEVELS[1])))
    return worst


if __name__ == "__main__":
    sys.exit(main())
