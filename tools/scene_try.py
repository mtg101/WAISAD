#!/usr/bin/env python3
"""Scenes from the language, as pictures, and how well they show what was said.

For each narration in data/language_narrations.json: the storyteller's answer in the language
(from a language_try run), then each thing in it designed by the storyteller out of simple shapes
(scripts/scene/scene_drawer.gd's design schema: shapes, sizes, places, colours, nothing else), then
a picture (tools/scene_shots.gd, a window started out of the way by launch_quietly.py), then the
AI eye: the storyteller shown the picture without the words, asked what it sees, then the narration
and how well the picture shows it (0 to 10).

    python tools/scene_try.py design               # answers + designs -> reports/scenes/<label>/<id>.json
    python tools/scene_try.py shoot                # the pictures (a window, out of the way)
    python tools/scene_try.py eye                  # the AI eye's scores, and the summary
    python tools/scene_try.py sheet                # index.md: each picture beside its words and score
    python tools/scene_try.py all                  # all four
    --label NAME (default s1)  --only a,b  --answers <language_try json> (default qwen d19, the game's)  --seed-index 0

Ollama must be running with qwen3.5:9b.
"""
import argparse
import base64
import json
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

import llama_server

ROOT = Path(__file__).resolve().parent.parent
SERVER = "http://127.0.0.1:11434"
MODEL = "qwen3.5:9b"
OUT = ROOT / "reports" / "scenes"

VEC = {"type": "array", "items": {"type": "number"}}
# The first way of asking (s1 to s5): shapes straight away.
DESIGN_SCHEMA = {
    "type": "object",
    "properties": {"parts": {"type": "array", "items": {
        "type": "object",
        "properties": {
            "shape": {"type": "string", "enum": ["box", "sphere", "cylinder", "cone", "torus", "capsule"]},
            "size_m": VEC, "at_m": VEC, "turn_deg": VEC, "colour": {"type": "string"},
        },
        "required": ["shape", "size_m", "at_m", "turn_deg", "colour"],
    }}},
    "required": ["parts"],
}

# The second way of asking (s6 on), the same as SceneDrawer.design_schema(): first the thing's parts in
# words, as seen from outside, then each part's shape.
DESIGN_SCHEMA_2 = {
    "type": "object",
    "properties": {
        "looks": {"type": "string"},
        "parts": {"type": "array", "items": {
            "type": "object",
            "properties": {
                "part": {"type": "string"},
                "shape": {"type": "string", "enum": ["box", "sphere", "cylinder", "cone", "torus", "capsule"]},
                "size_m": VEC, "at_m": VEC, "turn_deg": VEC, "colour": {"type": "string"},
            },
            "required": ["part", "shape", "size_m", "at_m", "turn_deg", "colour"],
        }},
    },
    "required": ["looks", "parts"],
}
DESIGN_ASK_2_FIRST = """First, in "looks": what someone would see of it from outside, part by part: each part that gives it its shape, how big it is beside the others, where it is on the thing (on top of, in front of, beside, under what), and its colour. Then "parts": one for each, named as in "looks", in that order.
"""

DESIGN_ASK = """Design one thing for a 3D world out of simple shapes, so that anyone seeing it would know what it is.
Shapes: box, sphere, cylinder (upright), cone (point up), torus (a flat ring), capsule (upright).
Each part: its shape; size_m [x, y, z] in metres (x its length, front to back; y its height; z its width); at_m [x, y, z], where the bottom centre of the part is, with the thing standing on y = 0, its middle at x = 0, z = 0 and its front towards +x; turn_deg [x, y, z], how far the part is turned (a cylinder turned [90, 0, 0] lies along z, [0, 0, 90] along x); colour as #rrggbb.
Parts touch or overlap: nothing floats loose unless it should. Every part must be seen from outside: a part wholly inside another can't be seen, so a part on top of another starts where the other ends (its at_m y is the other's at_m y plus its height). Use as few parts as make it clear (2 to 12), the biggest first.

The thing: %s
%s
It's in this scene: "%s"
"""

# Design ask 3 (13 Dec): ask 2 with turning said the other way round. Ask 2's one example, "a
# cylinder turned [90, 0, 0] lies along z", was copied as if it stood a part up: in round 10, 109 of
# 440 parts were round shapes laid on their side (tree trunks, legs, chimneys, a windmill's tower).
DESIGN_ASK_3 = DESIGN_ASK.replace(
    "turn_deg [x, y, z], how far the part is turned (a cylinder turned [90, 0, 0] lies along z, [0, 0, 90] along x);",
    "turn_deg [x, y, z], how far the part is turned: a cylinder, cone or capsule stands upright unturned, [0, 0, 0], as a trunk, a leg, "
    "a post or a chimney does; turn one only to lay it down or tilt it (a wheel, an axle, a log, an oar): [90, 0, 0] lays it along z, "
    "[0, 0, 90] along x;")
assert DESIGN_ASK_3 != DESIGN_ASK

SEE_SCHEMA = {"type": "object", "properties": {"seen": {"type": "string"}}, "required": ["seen"]}
SEE_ASK = "This is a picture of a simple 3D scene made of plain shapes. In two or three sentences: what does it show, and where?"
LIST_SCHEMA = {"type": "object", "properties": {"visible": {"type": "array", "items": {"type": "string"}}}, "required": ["visible"]}
LIST_ASK = ("A simple 3D scene made of plain shapes is to be made from the words below. List what a still picture of it should show "
            "(up to 6, the most important first): the things there, how many if it says, where they are, the ground, and the sky, "
            "light or weather if the words say. Only what could be seen in a still picture: no sounds, feelings or movement.\n\n"
            "The words: \"%s\"")
CHECK_SCHEMA = {"type": "object", "properties": {"checks": {"type": "array", "items": {"type": "object", "properties": {
    "item": {"type": "string"}, "shown": {"type": "string", "enum": ["yes", "partly", "no"]}}, "required": ["item", "shown"]}}},
    "required": ["checks"]}
CHECK_ASK = ("This picture of a simple 3D scene is made of plain shapes: a block or a ball standing for a thing is fine if its size, "
             "colour and place fit. For each item, does the picture show it: yes, partly, or no?\n\nYou saw: %s\n\nThe items:\n%s")
EYE = "eye2"  # the ruler: s1 and s2 were first scored with a single 0 to 10 judgement (eye1)


PAIR_SCHEMA = {"type": "object", "properties": {"why": {"type": "string"}, "better": {"type": "string", "enum": ["first", "second", "same"]}},
               "required": ["why", "better"]}
PAIR_ASK = ("Two pictures of simple 3D scenes made of plain shapes, both made from the same words. A block or a ball standing for a thing "
            "is fine if its size, colour and place fit. Which picture shows the words better: what is there, how many, where, the ground, "
            "the colours, the light? Say why in a sentence, then: first, second, or same.\n\nThe words: \"%s\"")


def ask(messages, schema, temperature=0.4, seed=1, predict=4096, model=None):
    if llama_server.is_llama(model):
        text, timing = llama_server.chat(messages, schema, temperature, seed, predict)
        try:
            return json.loads(text), timing["seconds"]
        except json.JSONDecodeError:
            return {}, timing["seconds"]
    body = {"model": model or MODEL, "stream": False, "think": False, "format": schema, "messages": messages, "keep_alive": "30m",
            "options": {"temperature": temperature, "seed": seed, "num_ctx": 8192, "num_predict": predict}}
    request = urllib.request.Request(SERVER + "/api/chat", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    started = time.time()
    with urllib.request.urlopen(request, timeout=600) as reply:
        text = json.loads(reply.read().decode())["message"]["content"]
    try:
        return json.loads(text), time.time() - started
    except json.JSONDecodeError:
        return {}, time.time() - started


def narrations(only):
    items = json.loads((ROOT / "data" / "language_narrations.json").read_text(encoding="utf-8"))["narrations"]
    return [n for n in items if not only or n["id"] in only]


def _key(words):
    return " ".join(str(words).lower().split())


def size_said(size):
    """Design ask 4: the thing's size in words, so its order can't be copied into the parts' [x, y, z]."""
    try:
        w, d, h = [round(float(v), 1) for v in size[:3]]
    except (TypeError, ValueError):
        return "Its size isn't known"
    return "One is about %g m wide, %g m deep and %g m tall" % (w, d, h)


def laid(design):
    """How many of a design's round parts (cylinder, cone, capsule) are turned onto their side."""
    def side(a):
        return 45 < abs(float(a)) % 180 < 135
    return sum(1 for p in design.get("parts", []) if p.get("shape") in ("cylinder", "cone", "capsule")
               and len(p.get("turn_deg") or []) == 3 and (side(p["turn_deg"][0]) or side(p["turn_deg"][2])))


def hidden(design):
    """How many of a design's parts lie wholly inside another (as unturned boxes): parts nobody sees."""
    boxes = []
    for part in design.get("parts", []):
        try:
            size = [abs(float(v)) for v in part["size_m"][:3]]
            at = [float(v) for v in part["at_m"][:3]]
        except (KeyError, TypeError, ValueError, IndexError):
            continue
        if len(size) == 3 and len(at) == 3:
            boxes.append(([at[0] - size[0] / 2, at[1], at[2] - size[2] / 2], [at[0] + size[0] / 2, at[1] + size[1], at[2] + size[2] / 2]))
    inside = 0
    for i, (lo, hi) in enumerate(boxes):
        for j, (lo2, hi2) in enumerate(boxes):
            if i != j and all(lo2[k] <= lo[k] + 1e-6 and hi[k] <= hi2[k] + 1e-6 for k in range(3)) and (lo, hi) != (lo2, hi2):
                inside += 1
                break
    return inside, len(boxes)


def design(folder, items, answers, index, way=1):
    """Each narration's answer, and a design for everything in it (one design for the same words)."""
    cache = {}
    for old in folder.glob("*.json"):
        if old.name != "summary.json":
            for words, made in json.loads(old.read_text(encoding="utf-8")).get("designs", {}).items():
                cache[_key(words)] = made
    for item in items:
        runs = answers.get(item["id"], [])
        if not runs:
            continue
        answer = runs[min(index, len(runs) - 1)]
        wanted = []
        for thing in answer.get("things", []):
            size = thing.get("size_m", [])
            wanted.append((thing.get("what", ""), (size_said(size) if way >= 4 else "One is about %s m (width, depth, height)" % size)
                           + "; its main colour is %s." % thing.get("colour", "")))
        for ground in answer.get("ground", []):
            for scatter in ground.get("scatter", []):
                wanted.append((scatter.get("what", ""), "Many of these lie scattered on %s: make one, at its real size." % ground.get("surface", {}).get("what", "the ground")))
        designs = {}
        took = 0.0
        for words, about in wanted:
            if not words:
                continue
            if _key(words) not in cache:
                content = (DESIGN_ASK_3 if way >= 3 else DESIGN_ASK) % (words, about, item["narration"])
                if way >= 2:
                    content += DESIGN_ASK_2_FIRST
                made, seconds = ask([{"role": "user", "content": content}], DESIGN_SCHEMA if way == 1 else DESIGN_SCHEMA_2)
                cache[_key(words)] = made
                took += seconds
            designs[words] = cache[_key(words)]
        out = {"id": item["id"], "narration": item["narration"], "answer": answer, "designs": designs}
        (folder / ("%s.json" % item["id"])).write_text(json.dumps(out, indent=1), encoding="utf-8")
        gone = [hidden(d) for d in designs.values()]
        down = sum(laid(d) for d in designs.values())
        print("  %-22s %2d things designed  %5.1f s  hidden parts %d of %d  round parts laid down %d" % (item["id"], len(designs), took, sum(g[0] for g in gone), sum(g[1] for g in gone), down), flush=True)


def shoot(folder, only, behind=False):
    godot = (ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip()
    windowed = Path(godot).with_name(Path(godot).name.replace("_console", ""))
    program = str(windowed if windowed.exists() else godot)
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], capture_output=True)
    args = [sys.executable, str(ROOT / "tools" / "launch_quietly.py"), "--program", program, "--limit", "20", "--",
            "--path", str(ROOT), "--resolution", "1280x720", "--script", "res://tools/scene_shots.gd", "--", "--dir=" + folder.as_posix()]
    if only:
        args.append("--only=" + ",".join(only))
    if behind:
        args.insert(2, "--behind")
    done = subprocess.run(args, capture_output=True, text=True)
    text = (done.stdout or "") + (done.stderr or "")
    for line in text.splitlines():
        if "ERROR" in line or "launch_quietly" in line or line.startswith("Pictures"):
            print(line)


def eye(folder, items, model=None):
    """The AI eye: what the words should show (from the words alone), what it sees (from the picture alone), then each item checked."""
    scores = {}
    for item in items:
        picture = folder / ("%s.png" % item["id"])
        if not picture.exists():
            continue
        image = base64.b64encode(picture.read_bytes()).decode()
        wanted, _ = ask([{"role": "user", "content": LIST_ASK % item["narration"]}], LIST_SCHEMA, temperature=0.0, model=model)
        listed = [str(w) for w in wanted.get("visible", [])][:6]
        seen, _ = ask([{"role": "user", "content": SEE_ASK, "images": [image]}], SEE_SCHEMA, temperature=0.0, model=model)
        checked, _ = ask([{"role": "user", "content": CHECK_ASK % (seen.get("seen", ""), "\n".join("- " + w for w in listed)), "images": [image]}],
                         CHECK_SCHEMA, temperature=0.0, model=model)
        marks = {"yes": 1.0, "partly": 0.5}
        checks = checked.get("checks", [])[:len(listed)]
        score = round(10.0 * sum(marks.get(c.get("shown", ""), 0.0) for c in checks) / max(1, len(listed)), 1)
        missing = [c.get("item", "") for c in checks if c.get("shown") == "no"]
        scores[item["id"]] = {"score": score, "seen": seen.get("seen", ""), "checks": checks, "missing": "; ".join(missing)}
        print("  %-22s %4.1f  missing: %s" % (item["id"], score, "; ".join(missing)[:90]), flush=True)
    if scores:
        mean = sum(s["score"] for s in scores.values()) / len(scores)
        name = EYE if not model else "%s %s" % (EYE, model)
        summary = {"label": folder.name, "eye": name, "when": time.strftime("%Y-%m-%d %H:%M"), "pictures": len(scores), "mean_score": round(mean, 2), "scores": scores}
        (folder / ("summary.json" if not model else "summary_%s.json" % model.replace(":", "_"))).write_text(json.dumps(summary, indent=1), encoding="utf-8")
        with (OUT / "history.jsonl").open("a", encoding="utf-8") as f:
            f.write(json.dumps({k: summary[k] for k in ("label", "eye", "when", "pictures", "mean_score")}) + "\n")
        print("The AI eye: %.1f out of 10 over %d pictures" % (mean, len(scores)))


def compare(folder, against, items, model=None):
    """Picture against picture: which of two rounds shows each sentence better, asked both ways round (so the order can't decide)."""
    wins = {"this": 0, "that": 0, "same": 0}
    rows = {}
    for item in items:
        mine, theirs = folder / ("%s.png" % item["id"]), against / ("%s.png" % item["id"])
        if not (mine.exists() and theirs.exists()):
            continue
        a, b = base64.b64encode(mine.read_bytes()).decode(), base64.b64encode(theirs.read_bytes()).decode()
        votes = []
        for pair, first_is_mine in (([a, b], True), ([b, a], False)):
            said, _ = ask([{"role": "user", "content": PAIR_ASK % item["narration"], "images": pair}], PAIR_SCHEMA, temperature=0.0, model=model)
            better = said.get("better", "same")
            votes.append("same" if better not in ("first", "second") else ("this" if (better == "first") == first_is_mine else "that"))
        vote = votes[0] if votes[0] == votes[1] else "same"
        wins[vote] += 1
        rows[item["id"]] = votes
        print("  %-22s %s" % (item["id"], " / ".join(votes)), flush=True)
    result = {"this": folder.name, "that": against.name, "model": model or MODEL, "when": time.strftime("%Y-%m-%d %H:%M"), "wins": wins, "votes": rows}
    with (OUT / "compare.jsonl").open("a", encoding="utf-8") as f:
        f.write(json.dumps(result) + "\n")
    print("%s better %d, %s better %d, no clear answer %d" % (folder.name, wins["this"], against.name, wins["that"], wins["same"]))


def sheet(folder, items):
    """index.md: every picture beside its words and the AI eye's score, worst first (for people)."""
    summary = folder / "summary.json"
    scores = json.loads(summary.read_text(encoding="utf-8"))["scores"] if summary.exists() else {}
    shown = [i for i in items if (folder / ("%s.png" % i["id"])).exists()]
    shown.sort(key=lambda i: scores.get(i["id"], {}).get("score", 99))
    lines = ["# Scenes from the language: %s" % folder.name, ""]
    if scores:
        lines += ["The AI eye: **%.1f out of 10** over %d pictures (worst first)." % (sum(s["score"] for s in scores.values()) / len(scores), len(scores)), ""]
    for item in shown:
        said = scores.get(item["id"], {})
        lines += ["## %s: %s" % (item["id"], said.get("score", "?")), "", "> %s" % item["narration"], "", "![](%s.png)" % item["id"], ""]
        if said:
            lines += ["- **The eye saw:** %s" % said.get("seen", ""), "- **Missing:** %s" % said.get("missing", ""), ""]
    (folder / "index.md").write_text("\n".join(lines), encoding="utf-8")
    print("Saved %s" % (folder / "index.md").relative_to(ROOT))


def main():
    ap = argparse.ArgumentParser(description="Scenes from the language, as pictures.")
    ap.add_argument("step", choices=["design", "shoot", "eye", "sheet", "compare", "all"])
    ap.add_argument("--label", default="s1")
    ap.add_argument("--only", default="")
    ap.add_argument("--answers", default=str(ROOT / "reports" / "language_try" / "qwen3.5_9b_d19.json"))
    ap.add_argument("--design-ask", type=int, default=3, help="2: the parts in words first (the drawer's schema); 3: 2, with round parts upright unless turned to lie down; 4: 3, with the thing's size said in words; 1: shapes straight away (s1 to s5)")
    ap.add_argument("--eye-model", default="", help="another model as the eye (its summary is kept apart)")
    ap.add_argument("--against", default="", help="compare: the other round's label")
    ap.add_argument("--seed-index", type=int, default=0)
    ap.add_argument("--behind", action="store_true", help="the window on a screen but behind (if a minimized one draws nothing)")
    args = ap.parse_args()
    only = [s for s in args.only.split(",") if s]
    folder = OUT / args.label
    folder.mkdir(parents=True, exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()
    items = narrations(only)
    if args.step in ("design", "all"):
        design(folder, items, json.loads(Path(args.answers).read_text(encoding="utf-8"))["answers"], args.seed_index, args.design_ask)
    if args.step in ("shoot", "all"):
        shoot(folder, only, args.behind)
    if args.step in ("eye", "all"):
        eye(folder, items, args.eye_model or None)
    if args.step == "compare":
        if not args.against:
            ap.error("compare needs --against <label>")
        compare(folder, OUT / args.against, items, args.eye_model or None)
    if args.step in ("sheet", "all"):
        sheet(folder, items)


if __name__ == "__main__":
    main()
