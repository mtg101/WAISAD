"""Better makers than TripoSR, tried (plan: "Whole from every side", 21 Dec): the camera circles the
ride, so a made shape must hold up from every side, where TripoSR guesses what its one picture
doesn't show. TRELLIS.2 and Hunyuan3D 2mini, both run by the game's own ComfyUI (its built-in nodes),
on the same pictures TripoSR made shapes from (reports/maker_try/pictures: each <name>.png and the
game's <name>_triposr.glb). Each made shape is saved as a .glb beside its time and the card's peak,
for tools/maker_sheet.gd to draw from four sides and the eye to judge.

    python tools/maker_try.py --maker trellis          # TRELLIS.2: shape and colours (on its corners, as TripoSR's)
    python tools/maker_try.py --maker hunyuan          # Hunyuan3D 2mini turbo: shape only (ComfyUI doesn't paint it)
    python tools/maker_try.py --maker trellis --rebuild udf    # its raw surface rebuilt another way (trellis_udf)
    python tools/maker_try.py --maker trellis --only on_foot --faces 20000
        -> reports/maker_try/<maker>/<name>.glb, and times.jsonl

Starts ComfyUI (no window, as the game does, with its switches) if it isn't running, and stops it after.
The models (toolchain.md): in ComfyUI/models, trellis_2_int8_convrot (diffusion_models), its shape and
texture VAEs (vae), dino_v3_vit_l (clip_vision), birefnet (background_removal); hunyuan3d-dit-v2-mini-turbo (checkpoints).
"""

import argparse
import glob
import json
import os
import pathlib
import shutil
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
COMFY = "http://127.0.0.1:8188"
# The game's switches (scripts/scene/scene_maker.gd COMFY_SWITCHES), so the card's measured as in play.
SWITCHES = ["--disable-dynamic-vram", "--disable-pinned-memory", "--reserve-vram", "3.0", "--cache-lru", "150", "--disable-smart-memory"]
# Wholly on the card (--on-card): TRELLIS.2 is the last stage and nobody waits on it, so it runs with its
# model on the card or not at all (Russell, 21 Dec); with the game's 3 GB held back, ComfyUI ran the fine
# stages from ordinary memory, about 20 s a step. 1 GB held back: about what the game's own drawing uses.
ON_CARD = ["--disable-dynamic-vram", "--disable-pinned-memory", "--reserve-vram", "1.0", "--highvram", "--disable-smart-memory"]
PICTURES = ROOT / "reports" / "maker_try" / "pictures"
_info = {}


def call(path: str, body=None, timeout: float = 60.0):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(COMFY + path, data, {"Content-Type": "application/json"} if data else {})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        sys.exit("ComfyUI said %d to %s: %s" % (e.code, path, e.read().decode("utf-8", "replace")[:3000]))


def up() -> bool:
    try:
        call("/system_stats", timeout=3)
        return True
    except OSError:
        return False


def start(comfy: pathlib.Path, switches: list = SWITCHES):
    """ComfyUI with no window, as the game starts it; None if one's already running."""
    nodes = comfy / "ComfyUI" / "custom_nodes" / "waisad_nodes"
    shutil.copytree(ROOT / "tools" / "made" / "comfy_nodes" / "waisad_nodes", nodes, dirs_exist_ok=True, ignore=shutil.ignore_patterns("__pycache__"))
    if up():
        return None
    log = open(ROOT / "reports" / "maker_try" / "comfyui.log", "w", encoding="utf-8", errors="replace")
    proc = subprocess.Popen([str(comfy / "python_embeded" / "python.exe"), "-s", str(comfy / "ComfyUI" / "main.py"),
                             "--windows-standalone-build", "--disable-auto-launch"] + switches,
                            cwd=str(comfy), stdout=log, stderr=subprocess.STDOUT, creationflags=0x08000000)  # CREATE_NO_WINDOW
    for _ in range(180):
        if up():
            return proc
        time.sleep(1)
    proc.kill()
    sys.exit("ComfyUI didn't start: reports/maker_try/comfyui.log")


def node(graph: dict, nid: str, kind: str, values, **links) -> str:
    """A node in API form: its values by name (a dict), or as a list in the order ComfyUI's own list
    gives its simple inputs (as the saved example workflows keep them)."""
    if kind not in _info:
        _info.update(call("/object_info/" + kind))
    if isinstance(values, dict):
        inputs = dict(values, **{k: [s, n] for k, (s, n) in links.items()})
        for name, how in _info[kind]["input"].get("required", {}).items():
            if name not in inputs and len(how) > 1 and isinstance(how[1], dict) and "default" in how[1]:
                inputs[name] = how[1]["default"]  # left as ComfyUI has it
        graph[nid] = {"class_type": kind, "inputs": inputs}
        return nid
    if kind not in _info:
        _info.update(call("/object_info/" + kind))
    spec = _info[kind]["input"]
    names = []
    for part in ("required", "optional"):
        for name, how in spec.get(part, {}).items():
            if name in links:
                continue
            kind_of = how[0]
            if isinstance(kind_of, list) or kind_of in ("INT", "FLOAT", "STRING", "BOOLEAN", "COMBO"):
                names.append(name)
                if name in ("seed", "noise_seed") and kind_of == "INT":
                    names.append(None)  # the "control after generate" the saved workflows keep
    inputs = {}
    for name, value in zip(names, values):
        if name is not None:
            inputs[name] = value
    for name, (src, slot) in links.items():
        inputs[name] = [src, slot]
    graph[nid] = {"class_type": kind, "inputs": inputs}
    return nid


# The rebuild of TRELLIS.2's raw surface: solid (one watertight shape: broke the church and the well
# apart and took the oak 24 minutes on the processor, 21 Dec) or udf (meant to cope with messy, thin input).
REBUILDS = {
    "solid": {"sign_mode": "solid", "sign_mode.fill": 20.0, "sign_mode.qef": False},
    "udf": {"sign_mode": "udf", "sign_mode.qef": False, "sign_mode.drop_inverted_components": True, "sign_mode.drop_enclosed_components": True},
}


def trellis(picture: str, faces: int, rebuild: str = "solid", folder: str = "trellis", upsample: int = 1536, stages: bool = False) -> dict:
    """TRELLIS.2 as ComfyUI's own image-to-model example runs it, coloured on its corners (PaintMesh)."""
    g = {}
    node(g, "img", "LoadImage", [picture, "image"])
    node(g, "bgm", "LoadBackgroundRemovalModel", ["birefnet.safetensors"])
    node(g, "bg", "RemoveBackground", [], bg_removal_model=("bgm", 0), image=("img", 0))
    node(g, "crop", "ImageCropToMask", {"width": 1024, "height": 1024, "pad_factor": 1.1, "grow_mask": 0, "background": "#000000"}, images=("img", 0), masks=("bg", 0))
    node(g, "dino", "CLIPVisionLoader", ["dino_v3_vit_l.safetensors"])
    node(g, "cond", "Trellis2Conditioning", [], clip_vision_model=("dino", 0), image=("crop", 0))
    node(g, "unet", "UNETLoader", ["trellis_2_int8_convrot.safetensors", "default"])
    # With stages, each sampler gets a model holding only its own part (tools/made/comfy_nodes: 1.2 GB on the card, not 5).
    part = {}
    for stage in ("structure", "shape_512", "shape", "colours") if upsample > 512 else ("structure", "shape_512", "colours"):
        part[stage] = node(g, "part_" + stage, "WaisadTrellis2Stage", {"stage": stage}, model=("unet", 0)) if stages else "unet"
    node(g, "cfg_a", "CFGOverride", [1, 0.769, 1], model=(part["shape_512"], 0))
    node(g, "res_a", "RescaleCFG", [0.5], model=("cfg_a", 0))
    if upsample > 512:
        node(g, "cfg_a2", "CFGOverride", [1, 0.769, 1], model=(part["shape"], 0))
        node(g, "res_a2", "RescaleCFG", [0.5], model=("cfg_a2", 0))
    node(g, "cfg_b", "CFGOverride", [1, 0.667, 1], model=(part["structure"], 0))
    node(g, "res_b", "RescaleCFG", [0.7], model=("cfg_b", 0))
    node(g, "sd3", "ModelSamplingSD3", [5], model=("res_b", 0))
    node(g, "empty", "EmptyTrellis2LatentStructure", [1])
    node(g, "s1", "KSampler", [56, "fixed", 12, 7.5, "euler", "normal", 1], model=("sd3", 0), positive=("cond", 0), negative=("cond", 1), latent_image=("empty", 0))
    node(g, "vae_s", "VAELoader", ["trellis_2_shape_vae_bf16.safetensors"])
    node(g, "vae_t", "VAELoader", ["trellis_2_texture_vae_bf16.safetensors"])
    node(g, "struct", "VaeDecodeStructureTrellis2", ["32"], samples=("s1", 0), vae=("vae_s", 0))
    node(g, "shape", "Trellis2ShapeStage", [], positive=("cond", 0), negative=("cond", 1), voxel=("struct", 0))
    node(g, "s2", "KSampler", [42, "fixed", 20, 7.5, "euler", "normal", 1], model=("res_a", 0), positive=("shape", 0), negative=("shape", 1), latent_image=("shape", 2))
    fine, shaped = "shape", "s2"  # upsample 512: the shape stage's own, no finer stage (ComfyUI's finer stage starts at 1024)
    if upsample > 512:
        node(g, "upsample", "Trellis2UpsampleStage", [upsample], positive=("shape", 0), negative=("shape", 1), shape_latent=("s2", 0), vae=("vae_s", 0))
        node(g, "s3", "KSampler", [42, "fixed", 12, 7.5, "euler", "simple", 1], model=("res_a2", 0), positive=("upsample", 0), negative=("upsample", 1), latent_image=("upsample", 2))
        fine, shaped = "upsample", "s3"
    node(g, "mesh", "VaeDecodeShapeTrellis", [], samples=(shaped, 0), vae=("vae_s", 0))
    node(g, "tex", "Trellis2TextureStage", [], positive=(fine, 0), negative=(fine, 1), shape_latent=(shaped, 0))
    node(g, "s4", "KSampler", [43, "fixed", 12, 1, "euler", "normal", 1], model=(part["colours"], 0), positive=("tex", 0), negative=("tex", 1), latent_image=("tex", 2))
    node(g, "colours", "VaeDecodeTextureTrellis", [], samples=("s4", 0), vae=("vae_t", 0), shape_subdivides=("mesh", 1))
    # The raw surface (millions of triangles in thousands of pieces) made one solid first, as ComfyUI's example does.
    node(g, "solid", "RemeshMesh", dict(REBUILDS[rebuild], resolution=384), mesh=("mesh", 0))
    node(g, "fewer", "DecimateMesh", {"target_face_count": faces, "placement_mode": "midpoint"}, mesh=("solid", 0))
    node(g, "smooth", "MeshSmoothNormals", [180], mesh=("fewer", 0))
    node(g, "paint", "PaintMesh", [], mesh=("smooth", 0), voxel_colors=("colours", 0))
    node(g, "save", "SaveGLB", {"filename_prefix": "maker_try/%s/out" % folder}, mesh=("paint", 0))
    return g


def hunyuan(picture: str, faces: int) -> dict:
    """Hunyuan3D 2mini turbo, as ComfyUI's own Hunyuan3D example runs 2.0: a shape, no colours."""
    g = {}
    node(g, "img", "LoadImage", [picture, "image"])
    node(g, "ckpt", "ImageOnlyCheckpointLoader", ["hunyuan3d-dit-v2-mini-turbo.safetensors"])
    node(g, "see", "CLIPVisionEncode", ["center"], clip_vision=("ckpt", 1), image=("img", 0))
    node(g, "cond", "Hunyuan3Dv2Conditioning", [], clip_vision_output=("see", 0))
    node(g, "flow", "ModelSamplingAuraFlow", [1], model=("ckpt", 0))
    node(g, "empty", "EmptyLatentHunyuan3Dv2", [3072, 1])
    node(g, "s", "KSampler", [1, "fixed", 8, 5.0, "euler", "normal", 1], model=("flow", 0), positive=("cond", 0), negative=("cond", 1), latent_image=("empty", 0))
    node(g, "dec", "VAEDecodeHunyuan3D", [8000, 256], samples=("s", 0), vae=("ckpt", 2))
    node(g, "mesh", "VoxelToMesh", ["surface net", 0.6], voxel=("dec", 0))
    node(g, "fewer", "DecimateMesh", {"target_face_count": faces, "placement_mode": "midpoint"}, mesh=("mesh", 0))
    node(g, "save", "SaveGLB", {"filename_prefix": "maker_try/hunyuan/out"}, mesh=("fewer", 0))
    return g


class CardPeak(threading.Thread):
    """The card's most memory in use while a shape's made (nvidia-smi, every half second)."""

    def __init__(self):
        super().__init__(daemon=True)
        self.peak = 0
        self.going = True

    def run(self):
        while self.going:
            try:
                out = subprocess.run(["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"],
                                     capture_output=True, text=True, timeout=10, creationflags=0x08000000).stdout
                self.peak = max(self.peak, int(out.strip().splitlines()[0]))
            except (OSError, ValueError, IndexError, subprocess.SubprocessError):
                pass
            time.sleep(0.5)


def upload(picture: pathlib.Path) -> str:
    boundary = "----makertry"
    body = (("--%s\r\nContent-Disposition: form-data; name=\"image\"; filename=\"%s\"\r\nContent-Type: image/png\r\n\r\n" % (boundary, picture.name)).encode()
            + picture.read_bytes() + ("\r\n--%s\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n--%s--\r\n" % (boundary, boundary)).encode())
    req = urllib.request.Request(COMFY + "/upload/image", body, {"Content-Type": "multipart/form-data; boundary=" + boundary})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read())["name"]


def make(maker: str, picture: pathlib.Path, faces: int, comfy: pathlib.Path, out: pathlib.Path, rebuild: str = "solid", upsample: int = 1536, stages: bool = False) -> dict:
    name = upload(picture)
    graph = trellis(name, faces, rebuild, out.name, upsample, stages) if maker == "trellis" else hunyuan(name, faces)
    before = set(glob.glob(str(comfy / "ComfyUI" / "output" / "maker_try" / out.name / "*")))
    peak = CardPeak()
    peak.start()
    started = time.time()
    asked = call("/prompt", {"prompt": graph})["prompt_id"]
    while True:
        done = call("/history/" + asked).get(asked)
        if done and done.get("status", {}).get("completed") is not None or (done and done.get("status", {}).get("status_str") == "error"):
            break
        time.sleep(1)
    peak.going = False
    seconds = time.time() - started
    status = done.get("status", {})
    made = sorted(set(glob.glob(str(comfy / "ComfyUI" / "output" / "maker_try" / out.name / "*.glb"))) - before)
    log = (ROOT / "reports" / "maker_try" / "comfyui.log").read_text(encoding="utf-8", errors="replace")
    row = {"maker": out.name, "picture": picture.stem, "seconds": round(seconds, 1), "card_peak_mb": peak.peak, "partial_loads": log.count("full load: False"),
           "ok": status.get("status_str") == "success" and bool(made), "faces_asked": faces}
    if made:
        shutil.copy(made[-1], out / (picture.stem + ".glb"))
    else:
        row["error"] = [m for m in status.get("messages", []) if m[0] == "execution_error"][-1:] or status
    return row


def export(a) -> None:
    """The recipe the game sends (scene_whole.gd): the picture and where it's saved are filled in per thing."""
    comfy = pathlib.Path((ROOT / "tools" / "comfyui_path.txt").read_text(encoding="utf-8").strip())
    proc = start(comfy)
    try:
        graph = trellis("PICTURE", a.faces, a.rebuild, "waisad_whole", a.upsample, a.stages)
    finally:
        if proc is not None:
            proc.kill()
    graph["save"]["inputs"]["filename_prefix"] = "waisad_whole/THING"
    (ROOT / "tools" / "made" / "trellis_api.json").write_text(json.dumps(graph, indent=1) + "\n", encoding="utf-8")
    print("tools/made/trellis_api.json: %d nodes (%s rebuild, upsample %d, %d faces)" % (len(graph), a.rebuild, a.upsample, a.faces))


def main() -> None:
    ap = argparse.ArgumentParser(description="TRELLIS.2 and Hunyuan3D 2mini against TripoSR, on the same pictures.")
    ap.add_argument("--maker", choices=["trellis", "hunyuan"], required=True)
    ap.add_argument("--only", default="", help="one picture's name")
    ap.add_argument("--faces", type=int, default=20000, help="triangles kept (the game draws at most about this near)")
    ap.add_argument("--upsample", type=int, default=1536, help="TRELLIS.2's fine stage resolution, 1024 to 2048 (1536 overfills the 12 GB card on a cottage); 512: no finer stage")
    ap.add_argument("--on-card", action="store_true", help="ComfyUI keeping models on the card, 1 GB held back (into <maker>_oncard)")
    ap.add_argument("--reserve", type=float, default=3.0, help="GB ComfyUI holds back (the game's is 3; into <maker>_r<GB> when not 3)")
    ap.add_argument("--rebuild", choices=sorted(REBUILDS), default="solid", help="TRELLIS.2's rebuild of its raw surface (udf: into reports/maker_try/trellis_udf)")
    ap.add_argument("--stages", action="store_true", help="each sampler given only its own 1.2 GB part of TRELLIS.2 (into <maker>_stages)")
    ap.add_argument("--export", action="store_true", help="write the game's TRELLIS.2 recipe (tools/made/trellis_api.json) from these settings, and make nothing")
    a = ap.parse_args()
    if a.export:
        export(a)
        return
    comfy = pathlib.Path((ROOT / "tools" / "comfyui_path.txt").read_text(encoding="utf-8").strip())
    out = ROOT / "reports" / "maker_try" / ((a.maker if a.maker != "trellis" or a.rebuild == "solid" else "trellis_" + a.rebuild) + ("_oncard" if a.on_card else "") + ("" if a.upsample == 1536 else "_%d" % a.upsample) + ("" if a.reserve == 3.0 else "_r%g" % a.reserve) + ("_stages" if a.stages else ""))
    out.mkdir(parents=True, exist_ok=True)
    proc = start(comfy, ON_CARD if a.on_card else [str(a.reserve) if s == "3.0" else s for s in SWITCHES])
    try:
        for picture in sorted(PICTURES.glob("*.png")):
            if a.only and picture.stem != a.only:
                continue
            row = make(a.maker, picture, a.faces, comfy, out, a.rebuild, a.upsample, a.stages)
            row["when"] = time.strftime("%Y-%m-%d %H:%M")
            print(json.dumps(row), flush=True)
            with open(out / "times.jsonl", "a", encoding="utf-8") as f:
                f.write(json.dumps(row) + "\n")
    finally:
        if proc is not None:
            proc.kill()


if __name__ == "__main__":
    os.environ.setdefault("PYTHONIOENCODING", "utf-8")
    main()
