#!/usr/bin/env python3
"""The M9 try-out: asks LLaMA-Mesh (in Ollama) for low-poly shapes of things the kit lacks, times
each, watches the graphics card's memory, and keeps every shape as an OBJ. Then a sheet of them in
the game's painted look (scenes/sketch/shapes.tscn, through shot.py: a window flashes up).

    python tools/mesh_try.py                         # the usual things, twice each, storyteller unloaded
    python tools/mesh_try.py --alongside             # with the storyteller (llama3.1:8b) loaded too
    python tools/mesh_try.py --things "a windmill" "a cart" --runs 3
    python tools/mesh_try.py --no-sheet               # no picture

Everything goes to reports/mesh_try/ (or --out): <thing>_<n>.obj, the whole reply as .txt, and
summary.json (seconds, words written, speed, memory), and scores.json: each shape measured by
scripts/mesh/mesh_check.gd (tools/score_shapes.gd), and what's wrong with it if anything. Ollama must be running, with the model pulled:
    ollama pull hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M
"""
import argparse
import json
import re
import subprocess
import sys
import threading
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SERVER = "http://127.0.0.1:11434"
MODEL = "hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M"
STORYTELLER = "llama3.1:8b"
# A quiet card: Windows, the desktop and an editor use about this much (MB) with no model loaded.
QUIET_MB = 3500
# Things the kit hasn't got (the substitution log's and the plan's), and two it has, to compare.
# Llama 3.1's chat format, written out: Ollama takes the community copy's template for Llama
# Guard's (a safety checker), so every request came back "Unsafe. S2, S11, S12". Sent raw instead.
PROMPT = ("<|start_header_id|>user<|end_header_id|>\n\n{ask}<|eot_id|>"
          "<|start_header_id|>assistant<|end_header_id|>\n\n")
# How the thing is asked for: the first try's words, or the LLaMA-Mesh paper's.
WORDINGS = {"plain": "Create a 3D model of {thing}.", "paper": "Create a low poly 3D model of {thing}."}
THINGS = ["a windmill", "a gallows", "a hay cart", "a scarecrow", "a beehive", "a signpost",
          "a rowing boat", "a wooden barrel", "a stone well", "a lantern"]


def post(path, body, timeout=900):
    request = urllib.request.Request(SERVER + path, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=timeout) as reply:
        return json.loads(reply.read().decode())


def memory_used():
    """Megabytes of video memory in use, or -1 if nvidia-smi can't say."""
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"],
                             capture_output=True, text=True, timeout=10).stdout
        return int(out.strip().splitlines()[0])
    except (OSError, ValueError, IndexError, subprocess.SubprocessError):
        return -1


class Peak:
    """Watches video memory on a thread while a shape's being made: the most it reached."""

    def __init__(self):
        self.most = memory_used()
        self._stop = threading.Event()
        self._thread = threading.Thread(target=self._watch, daemon=True)

    def _watch(self):
        while not self._stop.wait(0.5):
            self.most = max(self.most, memory_used())

    def __enter__(self):
        self._thread.start()
        return self

    def __exit__(self, *_):
        self._stop.set()
        self._thread.join()


def loaded():
    """What Ollama has loaded now: [{"name", "size_vram"...}]."""
    with urllib.request.urlopen(SERVER + "/api/ps", timeout=10) as reply:
        return json.loads(reply.read().decode()).get("models", [])


def unload(model):
    post("/api/generate", {"model": model, "keep_alive": 0})


def load(model):
    post("/api/generate", {"model": model, "prompt": "", "keep_alive": "30m"})


def shape_lines(text):
    """Only the corners and faces of what the model wrote."""
    return [line.strip() for line in text.splitlines() if re.match(r"^\s*[vf]\s", line)]


def main():
    ap = argparse.ArgumentParser(description="Try LLaMA-Mesh on things the kit lacks.")
    ap.add_argument("--things", nargs="+", default=THINGS)
    ap.add_argument("--runs", type=int, default=2, help="shapes of each thing")
    ap.add_argument("--alongside", action="store_true", help="keep the storyteller loaded as well")
    ap.add_argument("--model", default=MODEL)
    ap.add_argument("--temperature", type=float, default=0.9, help="lower is calmer, less adventurous")
    ap.add_argument("--wording", choices=list(WORDINGS), default="plain", help="how the thing is asked for")
    ap.add_argument("--out", default=str(ROOT / "reports" / "mesh_try"))
    ap.add_argument("--no-sheet", action="store_true", help="don't make the picture")
    ap.add_argument("--anyway", action="store_true", help="go on even if the graphics card is busy")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    for old in list(out.glob("*.obj")) + list(out.glob("*.txt")):
        old.unlink()

    try:
        urllib.request.urlopen(SERVER + "/api/tags", timeout=10)
    except OSError as e:
        sys.exit(f"Ollama isn't answering at {SERVER}: {e}")

    # Ollama's shared with anything else running (KTBT, say): only this model is unloaded, never
    # another by name, since that would unload it for them too.
    unload(args.model)
    if args.alongside:
        load(STORYTELLER)
    time.sleep(2)
    before = memory_used()
    others = [m["name"] for m in loaded() if m["name"] != args.model and not (args.alongside and m["name"] == STORYTELLER)]
    print(f"Video memory before: {before} MB{' (storyteller loaded)' if args.alongside else ''}")
    busy = before > QUIET_MB + (6000 if args.alongside else 0)
    if others or busy:
        print(f"The graphics card isn't quiet: {', '.join(others) or 'nothing of Ollama'} loaded, {before} MB in use. "
              "Something else (KTBT?) may be running: timings and memory will be off.")
        if not args.anyway:
            sys.exit("Stopped. Close it, or add --anyway.")

    runs = []
    for thing in args.things:
        for n in range(args.runs):
            name = re.sub(r"[^a-z0-9]+", "_", thing.lower().removeprefix("a ").removeprefix("an ")).strip("_")
            started = time.time()
            with Peak() as peak:
                try:
                    reply = post("/api/generate", {
                        "model": args.model,
                        "prompt": PROMPT.format(ask=WORDINGS[args.wording].format(thing=thing)),
                        "raw": True,
                        "stream": False,
                        "keep_alive": "10m",
                        "options": {"num_ctx": 8192, "num_predict": 7900, "temperature": args.temperature,
                                    "stop": ["<|eot_id|>"]},
                    })
                    error = ""
                except OSError as e:
                    reply, error = {}, str(e)
            seconds = time.time() - started
            # Part of the model in ordinary memory (the card was short): stop, never carry on squeezed.
            spilled = [m for m in loaded() if m["name"] == args.model and m.get("size_vram", 0) < m.get("size", 0)]
            if spilled:
                unload(args.model)
                sys.exit(f"Stopped: Ollama put part of {args.model} in ordinary memory "
                         f"({spilled[0]['size_vram'] // 2**20} of {spilled[0]['size'] // 2**20} MB on the card). Free the card and try again.")
            text = reply.get("response", "")
            lines = shape_lines(text)
            corners = sum(1 for line in lines if line.startswith("v"))
            faces = sum(1 for line in lines if line.startswith("f"))
            file = f"{name}_{n + 1}.obj"
            (out / file.replace(".obj", ".txt")).write_text(text, encoding="utf-8")
            if faces:
                (out / file).write_text("\n".join(lines) + "\n", encoding="utf-8")
            words = int(reply.get("eval_count", 0))
            speed = words / max(reply.get("eval_duration", 1) / 1e9, 0.001)
            run = {"thing": thing, "run": n + 1, "file": file if faces else "", "seconds": round(seconds, 1),
                   "load_seconds": round(reply.get("load_duration", 0) / 1e9, 1), "tokens": words,
                   "tokens_per_second": round(speed, 1), "corners": corners, "faces": faces,
                   "finished": reply.get("done_reason", "") == "stop", "peak_mb": peak.most, "error": error}
            runs.append(run)
            print(f"{thing:16} #{n + 1}: {seconds:5.1f} s, {words:5d} tokens ({speed:4.0f}/s), {corners:4d} corners, "
                  f"{faces:4d} faces, {'finished' if run['finished'] else 'cut off'}, peak {peak.most} MB {error}")

    unload(args.model)
    made = [r for r in runs if r["faces"]]
    summary = {
        "model": args.model, "temperature": args.temperature, "wording": args.wording, "alongside": args.alongside, "memory_before_mb": before,
        "peak_mb": max((r["peak_mb"] for r in runs), default=-1),
        "median_seconds": sorted(r["seconds"] for r in runs)[len(runs) // 2] if runs else 0,
        "made": len(made), "asked": len(runs), "runs": runs,
    }
    (out / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"\n{len(made)} of {len(runs)} made a shape; median {summary['median_seconds']} s; "
          f"video memory {before} MB before, {summary['peak_mb']} MB at most.")
    if made:
        godot = (ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip()
        scored = subprocess.run([godot, "--headless", "--path", str(ROOT), "--script", "res://tools/score_shapes.gd", "--",
                                 "--dir=" + out.resolve().as_posix(), "--save"], capture_output=True, text=True, timeout=300)
        print("\n" + "\n".join(line for line in scored.stdout.splitlines() if line and not line.startswith("Godot")))
    if not args.no_sheet and made:
        subprocess.run([sys.executable, str(ROOT / "tools" / "shot.py"), "res://scenes/sketch/shapes.tscn",
                        "--out", "reports/shots/shapes.png", "--dir=" + out.as_posix(), "--time=day", "--weather=clear"])


if __name__ == "__main__":
    main()
