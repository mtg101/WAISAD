#!/usr/bin/env python3
"""Runs the narration benchmark (scripts/bench/bench.gd) against the live model: every test
narration in data/test_narrations.json, once per seed, scored against what it should contain.
Imports the assets first. Needs Ollama running. Reports in reports/bench/; then each narration
across the last runs, and what got worse (tools/bench_history.py).

    python tools/bench.py                                  # seeds 1,2,3, every narration
    python tools/bench.py --seeds 1 --only hovercraft      # one narration, one seed
    python tools/bench.py --label after-echo-rule          # names the report
    python tools/bench.py --anyway                         # even on a busy graphics card
    python tools/bench.py --suggestions --label first      # the suggestions bench instead (seeds 1,2)
    python tools/bench.py --words --label first            # the word book bench instead (seeds 1,2,3)

It stops if the graphics card's busy (tools/card.py: another program's model in Ollama, or other
programs using much of the card), since the timings would be wrong.
"""
import argparse
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_tests import ROOT, godot_binary  # noqa: E402
import card  # noqa: E402

# The game's own models: the only ones that may be loaded while the bench runs.
OWN = ["llama3.1:8b", "embeddinggemma"]


def main():
    ap = argparse.ArgumentParser(description="Run the narration benchmark against the live model.")
    ap.add_argument("--seeds", default="", help="comma-separated model seeds (default 1,2,3; suggestions 1,2)")
    ap.add_argument("--only", default="", help="comma-separated narration ids (default all)")
    ap.add_argument("--label", default="bench", help="name for the report")
    ap.add_argument("--godot", default="", help="the Godot to run (else GODOT_BIN or tools/godot_path.txt)")
    ap.add_argument("--suggestions", action="store_true",
                    help="the suggestions bench (data/suggest_situations.json) instead of the narrations")
    ap.add_argument("--words", action="store_true",
                    help="the word book bench (data/word_book_words.json) instead of the narrations")
    ap.add_argument("--lessons", default="",
                    help="a lessons file (the game's user://lessons.json) to use, not add to")
    ap.add_argument("--anyway", action="store_true", help="run even if the graphics card is busy")
    args = ap.parse_args()
    why = card.busy(own=OWN)
    if why:
        print(f"The graphics card isn't quiet: {why}. Timings would be off.")
        if not args.anyway:
            sys.exit("Stopped. Close it, or add --anyway.")
    godot = godot_binary(args.godot)
    print("Importing assets...", flush=True)
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    script = "suggest_bench.gd" if args.suggestions else "word_bench.gd" if args.words else "bench.gd"
    seeds = args.seeds or ("1,2" if args.suggestions else "1,2,3")
    cmd = [godot, "--headless", "--path", str(ROOT), "-s", f"res://scripts/bench/{script}", "--",
           "--seeds", seeds, "--label", args.label]
    if args.only:
        cmd += ["--only", args.only]
    if args.lessons:
        cmd += [f"--lessons={Path(args.lessons).resolve().as_posix()}"]
    done = subprocess.run(cmd, cwd=ROOT, text=True, encoding="utf-8", errors="replace",
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    keep = False
    for line in done.stdout.splitlines():
        if line.startswith("Bench '"):
            keep = True
        if keep or "ERROR" in line or "SCRIPT" in line:
            print(line)
    if done.returncode == 0 and not args.suggestions and not args.words:
        import bench_history
        print("\nAcross runs (tools/bench_history.py):")
        print(bench_history.table(bench_history.load(ROOT / "reports" / "bench"), 8))
    sys.exit(done.returncode)


if __name__ == "__main__":
    main()
