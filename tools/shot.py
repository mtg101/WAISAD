#!/usr/bin/env python3
"""Takes screenshots of a sketch scene: imports assets, opens the scene in a Godot window for a
moment, saves the picture(s) and quits. The sketch scenes read what follows  --  (see
scripts/sketch/sketch.gd).

    python tools/shot.py                                   # a place from the first fixture, at dusk
    python tools/shot.py --time=night --weather=rain       # it in that look
    python tools/shot.py --looks                           # it in all 9 looks, and a sheet of them
    python tools/shot.py res://scenes/sketch/catalogue_grid.tscn --view=small --looks
    python tools/shot.py res://scenes/scene_game.tscn --shots --every=2 --until=60 --fake "--say=..."
                                                           # the game: a picture every 2 s, in reports/shots/game/

One picture goes to reports/shots/<scene>.png (or --out); --looks go to reports/shots/looks/.
Anything else on the line (--time, --weather, --view) goes to the scene.
Needs a real window (rendering doesn't work headless), so it flashes up briefly. Godot's errors
(a shader that won't compile, a script error) are printed.
"""
import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def godot():
    path = ROOT / "tools" / "godot_path.txt"
    if not path.exists():
        sys.exit("Where's Godot? Put the full path of its .exe in tools/godot_path.txt.")
    exe = Path(path.read_text(encoding="utf-8").strip())
    # Prefer the windowed exe beside the console one, if it's there.
    windowed = exe.with_name(exe.name.replace("_console", ""))
    return str(windowed if windowed.exists() else exe)


def main():
    ap = argparse.ArgumentParser(description="Screenshot a sketch scene.")
    ap.add_argument("scene", nargs="?", default="res://scenes/sketch/place.tscn")
    ap.add_argument("--out", default=None, help="where to save the PNG (default reports/shots/<scene>.png)")
    ap.add_argument("--looks", action="store_true", help="all 9 looks (time x weather) and a sheet, in reports/shots/looks/")
    ap.add_argument("--shots", action="store_true", help="a picture every so often while the scene runs (it says when), in reports/shots/<scene>/")
    ap.add_argument("--size", default="1600x900")
    args, extra = ap.parse_known_args()  # anything else (e.g. --view=small) goes to the scene
    (ROOT / "reports").mkdir(exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()  # screenshots aren't game assets: Godot skips the folder
    if args.shots:
        out = ROOT / "reports" / "shots" / Path(args.scene).stem
        out.mkdir(parents=True, exist_ok=True)
        for old in out.glob("*.png"):
            old.unlink()
        ask = "--shots=" + out.as_posix()
    elif args.looks:
        out = ROOT / "reports" / "shots" / "looks"
        out.mkdir(parents=True, exist_ok=True)
        ask = "--looks=" + out.as_posix()
    else:
        out = Path(args.out) if args.out else ROOT / "reports" / "shots" / (Path(args.scene).stem + ".png")
        out = out if out.is_absolute() else ROOT / out
        out.parent.mkdir(parents=True, exist_ok=True)
        out.unlink(missing_ok=True)
        ask = "--shot=" + out.as_posix()
    exe = godot()
    subprocess.run([exe, "--headless", "--path", str(ROOT), "--import"], capture_output=True)
    # Off the screen, so it doesn't get in the way (it still draws there).
    done = subprocess.run([exe, "--path", str(ROOT), "--resolution", args.size, "--position", "-4000,-4000", args.scene, "--", ask] + extra,
                          capture_output=True, text=True, timeout=600)
    text = (done.stdout or "") + (done.stderr or "")
    errors = [line for line in text.splitlines() if "ERROR" in line or "error(" in line.lower()]
    for line in errors[:40]:
        print(line)
    saved = [line for line in text.splitlines() if line.startswith("Saved ")]
    for line in saved:
        print(line)
    if not saved:
        print(text[-3000:])
        sys.exit("Nothing was saved.")


if __name__ == "__main__":
    main()
