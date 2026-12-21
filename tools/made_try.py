#!/usr/bin/env python3
"""Things made from pictures (in the plan): the try-out, as scene_try.py is for designs.

For each thing in the test sentences' answers (a language_try run): the storyteller writes a
picture's prompt from the thing and the narration, a local image model paints it (FLUX.2 Klein 4B
in ComfyUI, started with no window), and later steps check it and make it 3D.

    python tools/made_try.py paint --label m1 [--only id,id] [--limit N]
        -> reports/made/<label>/<thing>.png and made.json (each thing's prompt, seconds)

ComfyUI's folder is in tools/comfyui_path.txt (this PC's own, not in git). Ollama must be running
with qwen3.5:9b.
"""
import argparse
import base64
import json
import os
import re
import subprocess
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "made"
OLLAMA = "http://127.0.0.1:11434"
COMFY = "http://127.0.0.1:8188"
MODEL = "qwen3.5:9b"
# KTBT's switches for ComfyUI beside Ollama on a 12 GB card (KTBT's portrait_maker.gd says why), with 3 GB
# kept spare and each model moved off the card once used, so Klein and its text encoder (4 bits: klein_api.json) take turns.
COMFY_SWITCHES = ["--disable-dynamic-vram", "--disable-pinned-memory", "--reserve-vram", "3.0", "--cache-lru", "150", "--disable-smart-memory"]

PROMPT_ASK = """A game builds a 3D world from what a player narrates. Each thing in it is made by painting a picture of it with an image model, then turning the picture into a 3D model. Write the image model's prompt for this one thing.

The thing: %s
%s
It's in this scene: "%s"

The picture must show the whole thing on its own, nothing cut off, seen at eye level from its front three-quarters, facing half-way between the viewer and the viewer's left, so its front and its left side both show (the camera level with the thing's middle, not looking down on it), in soft even light, on a flat background of one bright colour that's nowhere on the thing, so it can be cut out cleanly (name the colour): no ground under it, no shadow, no other things, no text. Say plainly what it looks like as it is in this scene: its shape and parts, what it's made of, its colours. One short paragraph, in "prompt"."""
CHECK_ASK = """This picture was painted to be turned into a 3D model of: %s
(in this scene: "%s")

Look at it. Does it show that thing, the whole of it with nothing cut off, on its own on a plain background, so a 3D model could be made from it? Say what you see first, in "sees", then "usable": true or false, and if false, "why" in a few words."""
CHECK_SCHEMA = {"type": "object", "properties": {"sees": {"type": "string"}, "usable": {"type": "boolean"}, "why": {"type": "string"}},
                "required": ["sees", "usable", "why"]}
PROMPT_SCHEMA = {"type": "object", "properties": {"prompt": {"type": "string"}}, "required": ["prompt"]}


def slug(words: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", words.lower()).strip("_")[:60] or "thing"


def post(url: str, body: dict, timeout: float = 300) -> dict:
    req = urllib.request.Request(url, json.dumps(body).encode("utf-8"), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read())


def get(url: str, timeout: float = 30):
    with urllib.request.urlopen(url, timeout=timeout) as r:
        return r.read()


def write_prompt(words: str, about: str, narration: str) -> str:
    reply = post(OLLAMA + "/api/chat", {"model": MODEL, "stream": False, "think": False, "format": PROMPT_SCHEMA,
                                        "options": {"temperature": 0.7, "seed": 1},
                                        "messages": [{"role": "user", "content": PROMPT_ASK % (words, about, narration)}]})
    return json.loads(reply["message"]["content"])["prompt"]


def check(picture: Path, words: str, narration: str) -> dict:
    """The storyteller looks at a picture: does it show the thing, whole, on a plain background?"""
    image = base64.b64encode(picture.read_bytes()).decode("ascii")
    reply = post(OLLAMA + "/api/chat", {"model": MODEL, "stream": False, "think": False, "format": CHECK_SCHEMA,
                                        "options": {"temperature": 0, "seed": 1},
                                        "messages": [{"role": "user", "content": CHECK_ASK % (words, narration), "images": [image]}]})
    return json.loads(reply["message"]["content"])


def comfy_up() -> bool:
    try:
        get(COMFY + "/system_stats", 3)
        return True
    except OSError:
        return False


def start_comfy():
    """ComfyUI with no window (KTBT's switches), if it isn't already answering: the process this started, or None."""
    if comfy_up():
        return None
    folder = Path((ROOT / "tools" / "comfyui_path.txt").read_text(encoding="utf-8").strip())
    python = folder / "python_embeded" / "python.exe"
    env = dict(os.environ, OMP_NUM_THREADS="4", MKL_NUM_THREADS="4")
    log = open(OUT / "comfyui.log", "a", encoding="utf-8")
    started = subprocess.Popen([str(python), "-s", "ComfyUI/main.py", "--windows-standalone-build", "--disable-auto-launch"] + COMFY_SWITCHES,
                     cwd=folder, env=env, stdout=log, stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
    for _ in range(120):
        time.sleep(1)
        if comfy_up():
            return started
    raise RuntimeError("ComfyUI didn't answer in 120 s (reports/made/comfyui.log)")


def paint(prompt: str, seed: int, path: Path) -> float:
    flow = json.loads((ROOT / "tools" / "made" / "klein_api.json").read_text(encoding="utf-8"))
    flow["76"]["inputs"]["value"] = prompt
    flow["77:86"]["inputs"]["noise_seed"] = seed
    flow["78"]["inputs"]["filename_prefix"] = "waisad_made"
    started = time.time()
    pid = post(COMFY + "/prompt", {"prompt": flow})["prompt_id"]
    while True:
        time.sleep(0.5)
        hist = json.loads(get(COMFY + "/history/" + pid))
        if pid in hist:
            break
        if time.time() - started > 600:
            raise RuntimeError("no picture in 600 s")
    image = hist[pid]["outputs"]["78"]["images"][0]
    path.write_bytes(get(COMFY + "/view?filename=%s&subfolder=%s&type=%s" % (image["filename"], image["subfolder"], image["type"])))
    return time.time() - started


def scenes(folder: Path, designs: Path, record: dict) -> None:
    """The design round's scenes again, each thing with a made shape (a .glb beside its picture) drawn
    from that instead of its design: into <folder>/scenes, for tools/scene_shots.gd."""
    out = folder / "scenes"
    out.mkdir(exist_ok=True)
    made = {v["words"]: (folder / (k + ".glb")).resolve() for k, v in record.items() if (folder / (k + ".glb")).exists()}
    count = 0
    for path in sorted(designs.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        if "answer" not in data:
            continue
        mine = [w for w in data.get("designs", {}) if w in made]
        if not mine:
            continue
        for words in mine:
            data["designs"][words] = dict(data["designs"][words], made=str(made[words]).replace("\\", "/"))
        (out / path.name).write_text(json.dumps(data, indent=1), encoding="utf-8")
        count += 1
        print("%s: %s" % (path.stem, ", ".join(mine)))
    print("%d scenes in %s" % (count, out))


def things(answers: dict, items: list, index: int) -> list:
    """Each different thing in the answers: (words, what's said of it, the narration, the sentence's id)."""
    seen, out = set(), []
    for item in items:
        runs = answers.get(item["id"], [])
        if not runs:
            continue
        answer = runs[min(index, len(runs) - 1)]
        for thing in answer.get("things", []):
            words = str(thing.get("what", "")).strip()
            if words and slug(words) not in seen:
                seen.add(slug(words))
                size = thing.get("size_m", [])
                about = "One is about %s m (width, depth, height); its main colour is %s." % (size, thing.get("colour", ""))  # the game's words (SceneDrawer.wanted_designs)
                out.append((words, about, item["narration"], item["id"]))
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=["paint", "check", "scenes"])
    ap.add_argument("--designs", default="", help="scenes: the design round whose scenes get the made shapes (reports/scenes/<label>)")
    ap.add_argument("--label", default="m1")
    ap.add_argument("--only", default="")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--answers", default=str(ROOT / "reports" / "language_try" / "qwen3.5_9b_d19.json"))
    ap.add_argument("--seed-index", type=int, default=0)
    a = ap.parse_args()
    folder = OUT / a.label
    folder.mkdir(parents=True, exist_ok=True)
    items = json.loads((ROOT / "data" / "language_narrations.json").read_text(encoding="utf-8"))["narrations"]
    if a.only:
        items = [it for it in items if it["id"] in a.only.split(",")]
    answers = json.loads(Path(a.answers).read_text(encoding="utf-8"))["answers"]
    wanted = things(answers, items, a.seed_index)
    if a.limit:
        wanted = wanted[:a.limit]
    record_path = folder / "made.json"
    record = json.loads(record_path.read_text(encoding="utf-8")) if record_path.exists() else {}
    if a.step == "check":
        for key, made in record.items():
            if "check" in made or not (folder / (key + ".png")).exists():
                continue
            t0 = time.time()
            made["check"] = check(folder / (key + ".png"), made["words"], next(it["narration"] for it in items if it["id"] == made["sentence"]))
            made["check_s"] = round(time.time() - t0, 1)
            record_path.write_text(json.dumps(record, indent=1), encoding="utf-8")
            print("%-50s %s %s" % (made["words"][:50], "usable" if made["check"].get("usable") else "NOT: " + str(made["check"].get("why", "")), made["check_s"]), flush=True)
        return
    if a.step == "scenes":
        if not a.designs:
            raise SystemExit("scenes needs --designs <a design round's label>")
        scenes(folder, OUT.parent / "scenes" / a.designs, record)
        return
    started = start_comfy()
    try:
        paint_all(wanted, folder, record, record_path)
    finally:
        if started:
            started.kill()  # Klein off the card again


def paint_all(wanted: list, folder: Path, record: dict, record_path: Path) -> None:
    for words, about, narration, sid in wanted:
        key = slug(words)
        if key in record and (folder / (key + ".png")).exists():
            continue
        t0 = time.time()
        prompt = write_prompt(words, about, narration)
        prompt_s = time.time() - t0
        paint_s = paint(prompt, 1, folder / (key + ".png"))
        record[key] = {"words": words, "sentence": sid, "prompt": prompt, "prompt_s": round(prompt_s, 1), "paint_s": round(paint_s, 1)}
        record_path.write_text(json.dumps(record, indent=1), encoding="utf-8")
        print("%-50s prompt %4.1fs  picture %5.1fs" % (words[:50], prompt_s, paint_s), flush=True)


if __name__ == "__main__":
    main()
