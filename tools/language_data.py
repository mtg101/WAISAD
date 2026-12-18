"""Answers in the language to train our own storyteller on (plan: "Now: our own storyteller").

Picks narrations like play (the old game's overnight self-play, already kept apart from the test
narrations by tools/reader_data.py), leaves out anything close to the language bench's narrations
(data/language_narrations.json: the exam stays unseen), and writes them in chunks for Claude agents
to answer blind, each from the game's own question (the draft the game asks with, d24) and its
schema. `--join` reads the answers back, checks each (it fits the schema; nothing is both a thing
and scattered; where it ends agrees with the movement Claude labelled for our reader, where there
is one) and writes reports/train/language/train.jsonl: {id, prompt, answer} per answer that passed.

    python tools/language_data.py make --count 1200 --chunk 80
    python tools/language_data.py join
"""

import argparse
import json
import pathlib
import random
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import language_try  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
TRAIN = ROOT / "reports" / "train"
OUT = TRAIN / "language"
DRAFT = "d24"  # the game's question (draft 19 with which side is the depth said)
CLOSE = 0.5  # word overlap with a bench narration at which one's left out
# How the old game's self-play said the traveller went, as the language's "riding" says it.
RIDING = {"by road": "in a horse-drawn carriage", "on foot": "on foot", "by river": "in a boat on the river",
          "by sea": "aboard a ship", "by rail": "on a train"}
# The movement Claude labelled for our reader, and where it leaves the traveller.
# (As the bench says them: language_try._ends.)
ENDS = {"arriving": "at a place", "staying": "at a place", "leaving": "on the way", "travelling on": "on the way"}


def words(text: str) -> set:
    return set(re.findall(r"[a-z']+", text.lower()))


def pool() -> list:
    """The self-play narrations, with where, when, the weather and the ride the question needs."""
    items = []
    for name in ("reader_items.json", "reader_items_more.json"):
        for it in json.loads((TRAIN / name).read_text(encoding="utf-8")):
            m = re.match(r"(.*), travelling (.*?); it is (\w+), and the weather is (\w+)\.$", it["context"])
            if m and m.group(2) in RIDING:
                items.append({"id": it["id"], "narration": it["narration"], "where": m.group(1), "riding": RIDING[m.group(2)],
                              "time": m.group(3), "weather": m.group(4)})
    return items


def labels() -> dict:
    found = {}
    for path in TRAIN.glob("labels_*.json"):
        found.update(json.loads(path.read_text(encoding="utf-8")))
    return found


def make(count: int, chunk: int, seed: int) -> None:
    bench = [words(n["narration"]) for n in language_try.narrations()]

    def close(text):
        w = words(text)
        return any(len(w & b) / max(1, min(len(w), len(b))) >= CLOSE for b in bench)

    items = [it for it in pool() if not close(it["narration"])]
    apart = len(items)
    random.Random(seed).shuffle(items)
    items = items[:count]
    OUT.mkdir(parents=True, exist_ok=True)
    lang = language_try.draft(DRAFT)
    for k in range(0, len(items), chunk):
        part = {"instructions": lang.INSTRUCTIONS, "schema": lang.schema(True), "items": items[k:k + chunk]}
        (OUT / ("to_answer_%02d.json" % (k // chunk))).write_text(json.dumps(part, indent=1), encoding="utf-8")
    (OUT / "items.json").write_text(json.dumps(items, indent=1), encoding="utf-8")
    print("%d narrations (of %d not close to the bench) in %d chunks in %s" % (len(items), apart, -(-len(items) // chunk), OUT))


def fits(value, schema: dict, path: str = "$") -> list:
    """Where a value doesn't fit the schema (the parts of JSON Schema the language uses)."""
    kind = schema.get("type")
    types = {"object": dict, "array": list, "string": str, "boolean": bool, "integer": int, "number": (int, float)}
    if kind and not isinstance(value, types[kind]) or (kind in ("integer", "number") and isinstance(value, bool)):
        return ["%s: not %s" % (path, kind)]
    if "enum" in schema and value not in schema["enum"]:
        return ["%s: %r not one of the enum" % (path, value)]
    problems = []
    if kind == "object":
        props = schema.get("properties", {})
        problems += ["%s: no %s" % (path, r) for r in schema.get("required", []) if r not in value]
        problems += ["%s: unexpected %s" % (path, k) for k in value if k not in props]
        for k, v in value.items():
            if k in props:
                problems += fits(v, props[k], "%s.%s" % (path, k))
    if kind == "array" and "items" in schema:
        for i, v in enumerate(value):
            problems += fits(v, schema["items"], "%s[%d]" % (path, i))
    return problems


def _lies_unclear(ans: dict) -> list:
    """A long thing with its length as its width, facing across the way: draft 24 says a long thing's
    length is its depth, so which way it lies is unclear (written before that was said)."""
    found = []
    for t in ans.get("things", []):
        size = t.get("size_m") or []
        if len(size) >= 2 and size[0] >= 10 and size[0] >= 4 * max(0.1, size[1]):
            turned = abs((t.get("facing_deg", 0) + 180) % 360 - 180)
            if 60 < turned < 120:
                found.append("%s lies unclearly (its length as width, facing across)" % t.get("what", "?"))
    return found


def join() -> None:
    lang = language_try.draft(DRAFT)
    schema = lang.schema(True)
    items = {it["id"]: it for it in json.loads((OUT / "items.json").read_text(encoding="utf-8"))}
    said = labels()
    answers = {}
    for path in sorted(OUT.glob("answers_*.json")):
        answers.update(json.loads(path.read_text(encoding="utf-8")))
    kept, failed = [], {}
    for key, ans in answers.items():
        if key not in items:
            continue
        it = items[key]
        problems = fits(ans, schema)
        if not problems:
            # The bench's checks that need no expectations (nothing both a thing and scattered, and so on).
            problems = language_try.check({**it, "expect": {"ends": language_try._ends(ans.get("ends"))}}, ans)
        if not problems:
            problems = _lies_unclear(ans)
        movement = said.get(key)
        if not problems and movement in ENDS and language_try._ends(ans.get("ends")) != ENDS[movement]:
            problems = ["ends %s, but labelled %s" % (ans.get("ends"), movement)]
        if problems:
            failed[key] = problems
            continue
        kept.append({"id": key, "prompt": lang.INSTRUCTIONS.format(**it), "answer": ans})
    with (OUT / "train.jsonl").open("w", encoding="utf-8") as f:
        for row in kept:
            f.write(json.dumps(row) + "\n")
    (OUT / "failed.json").write_text(json.dumps(failed, indent=1), encoding="utf-8")
    print("%d answered of %d; %d kept, %d failed (failed.json); missing: %d" % (len(answers), len(items), len(kept), len(failed), len(items) - len(answers)))


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("step", choices=["make", "join"])
    p.add_argument("--count", type=int, default=1200)
    p.add_argument("--chunk", type=int, default=80)
    p.add_argument("--seed", type=int, default=18)
    a = p.parse_args()
    if a.step == "make":
        make(a.count, a.chunk, a.seed)
    else:
        join()


if __name__ == "__main__":
    main()
