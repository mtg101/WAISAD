#!/usr/bin/env python3
"""The "make anything" try-out (M11): can the storyteller design what it's told out of simple
shapes, with nothing written for it beforehand? For each test narration it's asked twice over:
first the scene (the ground, the look, and the things in it, with how many and how they're
arranged), then each thing in it, as parts (boxes, cylinders, spheres, cones...) with sizes,
places, materials, colours, and repeats. Code builds them (scenes/sketch/compose.tscn) and
shot.py takes a picture of each (a window opens off the screen).

    python tools/compose_try.py                          # every test, then a picture of each
    python tools/compose_try.py --only airship,swamp     # some of them
    python tools/compose_try.py --no-shots               # designs only

Everything goes to reports/compose_try/: <id>.json (the scene, each thing's design, timings) and
<id>.png. Ollama must be running with qwen3.5:9b.
"""
import argparse
import json
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SERVER = "http://127.0.0.1:11434"
MODEL = "qwen3.5:9b"
OUT = ROOT / "reports" / "compose_try"  # a folder in it for each round (--round)

TESTS = json.loads((ROOT / "data" / "make_tests.json").read_text(encoding="utf-8"))["tests"]

SHAPES = ["box", "cylinder", "sphere", "cone", "wedge", "torus", "capsule"]
MATERIALS = ["wood", "stone", "brick", "iron", "brass", "gold", "canvas", "cloth", "thatch", "tile",
             "glass", "bone", "leather", "scales", "fur", "leaves", "bark", "ice", "snow", "water", "mud", "paint"]
GROUNDS = ["grass", "mud", "swamp", "sand", "snow", "ice", "stone", "dirt", "water"]
ARRANGEMENTS = ["one", "scattered", "row", "ring", "cluster", "grid", "along_the_road", "in_the_water", "in_the_air"]

SCENE_SCHEMA = {
    "type": "object",
    "properties": {
        "ground": {"type": "string", "enum": GROUNDS},
        "ground_colour": {"type": "string", "description": "#rrggbb"},
        "water": {"type": "number", "description": "how much of the ground is water, 0 to 1"},
        "water_colour": {"type": "string", "description": "#rrggbb"},
        "time_of_day": {"type": "string", "enum": ["dawn", "day", "dusk", "night"]},
        "weather": {"type": "string", "enum": ["clear", "cloudy", "rain", "storm", "fog"]},
        "things": {"type": "array", "items": {
            "type": "object",
            "properties": {
                "name": {"type": "string"},
                "looks_like": {"type": "string", "description": "a short description of its shape"},
                "count": {"type": "integer"},
                "arrangement": {"type": "string", "enum": ARRANGEMENTS},
                "size_m": {"type": "number", "description": "its biggest dimension in metres"},
            },
            "required": ["name", "looks_like", "count", "arrangement", "size_m"],
        }},
    },
    "required": ["ground", "ground_colour", "water", "water_colour", "time_of_day", "weather", "things"],
}

VEC = {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}
THING_SCHEMA = {
    "type": "object",
    "properties": {
        "parts": {"type": "array", "minItems": 3, "items": {
            "type": "object",
            "properties": {
                "name": {"type": "string"},
                "shape": {"type": "string", "enum": SHAPES},
                "material": {"type": "string", "enum": MATERIALS},
                "colour": {"type": "string", "description": "#rrggbb"},
                "centre": VEC,
                "size": VEC,
                "turn": VEC,
                "copies": {"type": "integer", "description": "1, or how many in a line"},
                "step": VEC,
                "mirrored": {"type": "boolean", "description": "true: a copy on the other side too (z flipped)"},
            },
            "required": ["name", "shape", "material", "colour", "centre", "size", "turn", "copies", "step", "mirrored"],
        }},
    },
    "required": ["parts"],
}

SIDES = ["top", "bottom", "front", "back", "left", "right", "sides", "ends", "around", "middle"]
ATTACHED_SCHEMA = {
    "type": "object",
    "properties": {
        "parts": {"type": "array", "minItems": 3, "items": {
            "type": "object",
            "properties": {
                "name": {"type": "string"},
                "shape": {"type": "string", "enum": SHAPES},
                "material": {"type": "string", "enum": MATERIALS},
                "colour": {"type": "string", "description": "#rrggbb"},
                "size": VEC,
                "on": {"type": "string", "description": "ground, or the name of a part listed before"},
                "side": {"type": "string", "enum": SIDES},
                "count": {"type": "integer"},
                "rows": {"type": "integer"},
                "facing": {"type": "string", "enum": ["up", "along", "across", "out"]},
            },
            "required": ["name", "shape", "material", "colour", "size", "on", "side", "count", "rows", "facing"],
        }},
    },
    "required": ["parts"],
}

ATTACHED_RULES = """You design one thing for a game world out of simple shapes (box, cylinder, sphere, cone, wedge, torus, capsule) by saying how the parts attach, not where they are: code places them. The main body first, "on": "ground". Every other part is "on" a part listed before it, at a "side" of it: top, bottom, front, back (its front is the way it faces or goes), left, right, sides (left and right), ends (front and back), around (a ring round it), middle (inside it). size is [length, height, width] in metres of one copy, as it stands in the thing. count is how many in all: if you are told a number, exactly that; rows is how many rows they are in. facing is the long way of a cylinder, cone or capsule: up, along (front to back), across (side to side), or out (pointing away from the side it's on, like a cannon). Give each part a fitting material and a #rrggbb colour. Use 4 to 14 parts."""

SCENE_RULES = """You design scenes for a game world built from simple 3D shapes. Given what the traveller sees, give the ground (its kind and colour), how much of it is water, the time of day and the weather it suggests (dusk and fog for something eerie), and the things in it: every distinct kind of thing, each once, with how many there are, how they are arranged, and their biggest size in metres (a person is 1.8, a cottage 8, a tall tree 15). Include the things that make the place what it is (the reeds and dead trees of a swamp, the crates of a quay), at most 7 kinds. The most important thing first. A thing's own parts are not separate things: an airship's cannons, a tower's gears, a ship's masts belong in its looks_like (with their number, if the narration gives one), not in the list. Colours as #rrggbb."""

THING_RULES = """You design one thing for a game world out of simple shapes: box, cylinder (upright), sphere, cone (point up), wedge (a ramp, high side up), torus (a flat ring), capsule (upright). Each part has a centre and a size [x, y, z] in metres: y is up, the thing stands on y = 0, x is its length (its front is +x), z its width. turn is [x, y, z] in degrees (a cylinder turned [0, 0, 90] lies along x). Parts touch or overlap: nothing floats loose. Use "copies" and "step" (the gap from one copy to the next, in metres) for rows of the same part, and "mirrored" for a copy on the other side (z flipped). Give each part a fitting material and a #rrggbb colour. Use 4 to 14 parts; the main body first. If you are told how many of something it has, make exactly that many: copies times rows, doubled if mirrored."""


def ask(system, user, schema, seed=1):
    body = {"model": MODEL, "stream": False, "think": False, "format": schema, "options": {"temperature": 0.4, "seed": seed, "num_ctx": 4096},
            "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}], "keep_alive": "30m"}
    start = time.time()
    request = urllib.request.Request(SERVER + "/api/chat", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=300) as reply:
        text = json.loads(reply.read().decode())["message"]["content"]
    return json.loads(text), time.time() - start


def design(narration, attached=True):
    scene, took = ask(SCENE_RULES, narration, SCENE_SCHEMA)
    out = {"narration": narration, "scene": scene, "seconds": {"scene": round(took, 1)}, "things": {}}
    for thing in scene.get("things", []):
        name = thing["name"]
        ask_for = "%s: %s. About %s m at its biggest. (In: %s)" % (name, thing.get("looks_like", ""), thing.get("size_m", ""), narration)
        made, took = ask(ATTACHED_RULES, ask_for, ATTACHED_SCHEMA) if attached else ask(THING_RULES, ask_for, THING_SCHEMA)
        out["things"][name] = made
        out["seconds"][name] = round(took, 1)
        print("    %-24s %2d parts  %4.1f s" % (name[:24], len(made.get("parts", [])), took), flush=True)
    return out


def godot_console():
    return (ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip()


def godot():
    exe = Path((ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip())
    windowed = exe.with_name(exe.name.replace("_console", ""))
    return str(windowed if windowed.exists() else exe)


def main():
    ap = argparse.ArgumentParser(description="Can the storyteller design anything out of simple shapes?")
    ap.add_argument("--only", default="", help="comma-separated test ids")
    ap.add_argument("--no-shots", action="store_true")
    ap.add_argument("--shots-only", action="store_true", help="pictures of the designs already made")
    ap.add_argument("--round", default="r4", help="a name for this try: its own folder")
    ap.add_argument("--coordinates", action="store_true", help="parts placed by coordinates (round 2), not by attachment")
    ap.add_argument("--python", action="store_true", help="designed here (rounds 2 and 3), not by the game's Designer with its checks")
    args = ap.parse_args()
    global OUT
    OUT = OUT / args.round
    OUT.mkdir(parents=True, exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()
    ids = [i for i in args.only.split(",") if i] or list(TESTS)
    if not args.shots_only and not args.python and not args.coordinates:
        # The game's own Designer (scripts/make/designer.gd), checked and asked again: run headless.
        (OUT / "tests.json").write_text(json.dumps({t: TESTS[t] for t in ids}), encoding="utf-8")
        subprocess.run([godot_console(), "--headless", "--path", str(ROOT), "--script", "res://tools/compose_try.gd", "--",
                        "--tests=" + (OUT / "tests.json").as_posix(), "--out=" + OUT.as_posix()])
    elif not args.shots_only:
        for test in ids:
            print("%s: %s" % (test, TESTS[test]), flush=True)
            made = design(TESTS[test], not args.coordinates)
            print("  scene %.1f s: %s" % (made["seconds"]["scene"], ", ".join("%d %s (%s)" % (t["count"], t["name"], t["arrangement"]) for t in made["scene"]["things"])))
            (OUT / (test + ".json")).write_text(json.dumps(made, indent=2), encoding="utf-8")
    if args.no_shots:
        return
    for test in ids:
        for view, extra in (("thing", ["--hero"]), ("scene", [])):
            subprocess.run([sys.executable, str(ROOT / "tools" / "shot.py"), "res://scenes/sketch/compose.tscn", "--out", str(OUT / ("%s_%s.png" % (test, view))),
                            "--file=" + (OUT / (test + ".json")).as_posix(), "--clear"] + extra)


if __name__ == "__main__":
    main()
