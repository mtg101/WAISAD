"""Narrations to train our own reader on (plan: "Our own reader, trained").

Picks narrations the old game's overnight autoplays said (logs/run_*.jsonl, with where the
traveller was at the time), leaves out anything close to a test narration (the exam stays
unseen), and writes them in chunks for blind labelling: each labeller reads the question
tools/understanding_try.py asks (ALONE: what the narration makes happen) and answers with one
movement. The labels come back as reports/train/labels_<n>.json ({id: movement}); `--join`
puts them together with the narrations as reports/train/reader_train.jsonl.

    python tools/reader_data.py --count 1500 --chunks 6
    python tools/reader_data.py --join

--set NAME makes another batch beside the first (its own files: reader_items_NAME.json,
to_label_NAME_<n>.json, labels_NAME_<n>.json, reader_train_NAME.jsonl), leaving out every
narration an earlier batch chose, so a night's training isn't changed under it.
"""

import argparse
import glob
import json
import pathlib
import random
import re

import understanding_try

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "train"
CLOSE = 0.5  # word overlap with a test narration at which one's left out


def words(text: str) -> set:
    return set(re.findall(r"[a-z']+", text.lower()))


def context(state: dict) -> str:
    """Where the traveller is, said as the understanding test says it."""
    where = state.get("where") or "on the road"
    at_place = not where.startswith("on the road")
    mode = state.get("travel_mode") or ("on foot" if at_place else "road")
    return "%s, travelling %s; it is %s, and the weather is %s." % (
        where, mode if mode == "on foot" else "by " + mode, state.get("time_of_day", "day"), state.get("weather", "clear"))


def logged() -> list:
    found = {}
    for path in sorted(glob.glob(str(ROOT / "logs" / "run_*.jsonl"))):
        for line in open(path, encoding="utf-8", errors="replace"):
            try:
                d = json.loads(line)
            except json.JSONDecodeError:
                continue
            said = d.get("said")
            if d.get("event") == "sent" and isinstance(said, str) and 3 <= len(said.strip()) <= 400:
                key = said.strip().lower()
                found.setdefault(key, {"narration": said.strip(), "context": context(d.get("state", {}))})
    return list(found.values())


def unseen(items: list) -> list:
    tests = [words(t["narration"]) for t in understanding_try.narrations()]
    data = json.loads((ROOT / "data" / "test_narrations.json").read_text(encoding="utf-8"))
    tests += [words(n["narration"]) for n in data["narrations"]]
    out = []
    for it in items:
        w = words(it["narration"])
        # Alike as a whole, or holding most of a test narration's words (a long one with a test's inside it).
        if w and all(len(w & t) / len(w | t) < CLOSE and len(w & t) / len(t) < 0.8 for t in tests if t):
            out.append(it)
    return out


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--count", type=int, default=1500)
    p.add_argument("--chunks", type=int, default=6)
    p.add_argument("--join", action="store_true")
    p.add_argument("--set", default="")
    a = p.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    tag = "_" + a.set if a.set else ""
    if a.join:
        items = {it["id"]: it for it in json.loads((OUT / ("reader_items%s.json" % tag)).read_text(encoding="utf-8"))}
        rows = []
        for path in sorted(OUT.glob("labels%s_*.json" % tag)):
            for key, move in json.loads(path.read_text(encoding="utf-8")).items():
                if key in items and move in understanding_try.MOVES:
                    rows.append(dict(items[key], movement=move))
        with (OUT / ("reader_train%s.jsonl" % tag)).open("w", encoding="utf-8") as f:
            for r in rows:
                f.write(json.dumps(r) + "\n")
        counts = {m: sum(r["movement"] == m for r in rows) for m in understanding_try.MOVES}
        print("%d labelled of %d: %s" % (len(rows), len(items), counts))
        return
    everything = logged()
    earlier = set()
    for path in OUT.glob("reader_items*.json"):
        if path.name != "reader_items%s.json" % tag:
            earlier |= {it["narration"].lower() for it in json.loads(path.read_text(encoding="utf-8"))}
    kept = [it for it in unseen(everything) if it["narration"].lower() not in earlier]
    random.Random(1).shuffle(kept)
    at_place = [it for it in kept if not it["context"].startswith("on the road")]
    on_road = [it for it in kept if it["context"].startswith("on the road")]
    half = a.count // 2
    chosen = at_place[:half] + on_road[:a.count - min(half, len(at_place))]
    if a.set:  # a later batch: short of one kind, the other fills it up (the first batch stays as it was made)
        rest = [it for it in at_place + on_road if it not in chosen]
        chosen += rest[:a.count - len(chosen)]
    random.Random(2).shuffle(chosen)
    for i, it in enumerate(chosen):
        it["id"] = "%s%04d" % (a.set[:1] or "r", i)
    (OUT / ("reader_items%s.json" % tag)).write_text(json.dumps(chosen, indent=1), encoding="utf-8")
    size = -(-len(chosen) // a.chunks)
    for c in range(a.chunks):
        part = chosen[c * size:(c + 1) * size]
        (OUT / ("to_label%s_%d.json" % (tag, c))).write_text(json.dumps(part, indent=1), encoding="utf-8")
    print("%d logged, %d unlike the tests (%d at a place), %d chosen in %d chunks of %d" % (
        len(everything), len(kept), len(at_place), len(chosen), a.chunks, size))


if __name__ == "__main__":
    main()
