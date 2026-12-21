"""TRELLIS.2's shape, as ComfyUI saved it, put in the form TripoSR's take (the plan's "Whole from every side").

    finish(<ComfyUI's .glb>, <out .glb>) -> {"ok": true, "faces": n}

ComfyUI's PaintMesh colours a shape's corners in linear light, as glTF's COLOR_0 should be; TripoSR's
are written as painted (sRGB), and the game draws made shapes' corner colours as sRGB. trimesh drops
COLOR_0 from a mesh that also has a material, so the colours are read from the file itself.

TRELLIS.2 gives every thing its own front, at +z (the carriage's horse, the walker's face, a cottage's
door), whatever way the picture saw it; the game's made shapes face +x, so it's turned a quarter.
"""
import json
import struct

import numpy as np


def corner_colours(path: str, linear: bool = True):
    """The first mesh's COLOR_0 from a .glb, as 0-255 sRGB ([n, 3]); None if it has none."""
    data = open(path, "rb").read()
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


def finish(made: str, out: str) -> dict:
    import trimesh
    mesh = trimesh.load(made, force="mesh", process=False)
    own = corner_colours(made)
    if own is None or len(own) != len(mesh.vertices):
        return {"ok": False, "error": "no corner colours in %s" % made}
    whole = trimesh.Trimesh(vertices=mesh.vertices, faces=mesh.faces, vertex_normals=mesh.vertex_normals, process=False)
    whole.apply_transform(trimesh.transformations.rotation_matrix(np.pi / 2, [0, 1, 0]))  # its front, +z, to the game's +x
    whole.visual = trimesh.visual.ColorVisuals(whole, vertex_colors=np.column_stack([own, np.full(len(own), 255.0)]).astype(np.uint8))
    whole.export(out)
    return {"ok": True, "faces": len(whole.faces)}
