#!/usr/bin/env python3
"""Runs WAISAD's checks the way GitHub does: lint (gdlint), Godot's asset import, then the gdUnit4 tests headless with the
fake AI. Prints one pass or fail with the failures, and adds a line to reports/test_runs.log.

    python tools/run_tests.py                 # lint, the list check + every test (live LLM tests skipped)
    python tools/run_tests.py --llm           # also the live tests against local Ollama (not on a busy graphics card)
    python tools/run_tests.py --llm --anyway  # even on a busy one
    python tools/run_tests.py test_prompts    # just these test files (no lint)
    python tools/run_tests.py --no-lint
    python tools/run_tests.py --golden                      # save the golden plans and footprints afresh (when a change is meant)

The Godot: --godot, else GODOT_BIN, else tools/godot_path.txt (this PC's own, gitignored).
gdlint: from .venv (pip install -r tools/requirements.txt), else on PATH.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPORTS = ROOT / "reports"
RUN_LOG = REPORTS / "test_runs.log"
LINT_PATHS = ["scripts", "tests"]

# What Godot prints when a script didn't load: the run can't be trusted, whatever its results say.
SCRIPT_TROUBLE = re.compile(r"SCRIPT ERROR: (?:Parse|Compile) Error[^\n]*|Script errors were detected[^\n]*")


def godot_binary(given):
    path = given or os.environ.get("GODOT_BIN", "")
    if not path and (ROOT / "tools" / "godot_path.txt").exists():
        path = (ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip().strip('"')
    if not path or not Path(path).is_file():
        sys.exit("No Godot found: pass --godot <path>, set GODOT_BIN, or put its path in tools/godot_path.txt")
    return path


def gdlint_binary():
    for candidate in [ROOT / ".venv" / "Scripts" / "gdlint.exe", ROOT / ".venv" / "bin" / "gdlint"]:
        if candidate.is_file():
            return str(candidate)
    return shutil.which("gdlint")


def lint():
    """True if lint and the list check passed (lint that couldn't run says so)."""
    listed = subprocess.run([sys.executable, str(ROOT / "tools" / "list_check.py")], cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    print((listed.stdout + listed.stderr).strip())
    if listed.returncode != 0:
        return False
    planned = subprocess.run([sys.executable, str(ROOT / "tools" / "plan_check.py")], cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    print((planned.stdout + planned.stderr).strip())
    if planned.returncode != 0:
        return False
    checked = subprocess.run([sys.executable, str(ROOT / "tools" / "play_checks.py"), "--self-test"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    print((checked.stdout + checked.stderr).strip())
    if checked.returncode != 0:
        return False
    gdlint = gdlint_binary()
    if not gdlint:
        print("LINT SKIPPED: no gdlint (python -m venv .venv, then .venv's pip install -r tools/requirements.txt)")
        return True
    done = subprocess.run([gdlint] + LINT_PATHS, cwd=ROOT, capture_output=True, text=True)
    out = (done.stdout + done.stderr).strip()
    if done.returncode != 0:
        print(out)
        print("LINT FAILED")
        return False
    print("Lint passed")
    return True


def test_files(names):
    """The -a arguments: res://tests, or just the files asked for."""
    if not names:
        return ["res://tests"]
    found = []
    for name in names:
        stem = Path(name).stem
        matches = list((ROOT / "tests").rglob(stem + ".gd"))
        if not matches:
            sys.exit("No such test file: " + name)
        found.append("res://" + matches[0].relative_to(ROOT).as_posix())
    return found


def latest_results(report_dir, since):
    """The newest results.xml gdUnit wrote since the run started, or None (an older one is an
    earlier run's: reading it would call a run whose scripts didn't compile a pass)."""
    reports = [p for p in report_dir.glob("report_*/results.xml") if p.stat().st_mtime >= since]
    reports.sort(key=lambda p: int(p.parent.name.split("_")[1]))
    return reports[-1] if reports else None


def read_results(path):
    """[(suite, test, seconds, problem or None, skipped)]"""
    cases = []
    for case in ET.parse(path).getroot().iter("testcase"):
        problem = None
        skipped = False
        for child in case:
            if child.tag in ("failure", "error"):
                problem = (child.get("message") or child.text or "").strip()
            elif child.tag == "skipped":
                skipped = True
        cases.append((case.get("classname"), case.get("name"), float(case.get("time", 0)), problem, skipped))
    return cases


def main():
    ap = argparse.ArgumentParser(description="Run WAISAD's lint and tests.")
    ap.add_argument("files", nargs="*", help="test files to run (test_prompts or tests/unit/test_prompts.gd); all if none")
    ap.add_argument("--llm", action="store_true", help="also run the live tests against local Ollama")
    ap.add_argument("--no-lint", action="store_true", help="skip gdlint")
    ap.add_argument("--golden", action="store_true", help="save the golden plans and footprints afresh instead of comparing")
    ap.add_argument("--godot", default="", help="the Godot to run (else GODOT_BIN or tools/godot_path.txt)")
    ap.add_argument("--anyway", action="store_true", help="with --llm: run even if the graphics card is busy")
    args = ap.parse_args()
    if args.llm:
        # The live tests time the real models: on a busy card they'd be slow or crowded out.
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import card
        why = card.busy(own=["qwen3.5:9b", "embeddinggemma"])
        if why:
            print(f"The graphics card isn't quiet: {why}. The live tests' timings would be off.")
            if not args.anyway:
                sys.exit("Stopped. Close it, or add --anyway.")

    godot = godot_binary(args.godot)
    REPORTS.mkdir(exist_ok=True)
    started = time.time()

    lint_ok = True if (args.no_lint or args.files) else lint()

    # Godot's own import first, as the editor does when it opens: new or changed assets (and the
    # script class list) ready, so the tests never run against old ones. Quick when nothing's changed.
    print("Importing assets...", flush=True)
    (ROOT / "logs").mkdir(exist_ok=True)
    with open(ROOT / "logs" / "import.log", "a", encoding="utf-8", errors="replace") as log:
        log.write("==== Import for tests %s\n" % time.strftime("%Y-%m-%d %H:%M:%S"))
        log.flush()
        subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT,
                       stdout=log, stderr=subprocess.STDOUT)

    env = dict(os.environ)
    if args.llm:
        env["WAISAD_LLM"] = "1"
    if args.golden:
        env["WAISAD_UPDATE_GOLDEN"] = "1"
    report_dir = REPORTS / "gdunit"
    cmd = [godot, "--path", str(ROOT), "-s", "-d", "--remote-debug", "tcp://127.0.0.1:0",
           "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
    for f in test_files(args.files):
        cmd += ["-a", f]
    cmd += ["-rd", "reports/gdunit", "-c", "--headless", "--ignoreHeadlessMode"]
    print("Running tests%s..." % (" (with the live LLM)" if args.llm else ""), flush=True)
    done = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
    output = done.stdout + done.stderr
    (REPORTS / "output.txt").write_text(output, encoding="utf-8")

    problems = []
    trouble = SCRIPT_TROUBLE.findall(re.sub(r"\x1b\[[0-9;]*m", "", output))
    if trouble:
        where = re.findall(r"at: GDScript::reload \((res://[^)]+)\)", output)
        problems.append("a script didn't compile (%s%s): see reports/output.txt" % (trouble[0].strip(), (", " + where[0]) if where else ""))
    found = latest_results(report_dir, started)
    cases = []
    if found is None:
        problems.append("no results written (exit %s): see reports/output.txt" % done.returncode)
    else:
        cases = read_results(found)

    for line in output.splitlines():  # (the live tests print their timings)
        if line.startswith(("Live ", "Nearest to")):
            print("  " + line)
    failed = [c for c in cases if c[3] is not None]
    skipped = [c for c in cases if c[4]]
    for suite, test, _, problem, _ in failed:
        print("FAILED %s > %s\n    %s" % (suite, test, problem.replace("\n", "\n    ")[:1500]))
    for line in problems:
        print("PROBLEM " + line)
    ok = lint_ok and not failed and not problems
    summary = "%s: %d tests, %d failed, %d skipped%s, in %.0fs" % (
        "PASSED" if ok else "FAILED", len(cases), len(failed), len(skipped),
        "" if lint_ok else ", lint failed", time.time() - started)
    print(summary)
    # Git LFS use and what the next push would add (tools/lfs_size.py): shown, never a test failure.
    subprocess.run([sys.executable, str(ROOT / "tools" / "lfs_size.py")], cwd=ROOT)
    # What can't be remade, to the private backup (tools/backup.py): shown, never a test failure.
    subprocess.run([sys.executable, str(ROOT / "tools" / "backup.py")], cwd=ROOT)
    with open(RUN_LOG, "a", encoding="utf-8") as f:
        f.write("%s  %s%s%s\n" % (time.strftime("%Y-%m-%d %H:%M"), summary, "  [llm]" if args.llm else "",
                                  "  [" + " ".join(args.files) + "]" if args.files else ""))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
