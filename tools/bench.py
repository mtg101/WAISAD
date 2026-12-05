#!/usr/bin/env python3
"""Runs the narration benchmark (scripts/bench/bench.gd) against the live model: every test
narration in data/test_narrations.json, once per seed, scored against what it should contain.
Imports the assets first. Needs Ollama running. Reports in reports/bench/; then each narration
across the last runs, and what got worse (tools/bench_history.py).

    python tools/bench.py                                  # seeds 1,2,3, every narration
    python tools/bench.py --seeds 1 --only hovercraft      # one narration, one seed
    python tools/bench.py --label after-echo-rule          # names the report
"""
import argparse
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_tests import ROOT, godot_binary  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description="Run the narration benchmark against the live model.")
    ap.add_argument("--seeds", default="1,2,3", help="comma-separated model seeds (default 1,2,3)")
    ap.add_argument("--only", default="", help="comma-separated narration ids (default all)")
    ap.add_argument("--label", default="bench", help="name for the report")
    ap.add_argument("--godot", default="", help="the Godot to run (else GODOT_BIN or tools/godot_path.txt)")
    args = ap.parse_args()
    godot = godot_binary(args.godot)
    print("Importing assets...", flush=True)
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    cmd = [godot, "--headless", "--path", str(ROOT), "-s", "res://scripts/bench/bench.gd", "--",
           "--seeds", args.seeds, "--label", args.label]
    if args.only:
        cmd += ["--only", args.only]
    done = subprocess.run(cmd, cwd=ROOT, text=True, encoding="utf-8", errors="replace",
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    keep = False
    for line in done.stdout.splitlines():
        if line.startswith("Bench '"):
            keep = True
        if keep or "ERROR" in line or "SCRIPT" in line:
            print(line)
    if done.returncode == 0:
        import bench_history
        print("\nAcross runs (tools/bench_history.py):")
        print(bench_history.table(bench_history.load(ROOT / "reports" / "bench"), 8))
    sys.exit(done.returncode)


if __name__ == "__main__":
    main()
