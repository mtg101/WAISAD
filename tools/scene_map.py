#!/usr/bin/env python3
"""The language's answers as maps seen from above, for judging a whole scene.

Each answer is drawn by the game's own drawer (tools/scene_map.gd, headless, no window: nothing is
rendered there) and its triangles drawn here, flat, from above: the ground's colours, the way,
scatter as specks, each thing as the block the game shows first, labelled with its words; a 10 m
bar, and where the traveller starts and ends. The judge (tests.md, "Whole scenes judged") sees the
map beside the narration, never the checks.

    python tools/scene_map.py --answers <json {id: answer}, or a language_try report> [--seed-index 0] --out <folder>

Writes <folder>/<id>.png and <folder>/words.json ({id: narration}).
"""
import argparse
import json
import pathlib
import subprocess

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIZE = 1000
# How much of the scene's ground is shown round the way: the drawer lays 160 m either side.
ROUND = 60.0


def godot() -> str:
    return (ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip()


def answers_from(path: pathlib.Path, seed_index: int) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    if "answers" in data and isinstance(data["answers"], dict):
        data = data["answers"]
    out = {}
    for k, v in data.items():
        one = v[seed_index] if isinstance(v, list) and len(v) > seed_index else v
        if isinstance(one, dict) and "error" not in one:
            out[k] = one
    return out


def turned(scene: dict) -> dict:
    """The scene turned so the traveller starts heading up the page, their right on its right."""
    way = scene["way"]
    import math
    h = math.atan2(way[1][1] - way[0][1], way[1][0] - way[0][0]) if len(way) > 1 else 0.0
    f, r = (math.cos(h), math.sin(h)), (-math.sin(h), math.cos(h))  # forward, and the right hand (+z when heading +x)

    def to(x, z):
        return (x * r[0] + z * r[1], -(x * f[0] + z * f[1]))
    tris = []
    for t in scene["tris"]:
        a, b, c = to(t[0], t[1]), to(t[2], t[3]), to(t[4], t[5])
        tris.append([a[0], a[1], b[0], b[1], c[0], c[1], t[6], t[7]])
    return {"tris": tris, "labels": [[*to(x, z), w] for x, z, w in scene["labels"]], "way": [list(to(x, z)) for x, z in way]}


def draw(scene: dict, answer: dict) -> Image.Image:
    scene = turned(scene)
    way = scene["way"]
    xs = [p[0] for p in way] or [0.0]
    zs = [p[1] for p in way] or [0.0]
    for x, z, _ in scene["labels"]:
        xs.append(x)
        zs.append(z)
    lo_x, hi_x, lo_z, hi_z = min(xs) - ROUND, max(xs) + ROUND, min(zs) - ROUND, max(zs) + ROUND
    span = max(hi_x - lo_x, hi_z - lo_z, 40.0)
    scale = SIZE / span
    cx, cz = (lo_x + hi_x) / 2, (lo_z + hi_z) / 2

    def at(x, z):
        return ((x - cx) * scale + SIZE / 2, (z - cz) * scale + SIZE / 2)

    img = Image.new("RGB", (SIZE, SIZE), "#202020")
    pen = ImageDraw.Draw(img)
    for layer in range(4):
        for t in scene["tris"]:
            if t[7] != layer:
                continue
            pts = [at(t[0], t[1]), at(t[2], t[3]), at(t[4], t[5])]
            if all(p[0] < 0 or p[0] > SIZE or p[1] < 0 or p[1] > SIZE for p in pts):
                continue
            if layer == 2:
                # A speck of scatter: at least a dot, so a scattering shows however small its pieces.
                mx, mz = sum(p[0] for p in pts) / 3, sum(p[1] for p in pts) / 3
                pen.ellipse([mx - 1.5, mz - 1.5, mx + 1.5, mz + 1.5], fill=t[6])
                continue
            pen.polygon(pts, fill=t[6], outline=t[6] if layer < 2 else "#000000")
    if len(way) > 1:
        pen.line([at(*p) for p in way], fill="#ffffff", width=1)
        sx, sz = at(*way[0])
        ex, ez = at(*way[-1])
        pen.ellipse([sx - 6, sz - 6, sx + 6, sz + 6], outline="#ffffff", width=2)
        pen.text((sx + 8, sz - 6), "start", fill="#ffffff")
        pen.ellipse([ex - 6, ez - 6, ex + 6, ez + 6], fill="#ffffff")
        pen.text((ex + 8, ez - 6), "end", fill="#ffffff")
    taken = []
    for x, z, words in scene["labels"]:
        px, pz = at(x, z)
        while any(abs(pz - q) < 12 and abs(px - r) < 200 for r, q in taken):
            pz += 12  # labels near one another stacked, not on top of each other
        taken.append((px, pz))
        pen.text((px + 1, pz + 1), words[:60], fill="#000000")
        pen.text((px, pz), words[:60], fill="#ffff80")
    bar = 10 * scale
    pen.rectangle([20, SIZE - 30, 20 + bar, SIZE - 24], fill="#ffffff")
    pen.text((24 + bar, SIZE - 34), "10 m", fill="#ffffff")
    pen.text((20, 12), "Seen from above. The traveller sets off up the page: their left is the page's left.", fill="#ffffff")
    key = ["dots: %s (%s per 100 m2, %s)" % (s.get("what", ""), s.get("per_100_m2", ""), g.get("where", ""))
           for g in answer.get("ground", []) if isinstance(g, dict) for s in g.get("scatter", []) if isinstance(s, dict)]
    key += ["ground %s: %s" % (g.get("where", ""), (g.get("surface") or {}).get("what", "")) for g in answer.get("ground", []) if isinstance(g, dict)]
    for i, line in enumerate(key[:8]):
        pen.text((20, 30 + 14 * i), line[:110], fill="#e8e8c0")
    return img


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--answers", required=True)
    ap.add_argument("--seed-index", type=int, default=0)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    out = pathlib.Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    answers = answers_from(pathlib.Path(a.answers), a.seed_index)
    flat = out / "answers.json"
    flat.write_text(json.dumps(answers), encoding="utf-8")
    tris = out / "tris.json"
    subprocess.run([godot(), "--headless", "--path", str(ROOT), "-s", "tools/scene_map.gd", "--",
                    "--answers=%s" % flat, "--out=%s" % tris], cwd=ROOT, check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    scenes = json.loads(tris.read_text(encoding="utf-8"))
    narr = {n["id"]: n["narration"] for n in json.loads((ROOT / "data" / "language_narrations.json").read_text(encoding="utf-8"))["narrations"]}
    for id_, scene in scenes.items():
        draw(scene, answers[id_]).save(out / ("%s.png" % id_))
    (out / "words.json").write_text(json.dumps({k: narr.get(k, "") for k in scenes}, indent=1, ensure_ascii=False), encoding="utf-8")
    tris.unlink()
    print("%d maps in %s" % (len(scenes), out))


if __name__ == "__main__":
    main()
