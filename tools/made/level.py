"""Stands a made shape on its base: TripoSR builds a shape as if its picture were taken from level,
so one painted looking down comes out tipped towards the camera, standing on a corner (13 made by
19 Dec: 4 to 67 degrees).

Of the poses the shape could rest in on flat ground (trimesh's stable poses, on its hull), the one
nearest how it stands now is the base it would fall onto; it's turned onto that, by the least turn,
so it keeps facing the way it faced. Geometry, not a judgement: the shape's own base, found and set
level (golden rule 4 untouched: the model still says what's made).

    level(mesh) -> degrees turned            # used by shape_server.make() on each shape
    python tools/made/level.py               # each kept shape's tilt (user://made/kept.json)
    python tools/made/level.py --sheet out.png [--first 12]   # side views, before and after
    python tools/made/level.py --apply       # each kept shape levelled in place (the first time:
                                             # the original kept in made/tipped/)
"""

import json
import math
import os
import sys

import numpy as np

KEPT = os.path.expandvars(r"%APPDATA%\Godot\app_userdata\WAISAD\made\kept.json")
## Poses further than this from how it stands aren't its base (a lighthouse lying on its side).
MOST_TURN = 75.0
## Turned only onto a broad base, and never losing much of its height: a tree on its thin trunk has
## no base (it would land on its trunk and crown, 0.27 to 0.39 of its footprint), and a leaning
## signpost would be laid on its side (a quarter of its height left). Measured 20 Dec against the eye
## on 14 made shapes: buildings, a bench and a market stall landed on 0.50 to 0.93 and kept 0.58 or more.
BROAD_BASE = 0.45
KEEPS_HEIGHT = 0.5


def nearest_pose(mesh):
    """The least turn (a 3x3 rotation) onto the nearest pose it could rest in, and its angle in degrees."""
    poses, _chances = mesh.compute_stable_poses()
    best, best_angle = np.eye(3), 180.0
    for pose in poses:
        # The ground's down (trimesh rests a pose on z 0, z up), in the shape's own frame as it stands now (y up).
        down = pose[:3, :3].T @ np.array([0.0, 0.0, -1.0])
        angle = math.degrees(math.acos(np.clip(-down[1], -1.0, 1.0)))
        if angle < best_angle:
            best, best_angle = _turn(down, np.array([0.0, -1.0, 0.0])), angle
    return best, best_angle


def tilt_of(mesh):
    """The least turn (a 3x3 rotation) onto the base it would fall onto, and its angle in degrees;
    none if that isn't a base (see BROAD_BASE)."""
    best, best_angle = nearest_pose(mesh)
    if best_angle > MOST_TURN or best_angle < 0.5:
        return np.eye(3), 0.0
    turned = mesh.vertices @ best.T
    if _base(turned) < BROAD_BASE or np.ptp(turned[:, 1]) < KEEPS_HEIGHT * np.ptp(mesh.vertices[:, 1]):
        return np.eye(3), 0.0
    return best, best_angle


def _base(v):
    """How much of its footprint (x by z) the shape's lowest 3% of its height covers."""
    low = v[v[:, 1] < v[:, 1].min() + 0.03 * np.ptp(v[:, 1])]
    whole = np.ptp(v[:, 0]) * np.ptp(v[:, 2])
    return float(np.ptp(low[:, 0]) * np.ptp(low[:, 2]) / whole) if whole > 0 else 0.0


def level(mesh) -> float:
    """Turns the mesh onto its base, in place, and stands it on y 0 again. Returns the degrees turned."""
    turn, angle = tilt_of(mesh)
    if angle > 0.5:
        move = np.eye(4)
        move[:3, :3] = turn
        mesh.apply_transform(move)
    return angle


def _turn(a, b):
    """The least rotation taking unit vector a onto unit vector b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(np.dot(a, b))
    if c < -0.9999:
        return np.diag([1.0, -1.0, -1.0])
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1.0 + c)


def _load(path):
    import trimesh
    loaded = trimesh.load(path, force="mesh")
    return loaded


def _sheet(paths, out):
    """Each shape seen from the side (z across, y up: tipped towards the camera shows), before and after."""
    from PIL import Image, ImageDraw
    cell = 220
    sheet = Image.new("RGB", (cell * 2, cell * len(paths)), "white")
    draw = ImageDraw.Draw(sheet)
    for row, (words, path) in enumerate(paths):
        mesh = _load(path)
        colours = mesh.visual.vertex_colors[:, :3] if hasattr(mesh.visual, "vertex_colors") else None
        for col in range(2):
            title = words[:30]
            if col == 1:
                title = "levelled %.0f deg" % level(mesh)
            v = mesh.vertices
            size = max(np.ptp(v[:, 2]), np.ptp(v[:, 1])) or 1.0
            scale = (cell - 40) / size
            x0, y0 = col * cell + cell / 2 - (v[:, 2].min() + v[:, 2].max()) / 2 * scale, row * cell + cell - 15
            order = np.argsort(v[:, 0])  # far side first
            for k in order[::3]:
                x, y = x0 + v[k, 2] * scale, y0 - (v[k, 1] - v[:, 1].min()) * scale
                c = tuple(int(n) for n in colours[k]) if colours is not None else (80, 80, 80)
                draw.rectangle([x, y, x + 1, y + 1], fill=c)
            draw.line([col * cell + 10, y0, col * cell + cell - 10, y0], fill="black")
            draw.text((col * cell + 5, row * cell + 3), title, fill="black")
    sheet.save(out)


def _apply(path):
    """Levels a kept shape in place, keeping the original in tipped/ (once: run again, it's left)."""
    import shutil
    tipped = os.path.join(os.path.dirname(path), "tipped", os.path.basename(path))
    if os.path.exists(tipped):
        return 0.0
    os.makedirs(os.path.dirname(tipped), exist_ok=True)
    shutil.copy2(path, tipped)
    mesh = _load(path)
    angle = level(mesh)
    if angle > 0.0:
        mesh.export(path)
    return angle


def main():
    kept = json.load(open(KEPT, encoding="utf-8"))
    paths = [(w, os.path.join(os.path.dirname(KEPT), os.path.basename(p))) for w, p in kept.items()]
    if "--sheet" in sys.argv:
        first = int(sys.argv[sys.argv.index("--first") + 1]) if "--first" in sys.argv else 12
        _sheet(paths[:first], sys.argv[sys.argv.index("--sheet") + 1])
        return
    angles = []
    for words, path in paths:
        if not os.path.exists(path):
            continue
        if "--apply" in sys.argv:
            angles.append(_apply(path))
            print("%5.1f  %s" % (angles[-1], words))
            continue
        _, angle = tilt_of(_load(path))
        angles.append(angle)
        print("%5.1f  %s" % (angle, words))
    angles.sort()
    print("%d shapes: median %.1f, most %.1f, over 10: %d" % (len(angles), angles[len(angles) // 2], angles[-1], sum(a > 10 for a in angles)))


if __name__ == "__main__":
    main()
