#!/usr/bin/env python3
"""Turns the substitution log (logs/substitutions.jsonl) into asset-wanted issues on GitHub: one
issue per thing players asked for that the kit doesn't have ("Asset wanted: tent"), with how often,
what was used instead, and example narrations. Re-running updates the same issues.

    python tools/file_asset_requests.py            # shows what it would do (nothing changes)
    python tools/file_asset_requests.py --apply    # opens or updates the issues
    python tools/file_asset_requests.py --log reports/bench/logs/substitutions.jsonl   # another log

Needs the GitHub CLI (gh), logged in. The repo comes from git's origin.
"""
import argparse
import re
import json
import shutil
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOG = ROOT / "logs" / "substitutions.jsonl"
LABEL = "asset-wanted"
CATALOGUE = ROOT / "assets" / "catalogue.json"
SCHEMA = ROOT / "scripts" / "spec" / "spec_schema.gd"
GH_FALLBACK = r"C:\Program Files\GitHub CLI\gh.exe"


def gh_binary():
    found = shutil.which("gh") or (GH_FALLBACK if Path(GH_FALLBACK).is_file() else None)
    if not found:
        sys.exit("No GitHub CLI (gh) found.")
    return found


def stem(word):
    """Lower case, singular: groups "tents" with "tent"."""
    w = word.strip().lower()
    if len(w) > 4 and w.endswith("ies"):
        return w[:-3] + "y"
    for ending in ("ches", "shes", "xes", "sses"):
        if w.endswith(ending):
            return w[:-2]
    if len(w) > 3 and w.endswith("s") and not w.endswith(("ss", "us")):
        return w[:-1]
    return w


def read_log(log):
    if not log.exists():
        return []
    rows = []
    for line in log.read_text(encoding="utf-8").splitlines():
        try:
            rows.append(json.loads(line))
        except json.JSONDecodeError:
            pass
    return rows


def known_words():
    """Words the kit already has (each catalogue asset's words) and the landmarks every place has:
    a "substitution" for one of these isn't an asset request (old logs, before the checks knew)."""
    known = set()
    if CATALOGUE.exists():
        for asset in json.loads(CATALOGUE.read_text(encoding="utf-8")).get("assets", []):
            known.update(stem(w) for w in asset.get("words", []))
    if SCHEMA.exists():
        found = re.search(r"const LANDMARKS := \[([^\]]*)\]", SCHEMA.read_text(encoding="utf-8"))
        if found:
            known.update(stem(w) for w in re.findall(r'"([^"]+)"', found.group(1)))
    return known


def group(rows):
    """{asked (stemmed): {"count", "used": Counter, "how": Counter, "examples": [narrations]}}"""
    groups = defaultdict(lambda: {"count": 0, "used": Counter(), "how": Counter(), "examples": []})
    for row in rows:
        key = " ".join(stem(w) for w in str(row.get("asked", "")).split())
        if not key or key in KNOWN:
            continue
        g = groups[key]
        g["count"] += 1
        g["used"][row.get("used", "?")] += 1
        g["how"][row.get("how", "declared")] += 1
        narration = str(row.get("narration", "")).strip()
        if narration and narration not in g["examples"] and len(g["examples"]) < 5:
            g["examples"].append(narration)
    return groups


def body_for(asked, g):
    used = ", ".join("`%s` (%d)" % (u, n) for u, n in g["used"].most_common())
    how = ", ".join("%s %d" % (h, n) for h, n in sorted(g["how"].items()))
    lines = [
        "Players asked for **%s**, which the kit doesn't have." % asked,
        "",
        "- **Asked for:** %d time%s (%s)" % (g["count"], "" if g["count"] == 1 else "s", how),
        "- **Used instead:** %s" % used,
        "",
        "Example narrations:",
    ]
    lines += ["> %s" % e for e in g["examples"]]
    lines += ["", "_From `logs/substitutions.jsonl` by `tools/file_asset_requests.py`; updated when it's run again._"]
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser(description="File asset-wanted issues from the substitution log.")
    ap.add_argument("--apply", action="store_true", help="open or update the issues (default: just show)")
    ap.add_argument("--log", type=Path, default=LOG, help="the substitution log to read (default: logs/substitutions.jsonl)")
    ap.add_argument("--min", type=int, default=2, help="only things asked for at least this often (default 2)")
    args = ap.parse_args()
    groups = {k: g for k, g in group(read_log(args.log)).items() if g["count"] >= args.min}
    if not groups:
        print("No substitutions logged yet (%s)." % args.log)
        return
    gh = gh_binary()
    listed = subprocess.run([gh, "issue", "list", "--label", LABEL, "--state", "open", "--limit", "500",
                             "--json", "number,title,body"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    if listed.returncode != 0:
        sys.exit("gh issue list failed: " + listed.stderr.strip())
    existing = {i["title"]: i for i in json.loads(listed.stdout or "[]")}
    for asked, g in sorted(groups.items(), key=lambda kv: -kv[1]["count"]):
        title = "Asset wanted: %s" % asked
        body = body_for(asked, g)
        issue = existing.get(title)
        if issue and issue["body"].strip() == body.strip():
            print("unchanged  #%d %s" % (issue["number"], title))
            continue
        action = "update   #%d" % issue["number"] if issue else "open     "
        print("%s %s (asked %d time%s)" % (action, title, g["count"], "" if g["count"] == 1 else "s"))
        if not args.apply:
            continue
        if issue:
            cmd = [gh, "issue", "edit", str(issue["number"]), "--body", body]
        else:
            cmd = [gh, "issue", "create", "--title", title, "--label", LABEL, "--body", body]
        done = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
        if done.returncode != 0:
            print("    failed: " + done.stderr.strip())
    if not args.apply:
        print("\n(Nothing changed: run with --apply to open or update these.)")


KNOWN = known_words()

if __name__ == "__main__":
    main()
