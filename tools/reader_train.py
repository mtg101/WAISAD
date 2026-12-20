"""Our own reader, trained: the first pass (plan: "Our own reader, trained").

Teaches Qwen 3.5 4B the hard question (what the narration makes happen: arriving, leaving,
staying or travelling on) with LoRA, small add-on weights trained on top of the model, which is
loaded in 4 bits so it fits the 12 GB card (QLoRA). Runs on its own Python, .venv-train (setup in
toolchain.md). Then the exam: the understanding test's narrations, never trained on, asked the
same way, the model with and without what it learned.

    .venv-train\\Scripts\\python tools/reader_train.py smoke        # a few steps: does it run at all?
    .venv-train\\Scripts\\python tools/reader_train.py train        # reports/train/reader_train.jsonl -> an adapter
    .venv-train\\Scripts\\python tools/reader_train.py exam [--adapter DIR] [--label NAME]

Training: the question exactly as tools/understanding_try.py asks it alone (ALONE), the answer
{"movement": "..."} as Ollama's schema would make it, thinking off in both; the loss on the answer
only. A tenth of the labelled narrations is kept back to see how often it agrees with them after.
The exam's summary goes in reports/understanding_try/history.jsonl beside the other models'.
"""

import argparse
import json
import pathlib
import random
import sys
import time

import os

os.environ.setdefault("USE_HUB_KERNELS", "NO")  # Qwen 3.5's own routines, not kernels fetched from the hub (they need trust in outside code)

import torch  # noqa: E402

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import understanding_try  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "train"
BASE = "Qwen/Qwen3.5-4B"
MAX_LEN = 640
EACH = 250  # about this many of each movement in training, the rarer ones repeated


def load(adapter: str = ""):
    from transformers import AutoModelForCausalLM, AutoTokenizer, BitsAndBytesConfig
    tok = AutoTokenizer.from_pretrained(BASE)
    quant = BitsAndBytesConfig(load_in_4bit=True, bnb_4bit_quant_type="nf4", bnb_4bit_compute_dtype=torch.bfloat16, bnb_4bit_use_double_quant=True)
    model = AutoModelForCausalLM.from_pretrained(BASE, quantization_config=quant, dtype=torch.bfloat16, device_map={"": 0})
    if adapter:
        from peft import PeftModel
        model = PeftModel.from_pretrained(model, adapter)
    return tok, model


def prompt(tok, item: dict) -> str:
    question = understanding_try.ALONE.format(context=item["context"], narration=item["narration"])
    return tok.apply_chat_template([{"role": "user", "content": question}], tokenize=False, add_generation_prompt=True, enable_thinking=False)


def answer(movement: str) -> str:
    return json.dumps({"movement": movement}) + "<|im_end|>"


def examples(tok, rows: list) -> list:
    out = []
    for r in rows:
        p = tok(prompt(tok, r), add_special_tokens=False)["input_ids"]
        a = tok(answer(r["movement"]), add_special_tokens=False)["input_ids"]
        ids = (p + a)[:MAX_LEN]
        labels = ([-100] * len(p) + a)[:MAX_LEN]
        out.append((ids, labels))
    return out


def train(steps: int = 0, epochs: int = 2, accumulate: int = 8, rate: float = 2e-4, data_file: str = "", name: str = "") -> str:
    from peft import LoraConfig, get_peft_model, prepare_model_for_kbit_training
    rows = [json.loads(line) for line in pathlib.Path(data_file or OUT / "reader_train.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    random.Random(1).shuffle(rows)
    held = rows[:len(rows) // 10]
    rows = rows[len(rows) // 10:]
    # The rarer movements repeated, so "travelling on" (60% of what was labelled) isn't the safe guess.
    counts = {m: sum(r["movement"] == m for r in rows) for m in understanding_try.MOVES}
    rows = [r for r in rows for _ in range(min(4, max(1, round(EACH / max(1, counts[r["movement"]])))))]
    print("training on", {m: sum(r["movement"] == m for r in rows) for m in understanding_try.MOVES})
    tok, model = load()
    model = prepare_model_for_kbit_training(model, use_gradient_checkpointing=True)
    model = get_peft_model(model, LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05, target_modules="all-linear", task_type="CAUSAL_LM"))
    model.print_trainable_parameters()
    data = examples(tok, rows)
    optim = torch.optim.AdamW([p for p in model.parameters() if p.requires_grad], lr=rate)
    model.train()
    done, started, losses = 0, time.time(), []
    total = steps or epochs * len(data)
    for epoch in range(epochs if not steps else 1):
        random.Random(10 + epoch).shuffle(data)
        for ids, labels in data[:steps or None]:
            out = model(input_ids=torch.tensor([ids], device=0), labels=torch.tensor([labels], device=0))
            (out.loss / accumulate).backward()
            losses.append(out.loss.item())
            done += 1
            if done % accumulate == 0:
                optim.step()
                optim.zero_grad()
            if done % 50 == 0 or steps:
                print("step %d of %d, loss %.3f (last 50), %.1f s a step, card %.1f GB" % (
                    done, total, sum(losses[-50:]) / len(losses[-50:]), (time.time() - started) / done, torch.cuda.max_memory_allocated() / 1e9), flush=True)
    if steps:
        return ""
    where = OUT / ("reader_lora_%s%s" % (time.strftime("%Y-%m-%d_%H-%M"), "_" + name if name else ""))
    model.save_pretrained(where)
    (where / "held_back.json").write_text(json.dumps(held, indent=1), encoding="utf-8")
    print("saved", where, "in %.0f min" % ((time.time() - started) / 60))
    return str(where)


def ask(tok, model, item: dict) -> dict:
    ids = tok(prompt(tok, item), return_tensors="pt", add_special_tokens=False).to(0)
    with torch.no_grad():
        out = model.generate(**ids, max_new_tokens=24, do_sample=False)
    text = tok.decode(out[0][ids["input_ids"].shape[1]:], skip_special_tokens=True)
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        return {"movement": "no answer: %s" % text[:40]}


def exam(adapter: str, label: str) -> None:
    tok, model = load(adapter)
    model.eval()
    items = understanding_try.narrations()
    answers, times = {}, []
    for it in items:
        started = time.time()
        answers[it["id"]] = [ask(tok, model, it)]
        times.append(time.time() - started)
    result = understanding_try.score(items, answers)
    summary = {"label": label, "when": time.strftime("%Y-%m-%d %H:%M"), "right": result["right"], "of": result["of"],
               "pct": round(100 * result["right"] / max(1, result["of"]), 1), "ends_pct": round(100 * result["ends_right"] / max(1, result["of"]), 1),
               "wrongly_there": 0, "median_s": round(sorted(times)[len(times) // 2], 2)}
    if adapter and (pathlib.Path(adapter) / "held_back.json").exists():
        held = json.loads((pathlib.Path(adapter) / "held_back.json").read_text(encoding="utf-8"))
        agree = sum(ask(tok, model, h).get("movement") == h["movement"] for h in held)
        summary["held_back_agree"] = "%d of %d" % (agree, len(held))
    with (understanding_try.OUT / "history.jsonl").open("a", encoding="utf-8") as h:
        h.write(json.dumps(summary) + "\n")
    print(json.dumps(summary))
    for row in result["rows"]:
        if not row["ok"]:
            print("  wrong:", row["id"], "meant", row["meant"], "said", row["said"])


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("what", choices=["smoke", "train", "exam"])
    p.add_argument("--adapter", default="")
    p.add_argument("--label", default="")
    p.add_argument("--epochs", type=int, default=2)
    p.add_argument("--data", default="", help="a .jsonl of {context, narration, movement} (default: Claude's labels, reports/train/reader_train.jsonl)")
    p.add_argument("--name", default="", help="added to the adapter's folder name")
    a = p.parse_args()
    if a.what == "smoke":
        train(steps=6, accumulate=2)
        print("smoke ok")
    elif a.what == "train":
        train(epochs=a.epochs, data_file=a.data, name=a.name)
    else:
        exam(a.adapter, a.label or ("qwen3.5-4b hf trained" if a.adapter else "qwen3.5-4b hf untrained"))


if __name__ == "__main__":
    main()
    import backup  # what can't be remade, to the private backup
    backup.run()
