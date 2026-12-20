#!/usr/bin/env python3
"""What can't be remade, backed up to a private GitHub repo (plan: "what can't be remade, kept safe").

Claude's labels and checked answers, the trained adapters, the bench's history and the play logs
live only on this PC, in folders git ignores here. They're never published (they're Claude's output
and everything said in play): this copies them into a clone of a private repo, commits and pushes.
The merged models aren't copied: tools/reader_to_ollama.py remakes them from an adapter in minutes.

    python tools/backup.py                  # copy what's new or changed, commit, push
    python tools/backup.py --restore DEST   # copy the backup's files into DEST (a restore, or a try of one)

The clone's folder is in tools/backup_path.txt (this PC's own, not in git); without it this says so
and does nothing, as on GitHub's test runs. Nothing is ever deleted from the backup. run_tests.py and
the training and night tools run it at their end (run()), so nobody has to remember.
"""
import argparse
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PATH_FILE = ROOT / "tools" / "backup_path.txt"
# (folder, what's left out): each folder kept at the same path in the backup.
WHAT = [
    ("reports/train", lambda p: any(part.startswith("merged_") for part in p.parts) or p.suffix == ".gguf"),
    ("reports/bench", lambda p: False),
    ("logs", lambda p: False),
]
MB = 1024 * 1024


def backup_dir():
    if not PATH_FILE.is_file():
        return None
    text = PATH_FILE.read_text(encoding="utf-8").strip()
    return Path(text) if text else None


def git(where, *args):
    done = subprocess.run(["git", *args], cwd=where, capture_output=True, text=True, encoding="utf-8")
    return done.returncode, (done.stdout + done.stderr).strip()


def copy_changed(dest):
    """Copies every file that's new or changed into dest; returns how many."""
    copied = 0
    for folder, left_out in WHAT:
        source = ROOT / folder
        if not source.is_dir():
            continue
        for path in source.rglob("*"):
            rel = path.relative_to(ROOT)
            if not path.is_file() or left_out(rel):
                continue
            target = dest / rel
            if target.is_file():
                a, b = path.stat(), target.stat()
                if a.st_size == b.st_size and int(a.st_mtime) <= int(b.st_mtime):
                    continue
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, target)
            copied += 1
    return copied


def lfs_stored(dest):
    _, out = git(dest, "lfs", "ls-files", "--all", "--json")
    try:
        files = json.loads(out or "{}").get("files") or []
    except json.JSONDecodeError:
        return 0
    return sum({f["oid"]: f.get("size", 0) for f in files}.values())


def backup():
    dest = backup_dir()
    if dest is None:
        print("Backup: not set up here (no tools/backup_path.txt)")
        return 0
    if not (dest / ".git").is_dir():
        print("Backup: FAILED, %s isn't a clone of the backup repo" % dest)
        return 1
    copied = copy_changed(dest)
    git(dest, "add", "-A")
    code, _ = git(dest, "diff", "--cached", "--quiet")
    if code == 0:
        print("Backup: up to date, nothing new")
        return 0
    _, staged = git(dest, "diff", "--cached", "--name-only")
    files = len(staged.splitlines())
    code, out = git(dest, "commit", "-m", "Backup %s: %d files" % (time.strftime("%Y-%m-%d %H:%M"), files))
    if code:
        print("Backup: FAILED to commit\n    " + out.replace("\n", "\n    "))
        return 1
    code, out = git(dest, "push", "origin", "main")
    if code:
        print("Backup: FAILED to push (committed in %s, pushed next time)\n    %s" % (dest, out.replace("\n", "\n    ")))
        return 1
    print("Backup: %d files copied, %d changed, pushed; %.0f MB of LFS stored in the backup" % (
        copied, files, lfs_stored(dest) / MB))
    return 0


def restore(into):
    dest = backup_dir()
    if dest is None or not (dest / ".git").is_dir():
        print("Restore: no backup clone (tools/backup_path.txt)")
        return 1
    git(dest, "pull", "--ff-only")
    count = 0
    for folder, _ in WHAT:
        source = dest / folder
        for path in source.rglob("*") if source.is_dir() else []:
            if path.is_file():
                target = Path(into) / path.relative_to(dest)
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(path, target)
                count += 1
    print("Restore: %d files into %s" % (count, into))
    return 0


def run():
    """For the end of other tools: backs up, and never stops the tool that called it."""
    try:
        backup()
    except Exception as e:  # noqa: BLE001 (a backup going wrong mustn't lose the tool's own work)
        print("Backup: FAILED, %s" % e)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--restore", metavar="DEST", help="copy the backup's files into DEST")
    args = parser.parse_args()
    sys.exit(restore(args.restore) if args.restore else backup())


if __name__ == "__main__":
    main()
