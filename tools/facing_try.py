#!/usr/bin/env python3
"""Which way things face in their pictures (the plan's "The ride faces the way it goes").

TripoSR's shape faces whichever way its picture showed the thing, so the picture's view must be one
known view for the shape to be turned to face the way it goes. For each of a few rides and things,
the storyteller writes the picture's prompt with the game's asking (scene_maker.gd's PROMPT_ASK, its
view sentence swapped for the view being tried), Klein paints it (two seeds), and a vision model says
which way its front faces. Scored: how many face the way that view asks.

    python tools/facing_try.py --view three_quarter # the game's asking: its front three-quarters towards the viewer's left
    python tools/facing_try.py --view side          # the asking before 21 Dec, "from a little to one side"
        -> reports/facing/<view>/: the pictures, facing.json, sheet.png (each with what the judge said)

ComfyUI is started with no window if it isn't running; Ollama must have the storyteller and qwen3.5:9b.
"""
import argparse
import base64
import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import made_try  # noqa: E402  (its ComfyUI, Klein and Ollama helpers)

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "facing"
STORYTELLER = "waisad-storyteller"
JUDGE = "qwen3.5:9b"
# The game's view sentence (scene_maker.gd's PROMPT_ASK, since 21 Dec), and the one it replaced.
NOW = "seen at eye level from its front three-quarters, facing half-way between the viewer and the viewer's left, so its front and its left side both show"
VIEWS = {
    "three_quarter": (NOW, "three-quarters towards the viewer's left"),
    "side": ("seen at eye level from a little to one side", None),
}
# A few rides and things, each with a scene of its own (written for this, not from the test narrations).
THINGS = [
    ("in a horse-drawn carriage", "We roll on in a horse-drawn carriage between hedges."),
    ("on foot", "I walk on alone, a stick in my hand."),
    ("in a rowing boat", "We row out across the still lake."),
    ("on horseback", "I ride on through the beech wood."),
    ("aboard a narrow barge", "We drift down the canal aboard a narrow barge."),
    ("in an ox cart", "The ox cart creaks along the dusty track."),
    ("on a mule", "I ride up the mountain path on a mule."),
    ("a stone cottage", "We pass a stone cottage with smoke rising from it."),
    ("a market stall", "A market stall stands by the square, heaped with apples."),
    ("a wooden wagon", "A wooden wagon waits by the barn."),
]
FACINGS = ["towards the viewer", "three-quarters towards the viewer's left", "towards the viewer's left", "three-quarters away to the viewer's left",
           "away from the viewer", "three-quarters away to the viewer's right", "towards the viewer's right", "three-quarters towards the viewer's right", "no clear front"]
JUDGE_ASK = """Look at this picture of %s. Which way does its front face (where a person's or an animal's face looks, a vehicle's front where it goes, a building's front door)? Say it from where we, the viewer, stand: the viewer's left is the left of the picture."""
JUDGE_SCHEMA = {"type": "object", "properties": {"faces": {"type": "string", "enum": FACINGS}}, "required": ["faces"]}


def game_ask() -> str:
    """The game's own asking, word for word, from scene_maker.gd."""
    source = (ROOT / "scripts" / "scene" / "scene_maker.gd").read_text(encoding="utf-8")
    return re.search(r'const PROMPT_ASK := """(.*?)"""', source, re.S).group(1)


def judge(picture: Path, words: str) -> str:
    image = base64.b64encode(picture.read_bytes()).decode("ascii")
    reply = made_try.post(made_try.OLLAMA + "/api/chat", {"model": JUDGE, "stream": False, "think": False, "format": JUDGE_SCHEMA,
                                                          "options": {"temperature": 0, "seed": 1}, "keep_alive": "5m",
                                                          "messages": [{"role": "user", "content": JUDGE_ASK % words, "images": [image]}]})
    return json.loads(reply["message"]["content"])["faces"]


def sheet(rows: list, folder: Path, asked: str) -> None:
    cell = 256
    out = Image.new("RGB", (cell * 2, (cell + 34) * len(rows) // 2 + 30), "white")
    pen = ImageDraw.Draw(out)
    pen.text((6, 8), "asked: %s" % (asked or "(no one view)"), fill="black")
    for i, row in enumerate(rows):
        x, y = (i % 2) * cell, 30 + (i // 2) * (cell + 34)
        out.paste(Image.open(folder / row["picture"]).convert("RGB").resize((cell, cell)), (x, y))
        pen.text((x + 4, y + cell + 2), row["what"][:40], fill="black")
        pen.text((x + 4, y + cell + 16), row["faces"], fill="darkgreen" if row["faces"] == asked else "firebrick")
    out.save(folder / "sheet.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--view", choices=sorted(VIEWS), required=True)
    ap.add_argument("--seeds", type=int, default=2)
    a = ap.parse_args()
    view, asked = VIEWS[a.view]
    ask = game_ask()
    assert NOW in ask, "the game's view sentence has changed: update facing_try.py's NOW"
    ask = ask.replace(NOW, view)
    folder = OUT / a.view
    folder.mkdir(parents=True, exist_ok=True)
    made_try.OUT.mkdir(parents=True, exist_ok=True)
    prompts = []
    for words, scene in THINGS:
        reply = made_try.post(made_try.OLLAMA + "/api/chat", {"model": STORYTELLER, "stream": False, "think": False, "format": made_try.PROMPT_SCHEMA,
                                                              "options": {"temperature": 0.7, "seed": 1},
                                                              "messages": [{"role": "user", "content": ask % (words, "", scene)}]})
        prompts.append((words, json.loads(reply["message"]["content"])["prompt"]))
        print("prompt:", words, "|", prompts[-1][1][:160], flush=True)
    made_try.post(made_try.OLLAMA + "/api/generate", {"model": STORYTELLER, "keep_alive": 0})
    started = made_try.start_comfy()
    rows = []
    try:
        for words, prompt in prompts:
            for seed in range(1, a.seeds + 1):
                name = "%s_%d.png" % (made_try.slug(words), seed)
                made_try.paint(prompt, seed, folder / name)
                rows.append({"what": words, "seed": seed, "prompt": prompt, "picture": name})
    finally:
        if started is not None:
            started.kill()
    for row in rows:
        row["faces"] = judge(folder / row["picture"], row["what"])
        print("%-28s seed %d: %s" % (row["what"], row["seed"], row["faces"]), flush=True)
    made_try.post(made_try.OLLAMA + "/api/generate", {"model": JUDGE, "keep_alive": 0})
    right = sum(1 for row in rows if row["faces"] == asked)
    (folder / "facing.json").write_text(json.dumps({"view": view, "asked": asked, "right": right, "of": len(rows), "rows": rows}, indent=1), encoding="utf-8")
    sheet(rows, folder, asked)
    counts = {}
    for row in rows:
        counts[row["faces"]] = counts.get(row["faces"], 0) + 1
    print("%s: %d of %d face the asked way; all: %s" % (a.view, right, len(rows), counts))


if __name__ == "__main__":
    main()
