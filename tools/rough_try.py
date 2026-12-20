"""Rough first pass try-out (plan: "passed things made in time"): the picture prompts the storyteller wrote in a
playtest, each painted as the game paints now (4 steps, 512 px) and rougher (fewer steps, smaller), then shaped
by the game's shape server at its grid (128) and coarser (64); the time each takes, and a sheet of the pictures
and the shapes' cut-outs side by side.

    .venv-3d/Scripts/python.exe tools/rough_try.py [playtest log]   (ComfyUI and the shape server started with no window)

Out: reports/rough/<time>/ (pictures, shapes, record.json, sheet.png)."""
import json
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import made_try  # noqa: E402  (ComfyUI started and asked as the things' try-out does)

ROOT = Path(__file__).resolve().parent.parent
SHAPES = "http://127.0.0.1:8199"
# (label, steps, size): the game's now, then rougher.
PASSES = [("proper", 4, 512), ("rough", 2, 384), ("roughest", 1, 256)]
GRIDS = [128, 64]
MOST = 6


def prompts(log: Path) -> list:
    out = []
    for line in log.read_text(encoding="utf-8").splitlines():
        e = json.loads(line)
        if e.get("event") == "picture_prompt" and e.get("prompt") and e["what"] not in [w for w, _ in out]:
            out.append((e["what"], e["prompt"]))
    return out[:MOST]


def paint(prompt: str, steps: int, size: int, path: Path) -> float:
    flow = json.loads((ROOT / "tools" / "made" / "klein_api.json").read_text(encoding="utf-8"))
    flow["76"]["inputs"]["value"] = prompt
    flow["77:86"]["inputs"]["noise_seed"] = 1
    flow["77:93"]["inputs"]["steps"] = steps
    flow["77:84"]["inputs"]["value"] = size
    flow["77:85"]["inputs"]["value"] = size
    flow["78"]["inputs"]["filename_prefix"] = "waisad_rough"
    started = time.time()
    pid = made_try.post(made_try.COMFY + "/prompt", {"prompt": flow})["prompt_id"]
    while True:
        time.sleep(0.25)
        hist = json.loads(made_try.get(made_try.COMFY + "/history/" + pid))
        if pid in hist:
            break
    image = hist[pid]["outputs"]["78"]["images"][0]
    path.write_bytes(made_try.get(made_try.COMFY + "/view?filename=%s&subfolder=%s&type=%s" % (image["filename"], image["subfolder"], image["type"])))
    return time.time() - started


def shape_up() -> bool:
    try:
        made_try.get(SHAPES + "/ready", 3)
        return True
    except OSError:
        return False


def main() -> None:
    log = Path(sys.argv[1]) if len(sys.argv) > 1 else sorted((ROOT / "logs").glob("run_*.jsonl"))[-1]
    wanted = prompts(log)
    folder = ROOT / "reports" / "rough" / time.strftime("%Y-%m-%d_%H-%M")
    folder.mkdir(parents=True, exist_ok=True)
    made_try.OUT.mkdir(parents=True, exist_ok=True)
    comfy = made_try.start_comfy()
    shaper = None
    if not shape_up():
        shaper = subprocess.Popen([str(ROOT / ".venv-3d" / "Scripts" / "python.exe"), str(ROOT / "tools" / "made" / "shape_server.py"), "--card", "--half"],
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, creationflags=subprocess.CREATE_NO_WINDOW)
        for _ in range(120):
            time.sleep(1)
            if shape_up():
                break
    record = []
    try:
        for words, prompt in wanted:
            row = {"what": words, "passes": []}
            for label, steps, size in PASSES:
                png = folder / ("%s_%s.png" % (made_try.slug(words), label))
                seconds = paint(prompt, steps, size, png)
                shaped = {}
                for grid in GRIDS:
                    glb = folder / ("%s_%s_%d.glb" % (made_try.slug(words), label, grid))
                    reply = made_try.post(SHAPES + "/shape", {"picture": str(png), "out": str(glb), "resolution": grid})
                    shaped[grid] = reply.get("seconds")
                row["passes"].append({"pass": label, "paint_s": round(seconds, 1), "shape_s": shaped})
                print("%-34s %-9s paint %5.1f s  shape %s" % (words[:34], label, seconds, shaped), flush=True)
            record.append(row)
    finally:
        for started in (comfy, shaper):
            if started is not None:
                started.terminate()
    (folder / "record.json").write_text(json.dumps(record, indent=1), encoding="utf-8", newline="")
    cell, pad, label_h = 300, 10, 26
    sheet = Image.new("RGB", (pad + len(PASSES) * (cell + pad), pad + len(record) * (cell + label_h + pad)), (24, 24, 28))
    draw = ImageDraw.Draw(sheet)
    for r, row in enumerate(record):
        y = pad + r * (cell + label_h + pad)
        for c, each in enumerate(row["passes"]):
            x = pad + c * (cell + pad)
            draw.text((x, y + 6), "%s  %s  %.1f s + %s s" % (row["what"][:22], each["pass"], each["paint_s"], each["shape_s"].get(128)), fill=(235, 235, 230))
            sheet.paste(Image.open(folder / ("%s_%s.png" % (made_try.slug(row["what"]), each["pass"]))).convert("RGB").resize((cell, cell)), (x, y + label_h))
    sheet.save(folder / "sheet.png")
    print("Sheet:", folder / "sheet.png")


if __name__ == "__main__":
    main()
