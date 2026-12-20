"""Our own storyteller, trained for the language (plan: "Now: our own storyteller").

Teaches Qwen 3.5 (the 4B by default, --base for another) to answer the language: the game's own
question (tools/language_data.py writes them, with Claude's checked answers, to
reports/train/language/train.jsonl) and the answer as the game gets it, its fields in the schema's
order (the reading first, as Ollama writes it). And the game's suggestions beside it, asked as the
game asks them (tools/suggest_data.py, reports/train/suggest/train.jsonl). LoRA on the model
loaded in 4 bits (QLoRA), as tools/reader_train.py trains our reader; runs on .venv-train (toolchain.md). A tenth is held back.

    .venv-train\\Scripts\\python tools/language_train.py smoke       # a few steps: does it fit and run?
    .venv-train\\Scripts\\python tools/language_train.py train       # -> reports/train/language/lora_<stamp>
    .venv-train\\Scripts\\python tools/language_train.py train --top-up <adapter> --epochs 1   # carried on: the suggestions

Then into Ollama (tools/reader_to_ollama.py --adapter <it> --name waisad-storyteller) and benched as
any model is: python tools/language_try.py --draft d24 --model waisad-storyteller, and drawn as maps.
"""

import argparse
import json
import os
import pathlib
import random
import sys
import time

os.environ.setdefault("USE_HUB_KERNELS", "NO")  # as in reader_train.py
os.environ.setdefault("PYTORCH_CUDA_ALLOC_CONF", "expandable_segments:True")  # packs memory tighter

import torch  # noqa: E402
from torch.utils.checkpoint import checkpoint  # noqa: E402

# Windows' card driver spills past the card into system memory instead of running out, three times
# slower and silently (the first 4B run: 15.7 GB spilled, 12 s a step). Capped below what's free
# beside Windows, PyTorch reuses its cache instead, or says it's out.
CARD_GB = 10.0
SPILL_GB = 1.0  # more than this spilled since the first steps stops the run
SLICE = 256  # answer tokens whose next-word guesses are worked out at once


def slice_loss(head, seen, wanted):
    return torch.nn.functional.cross_entropy(head(seen).float(), wanted, reduction="sum")


def spilled_gb() -> float:
    """How much of this program's card memory Windows has put in system memory: PyTorch can't see it."""
    import subprocess
    ask = "(Get-Counter '\\GPU Process Memory(pid_%d_*)\\Shared Usage').CounterSamples | Measure-Object CookedValue -Sum | %% Sum" % os.getpid()
    try:
        said = subprocess.run(["powershell", "-NoProfile", "-Command", ask], capture_output=True, text=True, timeout=30,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)).stdout.strip()
        return float(said or 0) / 1e9
    except (OSError, ValueError, subprocess.SubprocessError):
        return 0.0

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import language_data  # noqa: E402
import language_try  # noqa: E402

OUT = language_data.OUT
SUGGEST = OUT.parent / "suggest" / "train.jsonl"  # suggestion sets (tools/suggest_data.py), learned beside
BASE = "Qwen/Qwen3.5-4B"
MAX_LEN = 3072  # the question is about 1,600 tokens, an answer about 400: longer ones are left out, not cut


def in_order(value, schema: dict):
    """The answer with its fields in the schema's order, as Ollama writes them."""
    if isinstance(value, dict) and "properties" in schema:
        props = schema["properties"]
        return {k: in_order(value[k], props[k]) for k in props if k in value}
    if isinstance(value, list) and "items" in schema:
        return [in_order(v, schema["items"]) for v in value]
    return value


def load(base: str, adapter: str = ""):
    from transformers import AutoModelForCausalLM, AutoTokenizer, BitsAndBytesConfig
    torch.cuda.set_per_process_memory_fraction(CARD_GB * 1e9 / torch.cuda.get_device_properties(0).total_memory)
    tok = AutoTokenizer.from_pretrained(base)
    quant = BitsAndBytesConfig(load_in_4bit=True, bnb_4bit_quant_type="nf4", bnb_4bit_compute_dtype=torch.bfloat16, bnb_4bit_use_double_quant=True)
    model = AutoModelForCausalLM.from_pretrained(base, quantization_config=quant, dtype=torch.bfloat16, device_map={"": 0})
    if adapter:
        from peft import PeftModel
        model = PeftModel.from_pretrained(model, adapter)
    return tok, model


def examples(tok, rows: list, schema: dict) -> list:
    """A language answer is asked as one message, its fields in the schema's order; a suggestion set
    (tools/suggest_data.py) as the game asks it, with its own system message, its kinds in order."""
    out = []
    for r in rows:
        chat = r["messages"] if "messages" in r else [{"role": "user", "content": r["prompt"]}]
        answer = r["answer"] if "messages" in r else in_order(r["answer"], schema)
        question = tok.apply_chat_template(chat, tokenize=False, add_generation_prompt=True, enable_thinking=False)
        p = tok(question, add_special_tokens=False)["input_ids"]
        a = tok(json.dumps(answer) + "<|im_end|>", add_special_tokens=False)["input_ids"]
        if len(p) + len(a) <= MAX_LEN:
            out.append((p + a, a))
    return out


def train(base: str, steps: int = 0, epochs: int = 2, accumulate: int = 8, rate: float = 2e-4, name: str = "",
          top_up: str = "", language: int = 0) -> str:
    """top_up: an adapter to carry on training (on the suggestion sets, with `language` of its language
    answers mixed in so it keeps them) rather than starting again."""
    from peft import LoraConfig, PeftModel, get_peft_model, prepare_model_for_kbit_training
    rows = [json.loads(line) for line in (OUT / "train.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    random.Random(1).shuffle(rows)
    held, rows = rows[:len(rows) // 10], rows[len(rows) // 10:]  # the language's held back as before
    sets = [json.loads(line) for line in SUGGEST.read_text(encoding="utf-8").splitlines() if line.strip()] if SUGGEST.exists() else []
    random.Random(1).shuffle(sets)
    held, rows = held + sets[:len(sets) // 10], rows + sets[len(sets) // 10:]
    if top_up:
        said = [r for r in rows if "messages" not in r]
        rows = [r for r in rows if "messages" in r] + random.Random(2).sample(said, min(language, len(said)))
    schema = language_try.draft(language_data.DRAFT).schema(True)
    tok, model = load(base)
    model = prepare_model_for_kbit_training(model, use_gradient_checkpointing=True)
    if top_up:
        model = PeftModel.from_pretrained(model, top_up, is_trainable=True)
    else:
        model = get_peft_model(model, LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05, target_modules="all-linear", task_type="CAUSAL_LM"))
    model.print_trainable_parameters()
    data = examples(tok, rows, schema)
    print("training on %d answers (%d too long, left out), %d held back" % (len(data), len(rows) - len(data), len(held)), flush=True)
    optim = torch.optim.AdamW([p for p in model.parameters() if p.requires_grad], lr=rate)
    model.train()
    head = model.get_output_embeddings()
    done, started, losses, first_spill = 0, time.time(), [], None
    total = steps or epochs * len(data)
    for epoch in range(epochs if not steps else 1):
        random.Random(10 + epoch).shuffle(data)
        if steps:  # a smoke run tries the longest: if they fit, all do
            data.sort(key=lambda e: -len(e[0]) - len(e[1]))
        for ids, answer in data[:steps or None]:
            # Only the answer is learned, so only its predictions are made: over the whole question they'd
            # take about 3 GB of the card (2,000 places by a 248,000-word vocabulary).
            # And those a slice at a time, each made again for the backward pass: a long answer's at once
            # took over 2 GB and pushed the card into spilling.
            out = model(input_ids=torch.tensor([ids], device=0), logits_to_keep=1, output_hidden_states=True)
            seen = out.hidden_states[-1][0, -len(answer) - 1:-1]
            wanted = torch.tensor(answer, device=0)
            loss = sum(checkpoint(slice_loss, head, seen[s:s + SLICE], wanted[s:s + SLICE], use_reentrant=False)
                       for s in range(0, len(answer), SLICE)) / len(answer)
            (loss / accumulate).backward()
            losses.append(loss.item())
            done += 1
            if done % accumulate == 0:
                optim.step()
                optim.zero_grad()
            if done % 50 == 0 or steps:
                spill = spilled_gb()
                first_spill = spill if first_spill is None else first_spill
                print("step %d of %d, loss %.3f (last 50), %.1f s a step, card %.1f GB, spilled %.1f GB" % (
                    done, total, sum(losses[-50:]) / len(losses[-50:]), (time.time() - started) / done,
                    torch.cuda.max_memory_allocated() / 1e9, spill), flush=True)
                if spill - first_spill > SPILL_GB:
                    sys.exit("stopped: %.1f GB spilled off the card into system memory, so it crawls: lower CARD_GB or MAX_LEN" % spill)
    if steps:
        return ""
    where = OUT / ("lora_%s%s" % (time.strftime("%Y-%m-%d_%H-%M"), "_" + name if name else ""))
    model.save_pretrained(where)
    (where / "held_back.json").write_text(json.dumps(held, indent=1), encoding="utf-8")
    print("saved", where, "in %.0f min" % ((time.time() - started) / 60))
    return str(where)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("what", choices=["smoke", "train"])
    p.add_argument("--base", default=BASE)
    p.add_argument("--epochs", type=int, default=2)
    p.add_argument("--name", default="", help="added to the adapter's folder name")
    p.add_argument("--top-up", default="", help="an adapter to carry on training, on the suggestion sets")
    p.add_argument("--language", type=int, default=280, help="with --top-up: language answers mixed in")
    a = p.parse_args()
    if a.what == "smoke":
        train(a.base, steps=6, accumulate=2)
        print("smoke ok")
    else:
        train(a.base, epochs=a.epochs, name=a.name, top_up=a.top_up, language=a.language)


if __name__ == "__main__":
    main()
    import backup  # what can't be remade, to the private backup
    backup.run()
