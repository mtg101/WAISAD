"""On the ground, try-out (plan: "On the ground"): is a picture asked for at eye level shaped less
tipped than one "seen from a little above"? Each thing's picture prompt is asked of the storyteller
both ways (the game's PROMPT_ASK, read from scene_maker.gd, at eye level since 20 Dec, and the
same with the old view, "a little above"),
painted as the game paints (2 steps, 384 px, seed 1), shaped by the shape server without levelling,
and its tilt measured (tools/made/level.py: the turn onto the nearest pose it could rest in).

    .venv-3d/Scripts/python.exe tools/eye_level_try.py   (ComfyUI and the shape server started with no window)

Out: reports/eye_level/<time>/ (prompts, pictures, shapes, record.json, sheet.png)."""
import json
import re
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent / "made"))
import made_try  # noqa: E402  (ComfyUI started and asked as the things' try-out does)
import rough_try  # noqa: E402  (painting as the game paints)
import level  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OLD_VIEW = "seen from a little above and to one side"
NEW_VIEW = "seen at eye level from a little to one side (the camera level with the thing's middle, not looking down on it)"
THINGS = ["stone inn with a chimney", "red barn", "castle", "wooden bench", "market stall in a square", "small town building", "chapel", "carts"]


def the_ask() -> str:
    source = (ROOT / "scripts" / "scene" / "scene_maker.gd").read_text(encoding="utf-8")
    return re.search(r'const PROMPT_ASK := """(.*?)"""', source, re.S).group(1)


def prompt_for(ask: str, words: str) -> str:
    content = ask % (words, "", "We ride on past the %s." % words)
    body = {"model": "waisad-storyteller", "stream": False, "think": False, "options": {"temperature": 0.7, "seed": 1},
            "format": {"type": "object", "properties": {"prompt": {"type": "string"}}, "required": ["prompt"]},
            "messages": [{"role": "user", "content": content}]}
    request = urllib.request.Request("http://127.0.0.1:11434/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    return json.loads(json.loads(urllib.request.urlopen(request, timeout=120).read())["message"]["content"])["prompt"]


def main() -> None:
    ask = the_ask()
    assert NEW_VIEW in ask, "the game's ask no longer says '%s'" % NEW_VIEW
    asks = {"above": ask.replace(NEW_VIEW, OLD_VIEW), "eye level": ask}  # the game's since 20 Dec, against the old
    folder = ROOT / "reports" / "eye_level" / time.strftime("%Y-%m-%d_%H-%M")
    folder.mkdir(parents=True, exist_ok=True)
    made_try.OUT.mkdir(parents=True, exist_ok=True)
    comfy = made_try.start_comfy()
    shaper = None
    if not rough_try.shape_up():
        shaper = subprocess.Popen([str(ROOT / ".venv-3d" / "Scripts" / "python.exe"), str(ROOT / "tools" / "made" / "shape_server.py"), "--card", "--half"],
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, creationflags=subprocess.CREATE_NO_WINDOW)
        for _ in range(120):
            time.sleep(1)
            if rough_try.shape_up():
                break
    record = []
    try:
        for words in THINGS:
            for label, each in asks.items():
                stem = "%s_%s" % (made_try.slug(words), label.replace(" ", "_"))
                prompt = prompt_for(each, words)
                png, glb = folder / (stem + ".png"), folder / (stem + ".glb")
                rough_try.paint(prompt, 2, 384, png)
                made_try.post(rough_try.SHAPES + "/shape", {"picture": str(png), "out": str(glb), "level": False})
                mesh = level._load(str(glb))
                raw = level.nearest_pose(mesh)[1]
                fixed = level.tilt_of(mesh)[1]
                record.append({"what": words, "ask": label, "prompt": prompt, "tilt": round(raw, 1), "levelled": round(fixed, 1)})
                print("%-26s %-9s tilt %5.1f  levelled %5.1f" % (words[:26], label, raw, fixed), flush=True)
    finally:
        for started in (comfy, shaper):
            if started is not None:
                started.terminate()
    (folder / "record.json").write_text(json.dumps(record, indent=1), encoding="utf-8", newline="")
    for label in asks:
        tilts = sorted(r["tilt"] for r in record if r["ask"] == label)
        print("%-9s median tilt %.1f, most %.1f, over 10: %d of %d" % (label, tilts[len(tilts) // 2], tilts[-1], sum(t > 10 for t in tilts), len(tilts)))
    cell, label_h = 260, 22
    sheet = Image.new("RGB", (cell * 2, len(THINGS) * (cell + label_h)), (24, 24, 28))
    draw = ImageDraw.Draw(sheet)
    for r, words in enumerate(THINGS):
        for c, label in enumerate(asks):
            row = next(x for x in record if x["what"] == words and x["ask"] == label)
            x, y = c * cell, r * (cell + label_h)
            draw.text((x + 4, y + 4), "%s, %s: tilt %.0f" % (words[:20], label, row["tilt"]), fill=(235, 235, 230))
            sheet.paste(Image.open(folder / ("%s_%s.png" % (made_try.slug(words), label.replace(" ", "_")))).convert("RGB").resize((cell, cell)), (x, y + label_h))
    sheet.save(folder / "sheet.png")
    print("Sheet:", folder / "sheet.png")


if __name__ == "__main__":
    main()
