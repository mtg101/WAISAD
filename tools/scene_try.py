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
    --label NAME (default s1)  --only a,b  --answers <language_try json> (default qwen d15)  --seed-index 0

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

ROOT = Path(__file__).resolve().parent.parent
SERVER = "http://127.0.0.1:11434"
MODEL = "qwen3.5:9b"
OUT = ROOT / "reports" / "scenes"

VEC = {"type": "array", "items": {"type": "number"}}
# The same as SceneDrawer.design_schema(): geometry, the only choice offered.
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

DESIGN_ASK = """Design one thing for a 3D world out of simple shapes, so that anyone seeing it would know what it is.
Shapes: box, sphere, cylinder (upright), cone (point up), torus (a flat ring), capsule (upright).
Each part: its shape; size_m [x, y, z] in metres (x its length, front to back; y its height; z its width); at_m [x, y, z], where the bottom centre of the part is, with the thing standing on y = 0, its middle at x = 0, z = 0 and its front towards +x; turn_deg [x, y, z], how far the part is turned (a cylinder turned [90, 0, 0] lies along z, [0, 0, 90] along x); colour as #rrggbb.
Parts touch or overlap: nothing floats loose unless it should. Use as few parts as make it clear (2 to 12), the biggest first.

The thing: %s
%s
It's in this scene: "%s"
"""

SEE_SCHEMA = {"type": "object", "properties": {"seen": {"type": "string"}}, "required": ["seen"]}
SCORE_SCHEMA = {"type": "object", "properties": {"shows": {"type": "string"}, "missing": {"type": "string"}, "score": {"type": "integer"}},
                "required": ["shows", "missing", "score"]}
SEE_ASK = "This is a picture of a simple 3D scene made of plain shapes. In two or three sentences: what does it show, and where?"
SCORE_ASK = ("This picture of a simple 3D scene made of plain shapes was made from the words below. Plain shapes are fine: judge only whether "
             "it shows what the words say (what's there, where, how many, the ground, the weather and light), not how detailed it is. "
             "What does it show of what's said, and what's missing or wrong? Then a score from 0 (nothing of it) to 10 (all of it).\n\n"
             "You saw: %s\n\nThe words: \"%s\"")


def ask(messages, schema, temperature=0.4, seed=1, predict=4096):
    body = {"model": MODEL, "stream": False, "think": False, "format": schema, "messages": messages, "keep_alive": "30m",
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


def design(folder, items, answers, index):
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
            wanted.append((thing.get("what", ""), "One is about %s m (width, depth, height); its main colour is %s." % (size, thing.get("colour", ""))))
        for ground in answer.get("ground", []):
            for scatter in ground.get("scatter", []):
                wanted.append((scatter.get("what", ""), "Many of these lie scattered on %s: make one, at its real size." % ground.get("surface", {}).get("what", "the ground")))
        designs = {}
        took = 0.0
        for words, about in wanted:
            if not words:
                continue
            if _key(words) not in cache:
                made, seconds = ask([{"role": "user", "content": DESIGN_ASK % (words, about, item["narration"])}], DESIGN_SCHEMA)
                cache[_key(words)] = made
                took += seconds
            designs[words] = cache[_key(words)]
        out = {"id": item["id"], "narration": item["narration"], "answer": answer, "designs": designs}
        (folder / ("%s.json" % item["id"])).write_text(json.dumps(out, indent=1), encoding="utf-8")
        print("  %-22s %2d things designed  %5.1f s" % (item["id"], len(designs), took), flush=True)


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


def eye(folder, items):
    scores = {}
    for item in items:
        picture = folder / ("%s.png" % item["id"])
        if not picture.exists():
            continue
        image = base64.b64encode(picture.read_bytes()).decode()
        seen, _ = ask([{"role": "user", "content": SEE_ASK, "images": [image]}], SEE_SCHEMA, temperature=0.2)
        judged, _ = ask([{"role": "user", "content": SCORE_ASK % (seen.get("seen", ""), item["narration"]), "images": [image]}], SCORE_SCHEMA, temperature=0.2)
        score = max(0, min(10, int(judged.get("score", 0) or 0)))
        scores[item["id"]] = {"score": score, "seen": seen.get("seen", ""), "shows": judged.get("shows", ""), "missing": judged.get("missing", "")}
        print("  %-22s %2d  %s" % (item["id"], score, judged.get("missing", "")[:90]), flush=True)
    if scores:
        mean = sum(s["score"] for s in scores.values()) / len(scores)
        summary = {"label": folder.name, "when": time.strftime("%Y-%m-%d %H:%M"), "pictures": len(scores), "mean_score": round(mean, 2), "scores": scores}
        (folder / "summary.json").write_text(json.dumps(summary, indent=1), encoding="utf-8")
        with (OUT / "history.jsonl").open("a", encoding="utf-8") as f:
            f.write(json.dumps({k: summary[k] for k in ("label", "when", "pictures", "mean_score")}) + "\n")
        print("The AI eye: %.1f out of 10 over %d pictures" % (mean, len(scores)))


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
    ap.add_argument("step", choices=["design", "shoot", "eye", "sheet", "all"])
    ap.add_argument("--label", default="s1")
    ap.add_argument("--only", default="")
    ap.add_argument("--answers", default=str(ROOT / "reports" / "language_try" / "qwen3.5_9b_d15.json"))
    ap.add_argument("--seed-index", type=int, default=0)
    ap.add_argument("--behind", action="store_true", help="the window on a screen but behind (if a minimized one draws nothing)")
    args = ap.parse_args()
    only = [s for s in args.only.split(",") if s]
    folder = OUT / args.label
    folder.mkdir(parents=True, exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()
    items = narrations(only)
    if args.step in ("design", "all"):
        design(folder, items, json.loads(Path(args.answers).read_text(encoding="utf-8"))["answers"], args.seed_index)
    if args.step in ("shoot", "all"):
        shoot(folder, only, args.behind)
    if args.step in ("eye", "all"):
        eye(folder, items)
    if args.step in ("sheet", "all"):
        sheet(folder, items)


if __name__ == "__main__":
    main()
