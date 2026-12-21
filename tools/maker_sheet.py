"""The makers side by side (plan: "Whole from every side"): for each picture in reports/maker_try/pictures,
the picture, then each maker's shape seen from four sides (front, right, back, left, from a little
above), drawn shaded in its own colours, without a window (triangles far to near). For the eye: does
it hold up from every side, or only the side the picture showed?

    .venv-3d\\Scripts\\python tools/maker_sheet.py                       # triposr, trellis, hunyuan where made
    .venv-3d\\Scripts\\python tools/maker_sheet.py --makers triposr trellis --only on_foot
        -> reports/maker_try/sheet.png
"""

import argparse
import math
import pathlib

import numpy as np
import trimesh
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
TRY = ROOT / "reports" / "maker_try"
CELL = 240
SIDES = (("front", 0), ("right", 90), ("back", 180), ("left", 270))
LIGHT = np.array([0.4, 0.8, 0.45])


def shape_of(maker: str, name: str):
    path = TRY / "pictures" / (name + "_triposr.glb") if maker == "triposr" else TRY / maker / (name + ".glb")
    if not path.exists():
        return None
    mesh = trimesh.load(path, force="mesh", process=False)
    mesh.metadata["corner_colours"] = corner_colours(path, linear=maker != "triposr")  # TripoSR's are sRGB already (tools/made)
    return mesh


def corner_colours(path: pathlib.Path, linear: bool = True):
    """COLOR_0 read from the .glb itself (TRELLIS.2's painted corners): trimesh drops it beside a material."""
    import json
    import struct
    data = path.read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + size])
    blob = data[20 + size + 8:]
    try:
        acc = doc["accessors"][doc["meshes"][0]["primitives"][0]["attributes"]["COLOR_0"]]
    except (KeyError, IndexError):
        return None
    view = doc["bufferViews"][acc["bufferView"]]
    kind = {5126: ("<f4", 1.0), 5121: ("<u1", 255.0), 5123: ("<u2", 65535.0)}[acc["componentType"]]
    width = {"VEC3": 3, "VEC4": 4}[acc["type"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", 0) or np.dtype(kind[0]).itemsize * width
    raw = np.frombuffer(blob, dtype=np.uint8, count=stride * acc["count"], offset=start).reshape(acc["count"], stride)
    values = raw[:, :np.dtype(kind[0]).itemsize * width].copy().view(kind[0]).reshape(acc["count"], width)
    light = np.clip(values[:, :3].astype(float) / kind[1], 0.0, 1.0)
    if not linear:
        return light * 255.0
    return np.where(light <= 0.0031308, light * 12.92, 1.055 * light ** (1 / 2.4) - 0.055) * 255.0  # glTF's COLOR_0 is linear light


def colours(mesh) -> np.ndarray:
    """Each triangle's colour: its corners' (TripoSR, TRELLIS.2 painted), its texture's, or grey."""
    own = mesh.metadata.get("corner_colours")
    if own is not None and len(own) == len(mesh.vertices):
        return own[mesh.faces].mean(axis=1)
    try:
        if mesh.visual.kind == "texture":
            mesh = mesh.copy()
            mesh.visual = mesh.visual.to_color()
        corner = np.asarray(mesh.visual.vertex_colors)[:, :3].astype(float)
        if corner.size and np.ptp(corner) > 0:
            return corner[mesh.faces].mean(axis=1)
    except (AttributeError, ValueError, IndexError):
        pass
    return np.full((len(mesh.faces), 3), 170.0)


def draw(mesh, turn_deg: float, cell: Image.Image) -> None:
    v = mesh.vertices - mesh.bounds.mean(axis=0)
    a = math.radians(turn_deg)
    turn = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    tilt = math.radians(20)  # from a little above
    look = np.array([[1, 0, 0], [0, math.cos(tilt), -math.sin(tilt)], [0, math.sin(tilt), math.cos(tilt)]])
    p = v @ turn.T @ look.T
    size = max(np.ptp(p[:, 0]), np.ptp(p[:, 1])) or 1.0
    scale = (CELL - 30) / size
    tris = p[mesh.faces]
    normals = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    length = np.linalg.norm(normals, axis=1)
    normals = normals / np.where(length > 0, length, 1)[:, None]
    facing = normals[:, 2] > 0  # towards the eye (+z), whichever way the maker wound them
    shade = 0.35 + 0.65 * np.abs(normals @ (LIGHT / np.linalg.norm(LIGHT)))
    rgb = colours(mesh) * shade[:, None]
    order = np.argsort(tris[:, :, 2].mean(axis=1))  # far first
    pen = ImageDraw.Draw(cell)
    for k in order:
        if not facing[k] and mesh.is_winding_consistent:
            continue  # its back (a shape wound every which way is drawn whole, far to near)
        pts = [(CELL / 2 + x * scale, CELL / 2 - y * scale) for x, y, _ in tris[k]]
        c = tuple(int(min(255, n)) for n in rgb[k])
        pen.polygon(pts, fill=c, outline=c)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--makers", nargs="+", default=["triposr", "trellis", "hunyuan"])
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    names = [p.stem for p in sorted((TRY / "pictures").glob("*.png")) if not a.only or p.stem == a.only]
    makers = [m for m in a.makers if m == "triposr" or (TRY / m).exists()]
    sheet = Image.new("RGB", (CELL * (1 + 4 * len(makers)), CELL * len(names) + 20), "white")
    pen = ImageDraw.Draw(sheet)
    for i, m in enumerate(makers):
        for j, (side, _) in enumerate(SIDES):
            pen.text((CELL * (1 + 4 * i + j) + 5, 4), "%s %s" % (m, side), fill="black")
    for row, name in enumerate(names):
        y = 20 + row * CELL
        picture = Image.open(TRY / "pictures" / (name + ".png")).convert("RGB").resize((CELL, CELL))
        sheet.paste(picture, (0, y))
        for i, m in enumerate(makers):
            mesh = shape_of(m, name)
            for j, (side, turn) in enumerate(SIDES):
                cell = Image.new("RGB", (CELL, CELL), (235, 235, 235))
                if mesh is not None:
                    draw(mesh, turn, cell)
                    ImageDraw.Draw(cell).text((4, CELL - 14), "%d triangles" % len(mesh.faces), fill="black")
                else:
                    ImageDraw.Draw(cell).text((10, CELL / 2), "not made", fill="black")
                sheet.paste(cell, (CELL * (1 + 4 * i + j), y))
    out = TRY / ("sheet_%s.png" % a.only if a.only else "sheet.png")
    sheet.save(out)
    print(out)


if __name__ == "__main__":
    main()
