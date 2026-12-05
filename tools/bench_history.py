#!/usr/bin/env python3
"""The bench across runs: for each test narration, how many seeds passed every check in each
bench report (reports/bench/*.json), oldest on the left, and which narrations got worse or better
in the newest run than the one before. tools/bench.py prints it after every run.

    python tools/bench_history.py             # the last 8 runs
    python tools/bench_history.py --runs 20
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STAMP = re.compile(r"^(?P<label>.+)_(?P<when>\d{4}-\d\d-\d\d_\d\d-\d\d-\d\d)$")


def load(folder):
    """[(label, when, {narration id: (passed, seeds)}, {check: (passed, of)})], oldest first."""
    out = []
    for path in folder.glob("*.json"):
        found = STAMP.match(path.stem)
        if not found:
            continue
        try:
            runs = json.loads(path.read_text(encoding="utf-8")).get("runs", [])
        except (json.JSONDecodeError, OSError):
            continue
        per = {}
        checks = {}
        for run in runs:
            ok = all(run.get("checks", {}).values())
            passed, seeds = per.get(run["id"], (0, 0))
            per[run["id"]] = (passed + int(ok), seeds + 1)
            for name, good in run.get("checks", {}).items():
                right, of = checks.get(name, (0, 0))
                checks[name] = (right + int(bool(good)), of + 1)
        if per:
            out.append((found["label"], found["when"], per, checks))
    out.sort(key=lambda r: r[1])
    return out


def share(cell):
    return cell[0] / cell[1] if cell and cell[1] else None


def table(history, runs):
    shown = history[-runs:]
    ids = sorted({i for _, _, per, _ in shown for i in per})
    width = max([len(i) for i in ids] + [9])
    lines = [f"{'':{width}}  " + "  ".join(f"{label[:10]:>10}" for label, _, _, _ in shown),
             f"{'':{width}}  " + "  ".join(f"{when[5:10]:>10}" for _, when, _, _ in shown)]
    for i in ids:
        cells = []
        for _, _, per, _ in shown:
            cells.append(f"{'%d/%d' % per[i] if i in per else '-':>10}")
        lines.append(f"{i:{width}}  " + "  ".join(cells))
    totals = []
    for _, _, per, _ in shown:
        passed = sum(p for p, _ in per.values())
        seeds = sum(s for _, s in per.values())
        totals.append(f"{'%d%%' % round(100 * passed / seeds):>10}")
    lines.append(f"{'all':{width}}  " + "  ".join(totals))
    if len(history) >= 2:
        (_, _, before, checks_before), (_, _, now, checks_now) = history[-2], history[-1]
        worse = [i for i in now if i in before and share(now[i]) < share(before[i])]
        better = [i for i in now if i in before and share(now[i]) > share(before[i])]
        lines.append("")
        lines.append("Worse than the run before: " + (", ".join(f"{i} ({'%d/%d' % before[i]} -> {'%d/%d' % now[i]})" for i in worse) or "none"))
        lines.append("Better: " + (", ".join(f"{i} ({'%d/%d' % before[i]} -> {'%d/%d' % now[i]})" for i in better) or "none"))
        slipped = [c for c in checks_now if c in checks_before and share(checks_now[c]) < share(checks_before[c])]
        if slipped:
            lines.append("Checks that slipped: " + ", ".join(f"{c} ({'%d/%d' % checks_before[c]} -> {'%d/%d' % checks_now[c]})" for c in slipped))
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser(description="The bench across runs, per narration.")
    ap.add_argument("--runs", type=int, default=8, help="how many of the latest runs to show (default 8)")
    ap.add_argument("--dir", default=str(ROOT / "reports" / "bench"))
    args = ap.parse_args()
    history = load(Path(args.dir))
    if not history:
        print("No bench reports yet.")
        return
    sys.stdout.reconfigure(encoding="utf-8")
    print(table(history, args.runs))


if __name__ == "__main__":
    main()
