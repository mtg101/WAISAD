"""Keeps plan.md up to date: the checks a script can make, and the commit gate.

    python tools/plan_check.py          # run by run_tests.py (and so on GitHub): what a script can see goes stale
    python tools/plan_check.py --hook   # Claude Code's commit gate (.claude/settings.json): reads the Bash call on stdin

What a script can see:
- No file names the plan's steps by number ("plan step 2"): the numbers change whenever the plan is reordered, so
  steps are named instead. The devlog is history and may keep them.
- Every link into plan.md (from plan.md and every other Markdown file) points at a heading that still exists.

The commit gate: a `git commit` is refused unless plan.md is in it (staged, or added in the same call), or its message
says "Plan unchanged: <why>". So whoever commits has re-read the whole plan first. Whether the plan *reads* right is
the golden-rule reviewer's part: it re-reads the whole plan for anything the change made stale.
"""
import json
import shlex
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP = {".git", ".godot", ".venv", ".venv-3d", ".venv-train", "addons", "reports", "logs", "node_modules"}
STEP_NUMBER = re.compile(r"\b(?:plan |toolchain )?step \d", re.IGNORECASE)


def anchor(heading: str) -> str:
    """GitHub's anchor for a Markdown heading."""
    text = re.sub(r"[^\w\- ]", "", heading.strip().lower())
    return text.replace(" ", "-")


def files(suffixes: tuple) -> list:
    out = []
    for path in ROOT.rglob("*"):
        if path.is_file() and path.suffix in suffixes and not (set(path.relative_to(ROOT).parts) & SKIP):
            out.append(path)
    return out


def check() -> list:
    problems = []
    for path in files((".md", ".gd", ".py", ".json", ".cfg")):
        rel = path.relative_to(ROOT).as_posix()
        if rel in ("docs/index.md", "tools/plan_check.py"):
            continue
        for n, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            if STEP_NUMBER.search(line):
                problems.append("%s:%d names a plan step by number: name the step instead" % (rel, n))
    plan = (ROOT / "plan.md").read_text(encoding="utf-8")
    anchors = {anchor(h) for h in re.findall(r"^#+ (.+)$", plan, re.MULTILINE)}
    for path in files((".md",)):
        rel = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8", errors="replace")
        for n, line in enumerate(text.splitlines(), 1):
            for link in re.finditer(r"\]\(([^)]*)\)", line):
                target = link.group(1)
                into_plan = target.startswith("#") if rel == "plan.md" else re.match(r"(?:\.\./)*plan\.md#", target)
                if into_plan:
                    name = target.split("#", 1)[1]
                    if name not in anchors:
                        problems.append("%s:%d links to plan.md#%s, which no heading has" % (rel, n, name))
    return problems


def git_calls(command: str) -> list:
    """Each git call in a shell command (bash or PowerShell), as its words after "git": ["commit", "-am", "..."]."""
    calls = []
    for part in re.split(r"&&|\|\||;|\||\n", command):
        try:
            words = shlex.split(part, posix=True)
        except ValueError:
            words = part.split()
        while words and (words[0] in ("&", "time") or "=" in words[0]):
            words = words[1:]
        if words and Path(words[0].strip('"')).stem.lower() == "git":
            rest = words[1:]
            while rest and rest[0].startswith("-"):  # git's own options: -C <dir>, -c <name=value>, --no-pager
                rest = rest[2:] if rest[0] in ("-C", "-c") else rest[1:]
            calls.append(rest)
    return calls


def plan_goes_in(calls: list) -> bool:
    """Whether plan.md will be in the commit: staged already, or changed and added by this call."""
    def git(*args):
        return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True).stdout.split()

    if "plan.md" in git("diff", "--cached", "--name-only"):
        return True
    if "plan.md" not in git("diff", "--name-only"):
        return False
    for call in calls:
        if call[:1] == ["add"] and any(w in ("plan.md", ".", "-A", "--all", "-u", "--update") for w in call[1:]):
            return True
        if call[:1] == ["commit"] and any(w in ("--all",) or re.fullmatch(r"-[a-zA-Z]*a[a-zA-Z]*", w) for w in call[1:]):
            return True
    return False


def hook() -> int:
    call = json.load(sys.stdin)
    command = str(call.get("tool_input", {}).get("command", ""))
    calls = git_calls(command)
    if not any(c[:1] == ["commit"] for c in calls) or "Plan unchanged" in command or plan_goes_in(calls):
        return 0
    print("Commit refused by the plan gate (tools/plan_check.py): plan.md isn't in this commit. Re-read the WHOLE plan "
          "(every section, down to the open questions) against this change: update what it makes stale and add plan.md, "
          "or, if nothing in it changes, say why in the commit message as \"Plan unchanged: <why>\".", file=sys.stderr)
    return 2


def main() -> int:
    if "--hook" in sys.argv:
        return hook()
    problems = check()
    for p in problems:
        print(p)
    print("Plan check %s" % ("FAILED" if problems else "passed"))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
