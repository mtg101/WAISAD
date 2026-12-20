"""Ground tiles try-out (plan: "ground with texture"): each ground's own words, as the storyteller said
them in playtests, painted by Klein as a texture seen straight down, then made to repeat without a seam
(the picture cross-faded with itself shifted by half). A sheet shows each painted, repeated 3 by 3 as
painted, and repeated 3 by 3 made seamless, with the time each took.

    .venv-3d/Scripts/python.exe tools/ground_try.py   (ComfyUI started with no window if it isn't running)

Out: reports/ground/<label>/ (the tiles, sheet.png, record.json)."""
import json
import sys
import time
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import made_try  # noqa: E402  (ComfyUI started and asked as the things' try-out does)
from made.tile import seamless  # noqa: E402  (the game's own, through the shape server)

ROOT = Path(__file__).resolve().parent.parent
# Grounds the storyteller named in the 18-20 Dec playtests (logs/run_*.jsonl, "surface" "what"): a sample to judge, not a list the game uses.
GROUNDS = ["grass", "forest floor", "dirt road", "stone floor", "muddy riverbank", "cornfields", "sand beach", "mossy stones and worn grass", "river water"]
# The asking: the ground's words in a frame that makes a texture, not a scene. The game's (scene_maker.gd TILE_ASK), word for word.
ASK = "A seamless tileable texture of %s, seen from directly above, filling the whole frame edge to edge. Flat, even daylight with no shadows, no horizon, no sky, no objects standing on it, no border, no text. Photographic, detailed."
SEED = 1


def repeat(tile: Image.Image, times: int = 3, size: int = 384) -> Image.Image:
    small = tile.resize((size // times, size // times))
    out = Image.new("RGB", (size, size))
    for y in range(times):
        for x in range(times):
            out.paste(small, (x * small.width, y * small.height))
    return out


def main() -> None:
    label = sys.argv[1] if len(sys.argv) > 1 else time.strftime("%Y-%m-%d_%H-%M")
    folder = ROOT / "reports" / "ground" / label
    folder.mkdir(parents=True, exist_ok=True)
    made_try.OUT.mkdir(parents=True, exist_ok=True)
    started = made_try.start_comfy()
    record = []
    try:
        for words in GROUNDS:
            path = folder / (made_try.slug(words) + ".png")
            seconds = made_try.paint(ASK % words, SEED, path)
            seamless(Image.open(path)).save(folder / (made_try.slug(words) + "_seamless.png"))
            record.append({"ground": words, "seconds": round(seconds, 1)})
            print("%-30s %5.1f s" % (words, seconds), flush=True)
    finally:
        if started is not None:
            started.terminate()
    (folder / "record.json").write_text(json.dumps({"ask": ASK, "seed": SEED, "tiles": record}, indent=1), encoding="utf-8", newline="")
    cell, pad, label_h = 384, 12, 28
    sheet = Image.new("RGB", (pad + 3 * (cell + pad), pad + len(record) * (cell + label_h + pad)), (24, 24, 28))
    draw = ImageDraw.Draw(sheet)
    for row, each in enumerate(record):
        tile = Image.open(folder / (made_try.slug(each["ground"]) + ".png")).convert("RGB")
        y = pad + row * (cell + label_h + pad)
        draw.text((pad, y + 6), "%s   (%.1f s)   painted | repeated as painted | repeated, made seamless" % (each["ground"], each["seconds"]), fill=(235, 235, 230))
        sheet.paste(tile.resize((cell, cell)), (pad, y + label_h))
        sheet.paste(repeat(tile), (pad + cell + pad, y + label_h))
        sheet.paste(repeat(seamless(tile)), (pad + 2 * (cell + pad), y + label_h))
    sheet.save(folder / "sheet.png")
    print("Sheet:", folder / "sheet.png")


if __name__ == "__main__":
    main()
