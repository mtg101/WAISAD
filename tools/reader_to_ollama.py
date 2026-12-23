"""Our own reader into Ollama (plan: "Our own reader, trained"): a model of its own, beside the 9B.

The adapter tools/reader_train.py trains (small add-on weights) is merged into Qwen 3.5 4B, on
the processor so the card stays free, and saved whole. Ollama on Windows can't import that form
(it needs MLX, Apple's), so it goes through GGUF, llama.cpp's form: llama.cpp's converter makes a
16-bit GGUF, llama-quantize shrinks it to 4 bits (Q4_K_M, as the 4B in Ollama: about 3 GB on the
card), and Ollama makes a model of it, asked as Ollama's own 4B is (its qwen3.5 renderer and parser).
Without --adapter, the 4B as it comes: to try the way through before there's an adapter worth it.

    .venv-train\\Scripts\\python tools/reader_to_ollama.py --adapter reports/train/reader_lora_<stamp> --name waisad-reader
    .venv-train\\Scripts\\python tools/reader_to_ollama.py --name waisad-reader-untrained

--game also saves data/trained_reader.json, which makes it the game's quick second look (--pair):
its name in Ollama and its question exactly as it was trained (understanding_try.ALONE). Only for one that passed its exam.

Setup (toolchain.md): the llama.cpp folder in tools/llama_path.txt, with its built programs in bin/ and
its source in src/ (convert_hf_to_gguf.py; gguf-py installed into .venv-train).
The merged model and GGUFs stay in reports/train/merged_<name> (about 20 GB): delete it once Ollama has it.
"""

import argparse
import json
import os
import pathlib
import shutil
import subprocess
import sys
import time

os.environ.setdefault("USE_HUB_KERNELS", "NO")  # as in reader_train.py

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import understanding_try  # noqa: E402

OUT = ROOT / "reports" / "train"
BASE = "Qwen/Qwen3.5-4B"
MODELFILE = """FROM ./model-%s.gguf
TEMPLATE {{ .Prompt }}
RENDERER qwen3.5
PARSER qwen3.5
PARAMETER temperature 0
PARAMETER num_ctx 8192
"""  # 8,192 tokens (23 Dec): at 4,096 the question left a busy place's reply room for 3 or 4 things; 0.2 GB more on the card


def merge(adapter: str, where: pathlib.Path) -> None:
    import torch
    from transformers import AutoModelForCausalLM, AutoTokenizer
    tok = AutoTokenizer.from_pretrained(BASE)
    model = AutoModelForCausalLM.from_pretrained(BASE, dtype=torch.bfloat16, device_map={"": "cpu"})
    if adapter:
        from peft import PeftModel
        model = PeftModel.from_pretrained(model, adapter).merge_and_unload()
    model.save_pretrained(where, safe_serialization=True)
    tok.save_pretrained(where)


def run(what: str, args: list, cwd: pathlib.Path) -> bool:
    started = time.time()
    done = subprocess.run([str(x) for x in args], cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    ok = done.returncode == 0
    print("%s: %s in %.0f s" % (what, "done" if ok else "failed (exit %d)" % done.returncode, time.time() - started), flush=True)
    if not ok:
        print(done.stdout[-1500:], done.stderr[-1500:], flush=True)
    return ok


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--adapter", default="")
    p.add_argument("--name", default="waisad-reader")
    p.add_argument("--quant", default="Q4_K_M")
    p.add_argument("--reuse", action="store_true", help="keep a merge already saved under the name")
    p.add_argument("--game", action="store_true", help="save data/trained_reader.json: the game's second look")
    a = p.parse_args()
    if a.game and not a.adapter:
        raise SystemExit("--game is for a trained reader that passed its exam: give its --adapter")
    started = time.time()
    llama = pathlib.Path((ROOT / "tools" / "llama_path.txt").read_text(encoding="utf-8").strip())
    where = OUT / ("merged_%s" % a.name)
    if not (a.reuse and (where / "config.json").exists()):
        merge(a.adapter, where)
        print("merged and saved in %.0f s: %s" % (time.time() - started, where), flush=True)
    wide = where / "model-bf16.gguf"
    small = where / ("model-%s.gguf" % a.quant)
    if not (a.reuse and wide.exists()):
        if not run("into GGUF", [sys.executable, llama / "src" / "convert_hf_to_gguf.py", where, "--outtype", "bf16", "--outfile", wide], where):
            return
    if not run("shrunk to " + a.quant, [llama / "bin" / "llama-quantize.exe", wide, small, a.quant], where):
        return
    (where / "Modelfile").write_text(MODELFILE % a.quant, encoding="utf-8")
    ollama = shutil.which("ollama") or "ollama"
    made = run("ollama create " + a.name, [ollama, "create", a.name, "-f", "Modelfile"], where)
    print("%s, %.0f s all told" % ("made " + a.name if made else "not made", time.time() - started), flush=True)
    if made and a.game:
        game = {"what": "our own reader in Ollama, the quick second look (scripts/narration/trained_reader.gd)", "model": a.name,
                "adapter": pathlib.Path(a.adapter).name if a.adapter else "", "when": time.strftime("%Y-%m-%d %H:%M"),
                "question": understanding_try.ALONE, "moves": understanding_try.MOVES, "stops": understanding_try.STOPPED}
        (ROOT / "data" / "trained_reader.json").write_text(json.dumps(game, indent=1) + "\n", encoding="utf-8")
        print("saved data/trained_reader.json: the game's second look is now", a.name, flush=True)


if __name__ == "__main__":
    main()
