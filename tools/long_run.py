"""The long run (plan: building the long run, then the long run overnight): one long journey, to see
whether the game slows, fills the graphics card or runs out of memory as the kept world, the made
things and the save pile up (golden rule 7: measure, don't guess).

The game plays itself (the storyteller as the traveller, `--autoplay`), a new journey, as a player
would have it: storyteller, designs, things made from pictures, sound. In a window kept behind
whatever's in front (tools/launch_quietly.py --behind), muted. Every minute this notes the graphics
card's memory and how busy it is (nvidia-smi) and the game's working memory (its Godot's, by its scene); the game
itself logs `health` every minute (scripts/scene/scene_health.gd). Afterwards, the morning page:
each figure against the narrations told so far, and anything that only climbs called out.

    python tools/long_run.py --trial              # a few narrations: the whole thing end to end (about 15 min)
    python tools/long_run.py --turns 300          # the overnight run
    python tools/long_run.py --trial --no-make --every 10   # the frame rate with nothing made, the card read every 10 s
    python tools/long_run.py --report reports/long_run/<time>     # the page again, from a run's files
        -> reports/long_run/<time>/page.md, outside.jsonl (the card, each minute), and the game's run log named there
"""

import argparse
import glob
import json
import pathlib
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "long_run"
EVERY = 60.0
# The figures that grow with the journey by design (the world kept, things made): called out only if
# they grow faster than the narrations told.
GROWS = ("told", "save_kb", "made_files", "made_mb")  # list-check: not content (the health figures' names)


def outside() -> dict:
    """The graphics card's memory and use, and the game's working memory, now."""
    out = {"t": time.strftime("%Y-%m-%d %H:%M:%S")}
    try:
        used, total, busy = subprocess.run(["nvidia-smi", "--query-gpu=memory.used,memory.total,utilization.gpu", "--format=csv,noheader,nounits"],
                                           capture_output=True, text=True, timeout=30).stdout.strip().split(",")[:3]
        out.update({"card_mb": int(used), "card_total_mb": int(total), "card_busy": int(busy)})
    except (OSError, ValueError, subprocess.SubprocessError):
        pass
    try:  # only the game's Godot (started with its scene), not the editor's language server VS Code runs
        ps = ("Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | Where-Object { $_.CommandLine -like '*scene_game.tscn*' } "
              "| Measure-Object -Property WorkingSetSize -Sum | ForEach-Object { $_.Sum }")
        listed = subprocess.run(["powershell", "-NoProfile", "-Command", ps], capture_output=True, text=True, timeout=60).stdout.strip()
        if listed:
            out["game_ram_mb"] = round(int(listed) / 1048576)
    except (OSError, ValueError, subprocess.SubprocessError):
        pass
    return out


def run(turns: int, speed: float, folder: pathlib.Path, no_make: bool = False, every: float = EVERY) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()
    limit = int(turns * 3 + 30)  # minutes: a narration's played out in about one to two, and the opening
    logs_before = set(glob.glob(str(ROOT / "logs" / "run_*.jsonl")))
    args = [sys.executable, str(ROOT / "tools" / "launch_quietly.py"), "--behind", "--limit", str(limit), "--",
            "--path", str(ROOT), "--resolution", "1280x720", "res://scenes/scene_game.tscn", "--",
            "--pair", "--mute", "--autoplay=%d" % turns, "--speed=%g" % speed, "--journey=new"] + (["--no-make"] if no_make else [])
    started = time.time()
    printed = open(folder / "game_output.txt", "w", encoding="utf-8", errors="replace")  # to a file: a pipe read only at the end fills and stalls the game
    game = subprocess.Popen(args, stdout=printed, stderr=subprocess.STDOUT, text=True)
    with open(folder / "outside.jsonl", "a", encoding="utf-8") as noted:
        while game.poll() is None:
            noted.write(json.dumps(outside()) + "\n")
            noted.flush()
            for _ in range(int(every)):
                if game.poll() is not None:
                    break
                time.sleep(1)
    printed.close()
    said = (folder / "game_output.txt").read_text(encoding="utf-8", errors="replace")
    new_logs = sorted(set(glob.glob(str(ROOT / "logs" / "run_*.jsonl"))) - logs_before)
    meta = {"turns": turns, "speed": speed, "minutes": round((time.time() - started) / 60, 1), "exit": game.returncode,
            "run_logs": [pathlib.Path(x).name for x in new_logs], "launcher": said[-2000:]}
    (folder / "run.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    print("played %d turns in %.0f min, exit %d" % (turns, meta["minutes"], game.returncode), flush=True)


def _lines(path: pathlib.Path, event: str) -> list:
    out = []
    for line in open(path, encoding="utf-8", errors="replace"):
        try:
            d = json.loads(line)
        except json.JSONDecodeError:
            continue
        if d.get("event") == event:
            out.append(d)
    return out


def _climbs(values: list) -> bool:
    """Only climbs: each third higher than the one before, the last a fifth above the first."""
    if len(values) < 6:
        return False
    n = len(values) // 3
    first, middle, last = (sum(v) / len(v) for v in (values[:n], values[n:2 * n], values[2 * n:]))
    return first < middle < last and last > first * 1.2 + 1e-9


def report(folder: pathlib.Path) -> str:
    meta = json.loads((folder / "run.json").read_text(encoding="utf-8"))
    log = ROOT / "logs" / meta["run_logs"][-1] if meta["run_logs"] else None
    health = _lines(log, "health") if log and log.exists() else []
    card = [json.loads(x) for x in open(folder / "outside.jsonl", encoding="utf-8")] if (folder / "outside.jsonl").exists() else []
    reads = _lines(log, "language") if log and log.exists() else []
    lines = ["# The long run, %s" % folder.name, "",
             "%d turns asked, %d narrations read, %.0f minutes, exit %d (run log `%s`)." % (
                 meta["turns"], len(reads), meta["minutes"], meta["exit"], log.name if log else "none"), ""]
    rows = []
    figures = sorted({k for h in health for k in h if k not in ("t", "event", "at_ms")})
    told = [float(h.get("told", 0)) for h in health]
    for key in figures:
        values = [float(h.get(key, 0) or 0) for h in health]
        rows.append((key, values))
    for key in ("card_mb", "card_busy", "game_ram_mb"):
        values = [float(c[key]) for c in card if key in c]
        if values:
            rows.append((key, values))
    rows.append(("reading_ms", [float(r.get("ms", 0)) for r in reads]))
    lines += ["| figure | first | a quarter in | half way | three quarters | last | lowest | highest | |", "|---|---|---|---|---|---|---|---|---|"]
    called = []
    for key, values in rows:
        if not values:
            continue
        at = lambda f: values[min(len(values) - 1, int(f * (len(values) - 1)))]  # noqa: E731
        climbing = _climbs(values)
        if climbing and key in GROWS and key != "told" and told and _climbs(told):
            per = [v / max(1.0, t) for v, t in zip(values, told)]
            climbing = _climbs(per)  # grows faster than the journey, not just with it
        if climbing and key != "told":
            called.append(key)
        lines.append("| %s | %g | %g | %g | %g | %g | %g | %g | %s |" % (key, values[0], at(0.25), at(0.5), at(0.75), values[-1], min(values), max(values),
                                                                      "**only climbs**" if climbing and key != "told" else ""))
    lines += ["", "**Only climbs:** %s." % (", ".join(called) if called else "nothing"), "",
              "Each figure is in time order: the game's own (`health`, every minute), the card and the game's working memory from outside "
              "(every minute), and each reading's time. Figures that grow with the journey by design (the save, the made things) are called out "
              "only if they grow faster than the narrations told."]
    page = "\n".join(lines) + "\n"
    (folder / "page.md").write_text(page, encoding="utf-8")
    return page


def main() -> None:
    ap = argparse.ArgumentParser(description="One long journey, the game playing itself, measured; and the morning page.")
    ap.add_argument("--turns", type=int, default=300)
    ap.add_argument("--trial", action="store_true", help="a few narrations: the whole thing end to end")
    ap.add_argument("--speed", type=float, default=1.0, help="as a player would ride (1); faster rides the way quicker")
    ap.add_argument("--report", default="", help="only write the page, from a run's folder")
    ap.add_argument("--no-make", action="store_true", help="nothing made from pictures: the frame rate with the card not shared")
    ap.add_argument("--every", type=float, default=EVERY, help="seconds between the card's readings (the game's frames come every 10)")
    a = ap.parse_args()
    if a.report:
        print(report(pathlib.Path(a.report)))
        return
    folder = OUT / time.strftime("%Y-%m-%d_%H-%M")
    run(4 if a.trial else a.turns, a.speed, folder, a.no_make, a.every)
    print(report(folder))


if __name__ == "__main__":
    main()
