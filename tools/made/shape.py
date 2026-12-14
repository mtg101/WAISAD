"""A picture into a 3D shape (the plan's "Things made from pictures"): TripoSR, in the 3D models' own Python (.venv-3d).

    .venv-3d/Scripts/python tools/made/shape.py <picture.png> [...] [--cpu] [--resolution 192]
        -> <picture>.glb beside each picture (vertex colours), and <picture>_cut.png (what TripoSR saw)

TripoSR's code is in .venv-3d/TripoSR (git clone of VAST-AI-Research/TripoSR, MIT), its weights
from Hugging Face (stabilityai/TripoSR). Its marching cubes (torchmcubes) needs compiling, so
PyMCubes stands in for it, giving its vertices in the same order. --cpu keeps the card free
(slow), with 4 threads at below-normal priority so the PC stays smooth.
"""
import argparse
import os
import sys
import time
import types
from pathlib import Path

import numpy as np
import torch

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / ".venv-3d" / "TripoSR"))


def _stand_in_marching_cubes():
    import mcubes
    module = types.ModuleType("torchmcubes")

    def marching_cubes(volume, threshold):
        verts, faces = mcubes.marching_cubes(volume.detach().cpu().numpy(), threshold)
        # torchmcubes gives (z, y, x); TripoSR swaps them back.
        verts = verts[:, [2, 1, 0]]
        return torch.from_numpy(verts.astype(np.float32)), torch.from_numpy(faces.astype(np.int64))

    module.marching_cubes = marching_cubes
    sys.modules["torchmcubes"] = module


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("pictures", nargs="+")
    ap.add_argument("--cpu", action="store_true")
    ap.add_argument("--resolution", type=int, default=192)
    ap.add_argument("--foreground", type=float, default=0.85)
    a = ap.parse_args()
    if a.cpu:
        torch.set_num_threads(4)
        if os.name == "nt":
            import ctypes
            ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(), 0x4000)  # below normal
    _stand_in_marching_cubes()
    import rembg
    import trimesh
    from PIL import Image
    from tsr.system import TSR
    from tsr.utils import remove_background, resize_foreground

    device = "cpu" if a.cpu or not torch.cuda.is_available() else "cuda:0"
    t0 = time.time()
    model = TSR.from_pretrained("stabilityai/TripoSR", config_name="config.yaml", weight_name="model.ckpt")
    model.renderer.set_chunk_size(8192)
    model.to(device)
    print("loaded in %.1fs on %s" % (time.time() - t0, device), flush=True)
    session = rembg.new_session()
    for picture in a.pictures:
        path = Path(picture)
        t0 = time.time()
        image = remove_background(Image.open(path), session)
        image = resize_foreground(image, a.foreground)
        rgba = np.array(image).astype(np.float32) / 255.0
        rgb = rgba[:, :, :3] * rgba[:, :, 3:4] + (1 - rgba[:, :, 3:4]) * 0.5  # on grey, as TripoSR's own runner does
        cut = Image.fromarray((rgb * 255.0).astype(np.uint8))
        cut.save(path.with_name(path.stem + "_cut.png"))
        with torch.no_grad():
            codes = model([cut], device=device)
            mesh = model.extract_mesh(codes, True, resolution=a.resolution)[0]
        # TripoSR's up is z; a .glb's (and Godot's) is y.
        mesh.apply_transform(trimesh.transformations.rotation_matrix(-np.pi / 2, [1, 0, 0]))
        mesh.export(path.with_suffix(".glb"))
        peak = torch.cuda.max_memory_allocated() / 2**30 if device != "cpu" else 0.0
        print("%-50s %5.1fs  %d faces  %s" % (path.stem[:50], time.time() - t0, len(mesh.faces),
                                             "card peak %.1f GB" % peak if peak else "on the processor"), flush=True)


if __name__ == "__main__":
    main()
