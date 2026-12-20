"""The whole new game, played (rule 9): journeys the old game's autoplays narrated, told to the new
game one narration every 25 s, a picture every few seconds, for judging blind the next morning.

Each journey is a run log's narrations in order (logs/run_*.jsonl), those close to a test narration
left out. The game runs as a player would have it, storyteller, designs and things made from
pictures and all, in a window kept behind whatever's in front (tools/launch_quietly.py --behind:
the pictures come from the game's own render, so a window over it doesn't matter).

    python tools/night_ride.py --journeys 6 --each 20
        -> reports/night_ride/<date>/<n>/*.png, journeys.json, and each game's run log named there
"""

import argparse
import glob
import json
import pathlib
import random
import subprocess
import sys
import time

import reader_data

ROOT = pathlib.Path(__file__).resolve().parent.parent
SAY_EVERY = 25  # scripts/scene/scene_game.gd's SAY_EVERY


def journeys(count: int, each: int) -> list:
    found = []
    for path in sorted(glob.glob(str(ROOT / "logs" / "run_*.jsonl"))):
        said = []
        for line in open(path, encoding="utf-8", errors="replace"):
            try:
                d = json.loads(line)
            except json.JSONDecodeError:
                continue
            if d.get("event") == "sent" and isinstance(d.get("said"), str) and "||" not in d["said"]:
                said.append(d["said"].strip())
        kept = [s for s in said if reader_data.unseen([{"narration": s}])]
        if len(kept) >= each:
            found.append({"from": pathlib.Path(path).name, "said": kept[:each]})
    random.Random(14).shuffle(found)
    return found[:count]


def godot() -> str:
    exe = pathlib.Path((ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip())
    windowed = exe.with_name(exe.name.replace("_console", ""))
    return str(windowed if windowed.exists() else exe)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--journeys", type=int, default=6)
    p.add_argument("--each", type=int, default=20)
    p.add_argument("--every", type=float, default=5.0)
    a = p.parse_args()
    out = ROOT / "reports" / "night_ride" / time.strftime("%Y-%m-%d_%H-%M")
    out.mkdir(parents=True, exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()
    chosen = journeys(a.journeys, a.each)
    exe = godot()
    subprocess.run([exe, "--headless", "--path", str(ROOT), "--import"], capture_output=True)
    for n, j in enumerate(chosen):
        shots = out / str(n)
        shots.mkdir(exist_ok=True)
        until = len(j["said"]) * SAY_EVERY + 180  # the opening, and the last scene's things made
        logs_before = set(glob.glob(str(ROOT / "logs" / "run_*.jsonl")))
        started = time.time()
        args = [sys.executable, str(ROOT / "tools" / "launch_quietly.py"), "--behind", "--limit", str(int(until / 60) + 5), "--",
                "--path", str(ROOT), "--resolution", "1280x720", "res://scenes/scene_game.tscn", "--",
                "--say=" + "||".join(j["said"]), "--shots=" + shots.as_posix(), "--every=%s" % a.every, "--until=%d" % until]
        done = subprocess.run(args, capture_output=True, text=True)
        new_logs = sorted(set(glob.glob(str(ROOT / "logs" / "run_*.jsonl"))) - logs_before)
        j.update({"n": n, "shots": shots.relative_to(ROOT).as_posix(), "minutes": round((time.time() - started) / 60, 1),
                  "exit": done.returncode, "run_logs": [pathlib.Path(x).name for x in new_logs], "pictures": len(list(shots.glob("*.png")))})
        print("journey %d: %d narrations, %d pictures, %.0f min, exit %d" % (n, len(j["said"]), j["pictures"], j["minutes"], done.returncode), flush=True)
        (out / "journeys.json").write_text(json.dumps(chosen, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
    import backup  # what can't be remade, to the private backup
    backup.run()
