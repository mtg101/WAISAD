"""The game's shape-maker (the plan's "Things made from pictures"): TripoSR kept loaded, turning pictures into shapes on request.

    .venv-3d/Scripts/python tools/made/shape_server.py [--port 8199] [--card]

POST /shape {"picture": <png path>, "out": <glb path>, "turn_deg": d} -> {"ok": true, "seconds": s, "faces": n}: turned d degrees about its up
POST /tile {"picture": <png path>, "out": <png path>} -> {"ok": true}: a painted ground made to repeat (tile.py)
POST /rest {} -> {"ok": true, "card_mb": n}: off the card till the next shape (TRELLIS.2's turn)
POST /whole {"made": <ComfyUI's TRELLIS.2 glb>, "out": <glb path>} -> {"ok": true, "faces": n}: in TripoSR's form (whole.py)
GET /ready -> {"ok": true}

The game runs it with --card --half: on the graphics card at half precision, about 0.6 s a shape and 1.9 GB, its
working memory handed back after each. Without --card, on the processor (4 threads, below-normal priority, about
13 s a thing). One shape at a time. The game
starts it with no window and stops it when it quits.
"""
import argparse
import contextlib
import json
import os
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shape  # noqa: E402  (this folder's shape.py: TripoSR and its stand-ins)
from level import level  # noqa: E402  (this folder's level.py: a shape stood on its base)
import tile  # noqa: E402  (ground tiles made to repeat)
import whole  # noqa: E402  (TRELLIS.2's shapes in TripoSR's form)

import numpy as np  # noqa: E402
import torch  # noqa: E402

MAKER = {}


def load(card: bool, half: bool = False, threads: int = 4) -> None:
    if not card:
        torch.set_num_threads(threads)
        if os.name == "nt":
            import ctypes
            ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(), 0x4000)  # below normal
    shape._stand_in_marching_cubes()
    import rembg
    from tsr.system import TSR
    device = "cuda:0" if card and torch.cuda.is_available() else "cpu"
    model = TSR.from_pretrained("stabilityai/TripoSR", config_name="config.yaml", weight_name="model.ckpt")
    model.renderer.set_chunk_size(8192)
    model.to(device)
    if half and device != "cpu":
        model.half()  # half the card: about 1.1 GB, not 2.1
    MAKER.update(model=model, device=device, half=half and device != "cpu", session=rembg.new_session())


def cut_out(picture):
    """The thing cut out of a bright background by its colour, read from the picture's edges, with soft edges and the
    background's tint taken off them: about 0.1 s. The background may be shaded (darker at the bottom, say): its colour
    is fitted as a smooth change across the picture. None if the edges don't fit one bright colour smoothly shaded
    (a white picture, a busy one): then the cut-out model does it (about 19 s on the processor)."""
    from PIL import Image
    rgb = np.asarray(picture.convert("RGB")).astype(np.float32)
    h, w = rgb.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    border = np.zeros((h, w), bool)
    border[:8], border[-8:], border[:, :8], border[:, -8:] = True, True, True, True

    def terms(x, y):
        x, y = x / w - 0.5, y / h - 0.5
        return np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], axis=-1)

    a, b, edge = terms(xs[border], ys[border]), None, rgb[border]
    use = np.ones(len(edge), bool)
    for _ in range(2):  # fitted, then fitted again without what's far off it (the thing, where it reaches an edge)
        b = np.linalg.lstsq(a[use], edge[use], rcond=None)[0]
        off = np.linalg.norm(edge - a @ b, axis=1)
        use = off < 40
    if use.mean() < 0.8 or np.percentile(off[use], 90) > 25:
        return None
    bg = terms(xs.astype(np.float32), ys.astype(np.float32)) @ b
    mean = bg.reshape(-1, 3).mean(axis=0)
    if mean.max() - mean.min() < 60:
        return None
    far = np.linalg.norm(rgb - bg, axis=2)
    alpha = np.clip((far - CUT_NEAR) / (CUT_FAR - CUT_NEAR), 0.0, 1.0)
    # A shadow on the background is its colour, darker: as bright as SHADE_DARKEST or more, and near its line.
    size = np.maximum(np.linalg.norm(bg, axis=2), 1.0)
    unit = bg / size[:, :, None]
    along = (rgb * unit).sum(axis=2)
    off_line = np.linalg.norm(rgb - along[:, :, None] * unit, axis=2)
    shadow = np.where(along / size >= SHADE_DARKEST, np.clip((off_line - SHADE_NEAR) / (SHADE_FAR - SHADE_NEAR), 0.0, 1.0), 1.0)
    alpha = np.minimum(alpha, shadow)
    keep = np.maximum(alpha, 1e-3)[:, :, None]
    colour = np.clip((rgb - (1.0 - keep) * bg) / keep, 0, 255)
    return Image.fromarray(np.dstack([colour, alpha * 255.0]).astype(np.uint8), "RGBA")


# How far from the background's colour (0-441) a pixel starts to be the thing, and is all the thing.
CUT_NEAR = 40.0
CUT_FAR = 110.0
# A shadow: at least this bright against the background (a dark trunk is darker), and this far off its colour's line.
SHADE_DARKEST = 0.4
SHADE_NEAR = 15.0
SHADE_FAR = 40.0


def rest() -> dict:
    """Off the card while TRELLIS.2 makes a thing whole (one thing's made at a time): TripoSR's weights
    wait in ordinary memory, idle, and go back on the card for the next shape (a fraction of a second)."""
    if MAKER["device"] != "cpu" and not MAKER.get("resting"):
        MAKER["model"].to("cpu")
        torch.cuda.empty_cache()
        MAKER["resting"] = True
    return {"ok": True, "card_mb": round(torch.cuda.memory_reserved() / 2**20) if MAKER["device"] != "cpu" else 0}


def make(picture: str, out: str, resolution: int = 128, levelling: bool = True, turn_deg: float = 0.0) -> dict:
    import trimesh
    if MAKER.pop("resting", False):
        MAKER["model"].to(MAKER["device"])
    from PIL import Image
    from tsr.utils import remove_background, resize_foreground
    t0 = time.time()
    painted = Image.open(picture)
    cut = cut_out(painted)
    image = resize_foreground(cut if cut is not None else remove_background(painted, MAKER["session"]), 0.85)
    rgba = np.array(image).astype(np.float32) / 255.0
    rgb = rgba[:, :, :3] * rgba[:, :, 3:4] + (1 - rgba[:, :, 3:4]) * 0.5
    halved = torch.autocast("cuda", dtype=torch.float16) if MAKER.get("half") else contextlib.nullcontext()
    with torch.no_grad(), halved:
        codes = MAKER["model"]([Image.fromarray((rgb * 255.0).astype(np.uint8))], device=MAKER["device"])
        mesh = MAKER["model"].extract_mesh(codes, True, resolution=resolution)[0]
    mesh.apply_transform(trimesh.transformations.rotation_matrix(-np.pi / 2, [1, 0, 0]))  # TripoSR's up is z; a .glb's is y
    levelled = level(mesh) if levelling else 0.0  # stood on its base: a picture painted looking down comes out tipped
    # It faces as the picture showed it (towards +z, the picture's right +x); turned so a known view's front is +x.
    mesh.apply_transform(trimesh.transformations.rotation_matrix(np.radians(turn_deg), [0, 1, 0]))
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    mesh.export(out)
    if MAKER["device"] != "cpu":
        torch.cuda.empty_cache()  # its working memory handed back between shapes, for the painter
    return {"ok": True, "seconds": round(time.time() - t0, 1), "faces": len(mesh.faces), "cut": "colour" if cut is not None else "model", "levelled": round(levelled, 1)}


class Handler(BaseHTTPRequestHandler):
    def _reply(self, body: dict, code: int = 200) -> None:
        data = json.dumps(body).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):  # noqa: N802
        self._reply({"ok": "model" in MAKER})

    def do_POST(self):  # noqa: N802
        try:
            asked = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            if self.path == "/tile":
                self._reply(tile.make_tile(asked["picture"], asked["out"]))
            elif self.path == "/rest":
                self._reply(rest())
            elif self.path == "/whole":
                self._reply(whole.finish(asked["made"], asked["out"]))
            else:
                self._reply(make(asked["picture"], asked["out"], int(asked.get("resolution", 128)), bool(asked.get("level", True)), float(asked.get("turn_deg", 0.0))))
        except Exception as e:  # anything wrong goes back as the reply, and the server carries on
            self._reply({"ok": False, "error": "%s: %s" % (type(e).__name__, e)})

    def log_message(self, *args):
        pass


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8199)
    ap.add_argument("--card", action="store_true")
    ap.add_argument("--half", action="store_true", help="on the card at half precision: about 1.1 GB")
    ap.add_argument("--threads", type=int, default=4, help="on the processor: how many of its cores")
    a = ap.parse_args()
    load(a.card, a.half, a.threads)
    print("shape server ready on %d (%s)" % (a.port, MAKER["device"]), flush=True)
    HTTPServer(("127.0.0.1", a.port), Handler).serve_forever()


if __name__ == "__main__":
    main()
