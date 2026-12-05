#!/usr/bin/env python3
"""Takes a screenshot of a scene: imports assets, opens the scene in a Godot window for a moment,
saves the picture and quits. Scenes that support it read  -- --shot=<file>  (see
scripts/sketch/inn_at_dusk.gd).

    python tools/shot.py                                   # the inn at dusk
    python tools/shot.py res://scenes/sketch/inn_at_dusk.tscn --out reports/shots/inn.png
    python tools/shot.py res://scenes/sketch/catalogue_grid.tscn --view=small   # extra args go to the scene

Needs a real window (rendering doesn't work headless), so it flashes up briefly.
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
    ap = argparse.ArgumentParser(description="Screenshot a scene.")
    ap.add_argument("scene", nargs="?", default="res://scenes/sketch/inn_at_dusk.tscn")
    ap.add_argument("--out", default=None, help="where to save the PNG (default reports/shots/<scene>.png)")
    ap.add_argument("--size", default="1600x900")
    args, extra = ap.parse_known_args()  # anything else (e.g. --view=small) goes to the scene
    out = Path(args.out) if args.out else ROOT / "reports" / "shots" / (Path(args.scene).stem + ".png")
    out = out if out.is_absolute() else ROOT / out
    out.parent.mkdir(parents=True, exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()  # screenshots aren't game assets: Godot skips the folder
    exe = godot()
    subprocess.run([exe, "--headless", "--path", str(ROOT), "--import"], capture_output=True)
    done = subprocess.run([exe, "--path", str(ROOT), "--resolution", args.size, args.scene, "--",
                           "--shot=" + out.as_posix()] + extra, capture_output=True, text=True, timeout=180)
    if not out.exists():
        print(done.stdout[-2000:], done.stderr[-2000:])
        sys.exit("No screenshot was saved.")
    print("Saved", out)


if __name__ == "__main__":
    main()
