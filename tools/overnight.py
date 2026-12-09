#!/usr/bin/env python3
"""Autoplay overnight: 30-turn runs for hours, headless, so the game teaches itself (the word book
and lessons from retries fill up), then the morning report (tools/night_report.py).

    python tools/overnight.py              # 8 hours
    python tools/overnight.py --hours 2

Runs alternate a quest autoplay makes up with five set ones. One line a run goes to
reports/autoplay/overnight_<date>.log (its retries, stuck, fallbacks, how many narrations had
lessons, and the lessons and words kept so far); the report goes to reports/night/<date>.md.
A run that fails waits 5 minutes and goes on. Uses the game's own word book and lessons
(user://), as playing does.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
USER = Path(os.path.expandvars("%APPDATA%")) / "Godot" / "app_userdata" / "WAISAD"
QUESTS = [
    "",
    "Carry a sealed letter from the harbour town of Saltmere to the Duke's castle, by way of the market city of Wenford.",
    "",
    "Find the monastery in the hills where the old map was copied, and ask the monks where it leads.",
    "",
    "Take a cart of wool to the great market in the walled city, and sell it before the fair ends.",
    "",
    "Reach the fishing village on the coast and find a boat to take you to the island lighthouse.",
    "",
    "Ride to the ruined fortress on the moor where a lost knight is said to be waiting.",
]


def counts() -> tuple:
    lessons = words = 0
    try:
        lessons = len(json.loads((USER / "lessons.json").read_text(encoding="utf-8"))["lessons"])
    except (OSError, ValueError, KeyError):
        pass
    try:
        words = len(json.loads((USER / "word_book.json").read_text(encoding="utf-8"))["words"])
    except (OSError, ValueError, KeyError):
        pass
    return lessons, words


def main() -> None:
    ap = argparse.ArgumentParser(description="Autoplay overnight, then the morning report.")
    ap.add_argument("--hours", type=float, default=8.0, help="how long to keep starting runs")
    ap.add_argument("--turns", type=int, default=30, help="turns a run")
    args = ap.parse_args()
    log = ROOT / "reports" / "autoplay" / f"overnight_{datetime.now():%Y-%m-%d}.log"
    log.parent.mkdir(parents=True, exist_ok=True)

    def write(line: str) -> None:
        with log.open("a", encoding="utf-8") as f:
            f.write(line + "\n")

    end = time.time() + args.hours * 3600
    write(f"Overnight autoplay from {datetime.now():%H:%M}, {args.hours} hours; lessons, words at the start: {counts()}")
    run = 0
    while time.time() < end:
        quest = QUESTS[run % len(QUESTS)]
        cmd = [sys.executable, "tools/autoplay.py", "--turns", str(args.turns), "--seed", str(run + 1)] + (["--quest", quest] if quest else [])
        done = subprocess.run(cmd, cwd=ROOT, text=True, encoding="utf-8", errors="replace",
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        out = done.stdout
        report = re.search(r"Report: (\S+)", out)
        if done.returncode != 0 or not report:
            last = out.strip().splitlines()[-1] if out.strip() else ""
            write(f"{datetime.now():%H:%M} run failed (code {done.returncode}): {last}; waiting 5 min")
            time.sleep(300)
            continue
        run += 1
        text = (ROOT / report.group(1)).read_text(encoding="utf-8")
        figures = [re.search(p, text) for p in (r"\*\*retried:\*\* (\d+)", r"\*\*Stuck:\*\* (\d+)", r"\*\*fell back to keywords:\*\* (\d+)")]
        retried, stuck, fell = [f.group(1) if f else "?" for f in figures]
        run_log = re.search(r"log (logs\S+\.jsonl)", out)
        used = (ROOT / run_log.group(1)).read_text(encoding="utf-8").count('"event":"lessons_used"') if run_log else 0
        lessons, words = counts()
        write(f"{datetime.now():%H:%M} run {run}: retried {retried}, stuck {stuck}, fell back {fell}, lessons used {used}; "
              f"lessons kept {lessons}, words {words}; {report.group(1)}; quest: {quest or '(its own)'}")
    write(f"Done at {datetime.now():%H:%M}: {run} runs; lessons, words: {counts()}")
    subprocess.run([sys.executable, "tools/night_report.py", "--night", str(log)], cwd=ROOT)


if __name__ == "__main__":
    main()
