"""The morning page: everything a night's runs measured, on one page (reports/night_<date>.md; the old overnight tool's own report is tools/night_report.py).

Every reading tried since the night began (reports/understanding_try/history.jsonl), on the test's
narrations and on the labelled and written ones; the hard question's table and the pair
(tools/hard_questions_night.py); how the training went (the runner's log); and the game's
journeys (tools/night_ride.py), with where their pictures are.

    python tools/morning_report.py --since "2026-12-14 23:00" --log reports/train/night_14.log
"""

import argparse
import glob
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--since", required=True, help="YYYY-MM-DD HH:MM")
    p.add_argument("--log", default="")
    a = p.parse_args()
    lines = ["# The night from %s" % a.since, ""]
    history = ROOT / "reports" / "understanding_try" / "history.jsonl"
    runs = [json.loads(x) for x in history.read_text(encoding="utf-8").splitlines() if x.strip()]
    runs = [r for r in runs if r.get("when", "") >= a.since]
    lines += ["## Every reading tried", "", "| Run | What happens | Stopped or on the way | Of | Seconds | Agrees with held-back labels |", "|---|---|---|---|---|---|"]
    for r in runs:
        lines.append("| %s | %s | %s%% | %s | %s | %s |" % (r["label"], "-" if r.get("pct") is None else "%s%%" % r["pct"], r.get("ends_pct"), r.get("of"),
                                                     r.get("median_s"), r.get("held_back_agree", "")))
    for table in sorted(glob.glob(str(ROOT / "reports" / "understanding_try" / "night_*.md"))):
        if pathlib.Path(table).stat().st_mtime and pathlib.Path(table).name >= "night_" + a.since.replace(" ", "_").replace(":", "-")[:13]:
            lines += ["", "## The hard question, every way (%s)" % pathlib.Path(table).stem, "", pathlib.Path(table).read_text(encoding="utf-8")]
    if a.log and pathlib.Path(a.log).exists():
        log = pathlib.Path(a.log).read_text(encoding="utf-8", errors="replace").splitlines()
        steps = [x for x in log if x.startswith("== ") or x.startswith("start") or x.startswith("done") or "saved" in x or "made " in x
                 or re.match(r"step \d+ of \d+", x) and x.split()[1].endswith("00") or "agree on" in x or "FAILED" in x or "Traceback" in x]
        lines += ["", "## The night's steps (from %s)" % a.log, "", "```"] + steps[-80:] + ["```"]
    for path in sorted(glob.glob(str(ROOT / "reports" / "night_ride" / "*" / "journeys.json"))):
        if pathlib.Path(path).parent.name < a.since.replace(" ", "_").replace(":", "-"):
            continue  # an earlier night's
        ride = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
        lines += ["", "## The game, played (%s)" % pathlib.Path(path).parent.name, ""]
        for j in ride:
            lines.append("- Journey %s (from %s): %d narrations, %s pictures in `%s`, %s min, exit %s; run log %s" % (
                j.get("n"), j["from"], len(j["said"]), j.get("pictures", "?"), j.get("shots", "?"), j.get("minutes", "?"), j.get("exit", "?"), ", ".join(j.get("run_logs", []))))
    out = ROOT / "reports" / ("night_%s.md" % a.since[:10])
    out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    print("\nwritten to", out)


if __name__ == "__main__":
    main()
