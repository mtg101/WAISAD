"""A tiny reader of what happens, from meanings alone (plan: "Our own reader, trained").

embeddinggemma (already in the game) turns where the traveller is and the narration into numbers
for their meaning; a small classifier, trained in seconds on the processor on the narrations
Claude labelled (reports/train/reader_train.jsonl), says the movement from those numbers. It works
nothing like the storyteller, so its mistakes should be other ones: a second opinion that costs
milliseconds and no room on the card. Examined on the understanding test's narrations, never
trained on, as the other readers are.

    .venv-train\\Scripts\\python tools/meaning_reader.py            # train, examine, report
    .venv-train\\Scripts\\python tools/meaning_reader.py --against "qwen3.5:9b alone q1"

--against names a run of tools/understanding_try.py (its saved answers): how often the two
disagree, and how often the 9B is right when they agree and when they don't.

Read, then decide: --readings TRAIN_RUN EXAM_RUN trains it on the storyteller's own readings (its
words for what happened, from two understanding_try runs: one on the labelled narrations, one on
the test) instead of the narrations, and decides from those.
--train FILE trains it on another labelled set (narrations written to a known answer);
--exam FILE examines it on one (how well it reads Claude's labels, or the written ones).
--save PATH (data/meaning_reader.json for the game) trains it again on every labelled narration, none
held back, and saves its numbers with what the game needs to use them (scripts/narration/meaning_reader.gd).
"""

import argparse
import json
import pathlib
import random
import sys
import time
import urllib.error
import urllib.request

import torch

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import understanding_try  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
TRAIN = ROOT / "reports" / "train" / "reader_train.jsonl"
SERVER = "http://127.0.0.1:11434"
MODEL = "embeddinggemma"
PREFIX = "task: classification | query: "  # embeddinggemma's own, from its model card


def embed(texts: list) -> torch.Tensor:
    out = []
    for i in range(0, len(texts), 64):
        body = {"model": MODEL, "input": [PREFIX + t for t in texts[i:i + 64]]}
        for tries in range(4):  # Ollama now and then says 400 while it swaps models; the same texts go through later
            req = urllib.request.Request(SERVER + "/api/embed", json.dumps(body).encode(), {"Content-Type": "application/json"})
            try:
                with urllib.request.urlopen(req, timeout=120) as r:
                    out += json.loads(r.read())["embeddings"]
                break
            except urllib.error.HTTPError as e:
                print("embed refused (%d: %s), try %d of 4" % (e.code, e.read()[:200], tries + 1), flush=True)
                if tries == 3 or e.code != 400:
                    raise
                time.sleep(10)
    return torch.tensor(out)


def features(items: list) -> torch.Tensor:
    """Where the traveller is and what was said, each as its own meaning, side by side."""
    return torch.cat([embed([it["context"] for it in items]), embed([it["narration"] for it in items])], dim=1)


def fit(x: torch.Tensor, y: torch.Tensor, steps: int = 400) -> torch.nn.Module:
    torch.manual_seed(1)
    model = torch.nn.Linear(x.shape[1], len(understanding_try.MOVES))
    counts = torch.bincount(y, minlength=len(understanding_try.MOVES)).float()
    weights = counts.sum() / (len(counts) * counts.clamp(min=1))  # the rarer movements count for more
    optim = torch.optim.AdamW(model.parameters(), lr=0.01, weight_decay=0.01)
    for _ in range(steps):
        optim.zero_grad()
        loss = torch.nn.functional.cross_entropy(model(x), y, weight=weights)
        loss.backward()
        optim.step()
    return model


def saved_readings(run: str) -> dict:
    """{id: the storyteller's reading} from an understanding_try run (its first seed)."""
    path = understanding_try.OUT / ("%s.json" % run.replace(":", "_").replace("/", "_").replace(" ", "_"))
    out = {}
    for row in json.loads(path.read_text(encoding="utf-8"))["rows"]:
        out.setdefault(row["id"], row.get("reading", ""))
    return out


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--against", default="")
    p.add_argument("--readings", nargs=2, metavar=("TRAIN_RUN", "EXAM_RUN"))
    p.add_argument("--train", default="")
    p.add_argument("--exam", default="")
    p.add_argument("--label", default="meaning reader")
    p.add_argument("--save", default="")
    a = p.parse_args()
    started = time.time()
    rows = [json.loads(line) for line in pathlib.Path(a.train or TRAIN).read_text(encoding="utf-8").splitlines() if line.strip()]
    random.Random(1).shuffle(rows)
    held, rows = rows[:len(rows) // 10], rows[len(rows) // 10:]
    moves = understanding_try.MOVES
    items = understanding_try.labelled(a.exam) if a.exam else understanding_try.narrations()
    if a.readings:  # decide from the storyteller's words for it, not the narration's
        train_read, exam_read = saved_readings(a.readings[0]), saved_readings(a.readings[1])
        rows = [dict(r, narration=train_read[r["id"]]) for r in rows if train_read.get(r.get("id"))]
        held = [dict(r, narration=train_read[r["id"]]) for r in held if train_read.get(r.get("id"))]
        items = [dict(it, narration=exam_read[it["id"]]) for it in items if exam_read.get(it["id"])]
    model = fit(features(rows), torch.tensor([moves.index(r["movement"]) for r in rows]))
    with torch.no_grad():
        held_said = model(features(held)).argmax(1).tolist()
        t0 = time.time()
        said = model(features(items)).argmax(1).tolist()
        each_ms = 1000 * (time.time() - t0) / len(items)
    agree = sum(moves[s] == h["movement"] for s, h in zip(held_said, held))
    answers = {it["id"]: [{"movement": moves[s]}] for it, s in zip(items, said)}
    result = understanding_try.score(items, answers)
    summary = {"label": a.label, "when": time.strftime("%Y-%m-%d %H:%M"), "right": result["right"], "of": result["of"],
               "pct": round(100 * result["right"] / result["of"], 1), "ends_pct": round(100 * result["ends_right"] / result["of"], 1),
               "wrongly_there": 0, "median_s": round(each_ms / 1000, 3), "held_back_agree": "%d of %d" % (agree, len(held))}
    (understanding_try.OUT / ("%s.json" % a.label.replace(" ", "_"))).write_text(json.dumps({"summary": summary, "rows": result["rows"]}, indent=1), encoding="utf-8")
    with (understanding_try.OUT / "history.jsonl").open("a", encoding="utf-8") as h:
        h.write(json.dumps(summary) + "\n")
    print(json.dumps(summary), "in %.0f s all told" % (time.time() - started))
    for row in result["rows"]:
        if not row["ok"]:
            print("  wrong:", row["id"], "meant", row["meant"], "said", row["said"])
    if a.save:
        everything = rows + held
        whole = fit(features(everything), torch.tensor([moves.index(r["movement"]) for r in everything]))
        saved = {"what": "The meaning reader: tools/meaning_reader.py, trained on %d narrations labelled blind by Claude." % len(everything),
                 "model": MODEL, "prefix": PREFIX, "context": "where, travelling by what; it is when, and the weather is what.",
                 "moves": moves, "stops": understanding_try.STOPPED, "when": summary["when"], "exam": summary,
                 "bias": [round(b, 6) for b in whole.bias.tolist()], "weights": [[round(w, 6) for w in row] for row in whole.weight.tolist()]}
        pathlib.Path(a.save).write_text(json.dumps(saved, separators=(",", ":")), encoding="utf-8")
        print("saved to", a.save)
    if a.against:
        other = json.loads((understanding_try.OUT / ("%s.json" % a.against.replace(":", "_").replace("/", "_").replace(" ", "_"))).read_text(encoding="utf-8"))
        theirs = {r["id"]: r for r in other["rows"]}
        both = [(theirs[it["id"]], moves[s]) for it, s in zip(items, said) if it["id"] in theirs]
        same = [t for t, m in both if t["said"] == m]
        differ = [t for t, m in both if t["said"] != m]
        print("agree on %d of %d: %s right then; disagree on %d: %s right then" % (
            len(same), len(both), sum(t["ok"] for t in same), len(differ), sum(t["ok"] for t in differ)))


if __name__ == "__main__":
    main()
