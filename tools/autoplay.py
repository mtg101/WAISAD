#!/usr/bin/env python3
"""The game playing itself, for long tests: the storyteller plays the traveller on a quest and
says what happens next, turn by turn, and the game builds it (scripts/scene/scene_autoplay.gd,
on scripts/game/autoplay.gd). Runs the game headless with the live model, then writes a report from the run log: each turn, what it
became, how long it took to play out, what was designed, what was seen on the way, what was
stood in for, problems, fallbacks, and anything that got stuck.

    python tools/autoplay.py                                 # 10 turns, a quest it makes up
    python tools/autoplay.py --turns 30 --speed 4            # longer, the ride four times faster
    python tools/autoplay.py --quest "Carry the bishop's ring to the sea."
    python tools/autoplay.py --report logs/run_....jsonl     # just the report, from a run log
    python tools/autoplay.py --lines lines.json --settle 60  # a scripted play: these player lines in turn
    python tools/autoplay.py --lines lines.json --shots <folder>  # and a picture as each settles (a window kept behind)

The report goes to reports/autoplay/<time>.md, and the run log stays in logs/. The graphics card's
checked first, as the bench does (--anyway to run regardless). Nothing's saved to your journeys unless
--journey says which: new, last, or a journey by its last place (python tools/autoplay.py --journey last).
"""
import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_tests import ROOT, godot_binary  # noqa: E402
import card  # noqa: E402

OWN = ("llama3.1:8b", "embeddinggemma", "hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M")
OUT = ROOT / "reports" / "autoplay"


def main():
    ap = argparse.ArgumentParser(description="The game playing itself with the live model, and a report.")
    ap.add_argument("--turns", type=int, default=10, help="how many narrations")
    ap.add_argument("--speed", type=float, default=4.0, help="how many times faster the game runs (the model isn't)")
    ap.add_argument("--quest", default="", help="the traveller's quest (else it makes one up)")
    ap.add_argument("--seed", type=int, default=0, help="the model's seed for the run (else the game's own)")
    ap.add_argument("--report", default="", help="only write the report, from this run log")
    ap.add_argument("--godot", default="", help="the Godot to run (else GODOT_BIN or tools/godot_path.txt)")
    ap.add_argument("--anyway", action="store_true", help="run even if the graphics card is busy")
    ap.add_argument("--journey", default="", help="carry on a journey (last, or its last place) or begin one (new); else nothing's kept")
    ap.add_argument("--lines", default="", help="a scripted play: a JSON list of player lines, said in turn (as many turns)")
    ap.add_argument("--settle", type=float, default=0.0, help="game seconds after each has played out before the next (time to make things)")
    ap.add_argument("--shots", default="", help="a picture as each line settles, in this folder: the game in a window kept behind")
    args = ap.parse_args()
    if args.report:
        print(write_report(Path(args.report)))
        return
    why = card.busy(own=OWN)
    if why:
        print(f"The graphics card isn't quiet: {why}.")
        if not args.anyway:
            sys.exit("Stopped. Close it, or add --anyway.")
    godot = godot_binary(args.godot)
    print("Importing assets...", flush=True)
    imported(godot)
    turns = len(json.loads(Path(args.lines).read_text(encoding="utf-8"))) if args.lines else args.turns
    print(f"Playing {turns} turns at {args.speed:g}x...", flush=True)
    log = play(godot, turns=turns, speed=args.speed, quest=args.quest, seed=args.seed, journey=args.journey,
               lines=args.lines, settle=args.settle, shots=args.shots)
    if log is None:
        sys.exit("No run log was written.")
    print(write_report(log))


def imported(godot):
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def play(godot, turns=10, speed=4.0, quest="", seed=0, journey="", lines="", settle=0.0, shots="", limit_minutes=0, fake=False):
    """One play of the game by itself; the run log's path (None if none was written). Headless, unless
    `shots` wants pictures: then in a window kept behind whatever's in front (tools/launch_quietly.py)."""
    logs = ROOT / "logs"
    before = set(logs.glob("run_*.jsonl"))
    # The new game with our own reader beside the storyteller, as F5 plays it, and silent.
    own = ["res://scenes/scene_game.tscn", "--", "--pair", "--mute", f"--speed={speed}"]
    if lines:
        turns = len(json.loads(Path(lines).read_text(encoding="utf-8")))
        own.append(f"--lines={Path(lines).resolve().as_posix()}")
    own.append(f"--autoplay={turns}")
    own += [f"--journey={journey}"] if journey else []
    own += [f"--quest={quest}"] if quest else []
    own += [f"--seed={seed}"] if seed else []
    own += [f"--settle={settle:g}"] if settle else []
    own += ["--fake"] if fake else []  # the fake AI: the tool itself tried, no model
    started = time.time()
    if shots:
        Path(shots).mkdir(parents=True, exist_ok=True)
        own.append(f"--line-shots={Path(shots).resolve().as_posix()}")
        limit = limit_minutes or int(turns * (4 + settle / 60) + 15)
        cmd = [sys.executable, str(ROOT / "tools" / "launch_quietly.py"), "--behind", "--limit", str(limit), "--",
               "--path", str(ROOT), "--resolution", "1280x720"] + own
    else:
        cmd = [godot, "--headless", "--path", str(ROOT)] + own
    printed = subprocess.run(cmd, cwd=ROOT, text=True, encoding="utf-8", errors="replace",
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout
    errors = [line for line in printed.splitlines() if "ERROR" in line]
    for line in printed.splitlines():
        if "SCRIPT" in line:
            print(line)
    if errors:
        # Headless drawing complains about things it can't draw; the distinct ones, counted.
        print(f"Godot printed {len(errors)} errors: " + "; ".join(sorted(set(e.strip() for e in errors))[:5]))
    new = sorted(set(logs.glob("run_*.jsonl")) - before, key=lambda p: p.stat().st_mtime)
    if not new:
        return None
    print(f"Played in {time.time() - started:.0f} s; log {new[-1].relative_to(ROOT)}", flush=True)
    return new[-1]


def read(log):
    lines = []
    for raw in log.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            lines.append(json.loads(raw))
        except json.JSONDecodeError:
            pass
    return lines


def turns_of(lines):
    """The log cut into turns: each from its autoplay_said to the next."""
    turns, now = [], None
    for line in lines:
        if line.get("event") == "autoplay_said":
            now = {"said": line, "events": []}
            turns.append(now)
        elif now is not None:
            now["events"].append(line)
    return turns


def summary(turn):
    said = turn["said"]
    out = {"turn": said.get("turn"), "said": said.get("said", ""), "kind": "", "made": "", "seconds": None,
           "stuck": "", "designed": [], "seen": [], "stood_in": [], "problems": [], "fallback": False, "retries": 0}
    for e in turn["events"]:
        kind = e.get("event")
        if kind == "story" and e.get("said") == out["said"]:
            out["kind"], out["made"] = e.get("kind", ""), e.get("made", "")
        elif kind == "autoplay_played":
            out["seconds"] = e.get("seconds")
        elif kind == "autoplay_stuck":
            out["stuck"] = f"{e.get('kind')}: {e.get('where')} after {e.get('seconds')} s"
        elif kind == "designed":
            out["designed"].append(f"{e.get('words')} ({e.get('family')}, {e.get('parts')} parts, {e.get('seconds')} s"
                                   + (f"; {'; '.join(e.get('problems'))}" if e.get("problems") else "") + ")")
        elif kind == "sightings":
            out["seen"] += [f"{t['words']} x{t['count']} {t['where']}" for t in e.get("things", [])]
            if e.get("invented"):
                out["problems"].append("sightings invented: " + ", ".join(e["invented"]))
        elif kind == "stand_in":
            out["stood_in"].append(e.get("id", "") + (f" (was {e['was']})" if e.get("was") else ""))
        elif kind == "reply" and e.get("problems"):
            out["retries"] += 1
            out["problems"] += [p for p in e["problems"] if p not in out["problems"]]
        elif kind == "stand_in_dropped":
            out["stood_in"].append(f"{e.get('words')} dropped: not a thing")
        elif kind == "keywords":
            out["fallback"] = True
    return out


def write_report(log):
    lines = read(log)
    start = next((e for e in lines if e.get("event") == "autoplay_start"), {})
    turns = [summary(t) for t in turns_of(lines)]
    quest = next((t["said"].get("quest") for t in turns_of(lines) if t["said"].get("quest")), start.get("quest", ""))
    played = [t["seconds"] for t in turns if t["seconds"] is not None]
    stuck = [t for t in turns if t["stuck"]]
    kinds = {}
    for t in turns:
        kinds[t["kind"] or "?"] = kinds.get(t["kind"] or "?", 0) + 1
    md = [f"# Autoplay: {log.name}", "",
          f"**Quest:** {quest}", "",
          f"- **Turns:** {len(turns)} of {start.get('turns', '?')}, at {start.get('speed', 1)}x"
          + ("" if any(e.get("event") == "autoplay_done" for e in lines) else " (**not finished**)"),
          f"- **Became:** " + ", ".join(f"{k} {v}" for k, v in sorted(kinds.items())),
          f"- **Played out in** (game seconds): median {sorted(played)[len(played) // 2] if played else '-'}, worst {max(played) if played else '-'}",
          f"- **Stuck:** {len(stuck)}; **fell back to keywords:** {sum(t['fallback'] for t in turns)}; **retried:** {sum(1 for t in turns if t['retries'])}",
          f"- **Designed:** {sum(len(t['designed']) for t in turns)}; **stood in for:** {sum(len(t['stood_in']) for t in turns)}; "
          f"**seen on the way:** {sum(len(t['seen']) for t in turns)}",
          f"- **Unusable traveller replies:** {sum(1 for e in lines if e.get('event') == 'autoplay_unusable')}", ""]
    for t in turns:
        md.append(f"## {t['turn']}. {t['said']}")
        md.append(f"- became: **{t['kind'] or '?'}** {t['made']}" + (f"; played out in {t['seconds']} s" if t["seconds"] is not None else ""))
        for label, key in (("stuck", "stuck"),):
            if t[key]:
                md.append(f"- **{label}:** {t[key]}")
        if t["fallback"]:
            md.append("- **fell back to keywords**")
        for label, key in (("designed", "designed"), ("seen on the way", "seen"), ("stood in for", "stood_in"), ("problems", "problems")):
            if t[key]:
                md.append(f"- {label}: " + "; ".join(t[key]))
        md.append("")
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / (log.stem.replace("run_", "") + ".md")
    path.write_text("\n".join(md), encoding="utf-8")
    return "\n".join(md[:10]) + f"\n\nReport: {path.relative_to(ROOT)}"


if __name__ == "__main__":
    main()
