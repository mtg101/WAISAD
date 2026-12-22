"""Answers in the language to train our own storyteller on (plan: "Then: the retrain", getting ready).

Narrations from three places, each with what the game asks with it (where, the ride, the time, the
weather; the places been to and what's already round the traveller, when there are some):
  - the old game's overnight self-play (reports/train/reader_items*.json, kept apart from the test
    narrations by tools/reader_data.py);
  - the play logs: every reading the game has logged with what it was asked (`language`'s `asked`,
    from 20 Dec), so each playtest and long run feeds the next training;
  - written ones (reports/train/language_d41/written.json, Claude's): narrations for what the
    storyteller gets wrong (going back, arriving back, a plain opening, the sides unlike the way).
Anything close to an exam's narrations is left out (the language bench, the expected try-out and
the tests: data/language_narrations.json, data/expected_narrations.json, data/test_narrations.json).
`make` writes them in chunks for Claude agents to answer blind, from the game's own question (DRAFT,
the draft the game asks with) and its schema; an item with things round it carries its own whole
question, since its field guide lists them. `join` reads the answers back, checks each (it fits its
own schema; the bench's checks that need no expectations; the new parts: ways meeting the way, the
grounds' stretches, the ride's size, scattered heights, a place's name, back at a place been to;
where it ends agrees with the movement Claude labelled for our reader, where there is one) and
writes reports/train/language_d41/train.jsonl: {id, prompt, answer, around} per answer that passed.

    python tools/language_data.py make --count 1200 --chunk 40
    python tools/language_data.py make --more      # the play logs' new narrations added, the rest kept
    python tools/language_data.py join
"""

import argparse
import collections
import json
import math
import pathlib
import random
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import language_try  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
TRAIN = ROOT / "reports" / "train"
DRAFT = "d47"  # the game's question (scripts/narration/language.gd, on paper in tests/data/language_prompt_d47.txt)
OUT = TRAIN / ("language_" + DRAFT)  # (draft 24's answers stay in reports/train/language)
WRITTEN = OUT / "written.json"
LOGS = ROOT / "logs"
EXAMS = ("language_narrations.json", "expected_narrations.json", "test_narrations.json")  # list-check: not content (the exams' files)
CLOSE = 0.45  # how alike to an exam's narration one can be before it's left out: the words shared, each weighed by how rare it is
#               among all the narrations, of the longer one's (judged by eye 20 Dec on Claude's written ones: at 0.45 the near-copies
#               go, "A light comes on in the inn's window" 0.80, "The windmill's sails start turning" 0.47; "Let's go back to Thornbury"
#               0.39 stays; plain word counts left out 3,548 of 4,283, or by the longer one's, every "back to <somewhere>")
# How the old game's self-play said the traveller went, as the language's "riding" says it.
RIDING = {"by road": "in a horse-drawn carriage", "on foot": "on foot", "by river": "in a boat on the river",
          "by sea": "aboard a ship", "by rail": "on a train"}
# The movement Claude labelled for our reader, and where it leaves the traveller.
# (As the bench says them: language_try._ends.)
ENDS = {"arriving": "at a place", "staying": "at a place", "leaving": "on the way", "travelling on": "on the way"}
ANGLES = (10, 170)  # a way meeting the way turns this far from the way ahead (draft 40's guide)
ROUND_MARK = "(one of this item's already_there_choices, word for word)"
ASKED = ("narration", "where", "riding", "time", "weather", "been", "pointed", "around")  # list-check: not content (the question's fields)


def words(text: str) -> set:
    return set(re.findall(r"[a-z']+", text.lower()))


def exams() -> list:
    """Every exam's narrations, as word sets."""
    found = []
    for name in EXAMS:
        data = json.loads((ROOT / "data" / name).read_text(encoding="utf-8"))
        for n in data.get("narrations", []) if isinstance(data, dict) else data:
            text = n.get("narration", n.get("text", "")) if isinstance(n, dict) else str(n)
            if text:
                found.append(words(text))
    return found


def self_play() -> list:
    """The self-play narrations, with where, when, the weather and the ride the question needs."""
    items = []
    for name in ("reader_items.json", "reader_items_more.json"):
        for it in json.loads((TRAIN / name).read_text(encoding="utf-8")):
            m = re.match(r"(.*), travelling (.*?); it is (\w+), and the weather is (\w+)\.$", it["context"])
            if m and m.group(2) in RIDING:
                items.append({"id": it["id"], "narration": it["narration"], "where": m.group(1), "riding": RIDING[m.group(2)],
                              "time": m.group(3), "weather": m.group(4), "from": "self-play"})
    return items


def played(folder: pathlib.Path = LOGS) -> list:
    """Every reading the play logs hold with what it was asked (from 20 Dec), the fake AI's left out."""
    items = []
    for path in sorted(folder.glob("run_*.jsonl")):
        fake = False
        for k, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines()):
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                continue
            if event.get("event") == "scene_game":
                fake = bool(event.get("fake"))
            asked = event.get("asked")
            if event.get("event") == "language" and isinstance(asked, dict) and asked.get("narration") and not fake:
                items.append({"id": "%s_%d" % (path.stem, k), **{f: asked[f] for f in ASKED if f in asked}, "from": "play"})
    return items


def written() -> list:
    """Claude's narrations for what the storyteller gets wrong ([] till there are some)."""
    if not WRITTEN.exists():
        return []
    return [{**it, "from": "written"} for it in json.loads(WRITTEN.read_text(encoding="utf-8"))]


def pick(count: int, seed: int, sources: tuple = ()) -> tuple:
    """The narrations to answer: every written and played one, then self-play to make up the count;
    none close to an exam's, none twice. (items, how many were left out as close to an exam)."""
    bench = exams()
    written_items, played_items, self_items = sources or (written(), played(), self_play())
    every = [words(it["narration"]) for it in written_items + played_items + self_items] + bench
    seen_in = collections.Counter(w for said in every for w in said)

    def rare(ws):
        return sum(math.log(len(every) / (1 + seen_in[w])) for w in ws)

    weighed = [(b, rare(b)) for b in bench]

    def close(text):
        w = words(text)
        mine = rare(w)
        return any(rare(w & b) / max(1e-9, mine, theirs) >= CLOSE for b, theirs in weighed)

    random.Random(seed).shuffle(self_items)
    seen, items, left_out = set(), [], 0
    for it in written_items + played_items + self_items:
        key = " ".join(sorted(words(it["narration"])))
        if key in seen:
            continue
        seen.add(key)
        if close(it["narration"]):
            left_out += 1
            continue
        items.append(it)
    return items[:count], left_out


def make(count: int, chunk: int, seed: int, more: bool = False) -> None:
    """more: keep the narrations and chunks already made (answers may be on the way) and add only new
    ones (the play logs' since), as chunks numbered after them."""
    had = json.loads((OUT / "items.json").read_text(encoding="utf-8")) if more and (OUT / "items.json").exists() else []
    if had:
        known = {" ".join(sorted(words(it["narration"]))) for it in had}
        fresh, left_out = pick(10 ** 6, seed, ([], played(), []))
        new = [it for it in fresh if " ".join(sorted(words(it["narration"]))) not in known]
        items = had + new
    else:
        items, left_out = pick(count, seed)
        random.Random(seed).shuffle(items)
        new = items
    OUT.mkdir(parents=True, exist_ok=True)
    lang = language_try.draft(DRAFT)
    plain = [it for it in new if not it.get("around")]
    round_them = [it for it in new if it.get("around")]
    n = len(list(OUT.glob("to_answer_*.json"))) if had else 0
    first = n
    for group, own in ((plain, False), (round_them, True)):
        for k in range(0, len(group), chunk):
            part = {"how": "Answer each item with one JSON object fitting the schema, as the storyteller would: the instructions filled in with the item's fields."}
            # With things round them the guide lists them as already_there's choices: one template says so, each item has its own list.
            mark = [ROUND_MARK] if own else []
            part["instructions"] = lang.instructions(mark)
            part["schema"] = lang.schema(True, mark)
            part["items"] = [{"id": it["id"], **language_try._asked(it, lang), **({"already_there_choices": it["around"]} if own else {})}
                             for it in group[k:k + chunk]]
            (OUT / ("to_answer_%02d.json" % n)).write_text(json.dumps(part, indent=1), encoding="utf-8")
            n += 1
    (OUT / "items.json").write_text(json.dumps(items, indent=1), encoding="utf-8")
    kinds = {f: sum(1 for it in items if it["from"] == f) for f in ("written", "play", "self-play")}
    print("%d narrations (%s; %d left out as close to an exam), %d new, %d of them with things round them, in chunks %d to %d in %s"
          % (len(items), ", ".join("%d %s" % (v, k) for k, v in kinds.items()), left_out, len(new), len(round_them), first, n - 1, OUT))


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


def new_parts(item: dict, ans: dict) -> list:
    """The parts drafts 25 to 41 added, checked as the try-outs check them."""
    problems = []
    stretches = len(ans.get("stretches", []))
    for w in ans.get("side_ways", []):
        if not ANGLES[0] <= w.get("angle_deg", 0) <= ANGLES[1]:
            problems.append("%s meets the way at %s degrees (not %d to %d)" % (w.get("what"), w.get("angle_deg"), *ANGLES))
        if not 0 <= w.get("stretch", 0) < max(1, stretches):
            problems.append("%s on stretch %s of %d" % (w.get("what"), w.get("stretch"), stretches))
    for g in ans.get("ground", []):
        if g.get("stretch", -1) >= stretches:
            problems.append("ground beside stretch %s of %d" % (g.get("stretch"), stretches))
        for s in g.get("scatter", []):
            if s.get("height_m", 1) <= 0:
                problems.append("%s scattered %s m tall" % (s.get("what"), s.get("height_m")))
    if ans.get("riding_size_m") and len(ans["riding_size_m"]) != 3:
        problems.append("the ride's size isn't width, length, height")
    place = str(ans.get("place", "")).strip()
    if ans.get("somewhere_new") and (not place or place[0] != place[0].upper() or place.lower().split()[0] in ("a", "an", "the")):
        problems.append("place %r is no name" % place)
    been = [str(p.get("called", "")).lower() for p in item.get("been", [])]
    if place and place.lower() in been and ans.get("somewhere_new"):
        problems.append("somewhere new, though %s is a place been to" % place)
    if not str((ans.get("heard") or {}).get("around", "")).strip():
        problems.append("nothing heard round them")
    return problems


def join() -> None:
    lang = language_try.draft(DRAFT)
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
        problems = fits(ans, language_try._schema(lang, it, True))
        if not problems:
            # The bench's checks that need no expectations (nothing both a thing and scattered, and so on).
            problems = language_try.check({**it, "expect": {"ends": language_try._ends(ans.get("ends"))}}, ans)
        if not problems:
            problems = new_parts(it, ans)
        movement = said.get(key)
        if not problems and movement in ENDS and language_try._ends(ans.get("ends")) != ENDS[movement]:
            problems = ["ends %s, but labelled %s" % (ans.get("ends"), movement)]
        if problems:
            failed[key] = problems
            continue
        kept.append({"id": key, "prompt": language_try._prompt(lang, it), "answer": ans, "around": it.get("around", [])})
    with (OUT / "train.jsonl").open("w", encoding="utf-8") as f:
        for row in kept:
            f.write(json.dumps(row) + "\n")
    (OUT / "failed.json").write_text(json.dumps(failed, indent=1), encoding="utf-8")
    print("%d answered of %d; %d kept, %d failed (failed.json); missing: %d" % (len(answers), len(items), len(kept), len(failed), len(items) - len(answers)))


def labels() -> dict:
    found = {}
    for path in sorted(TRAIN.glob("labels_*.json"), key=lambda p: ("relabel" in p.name, p.name)):  # relabels last: they put earlier ones right
        found.update(json.loads(path.read_text(encoding="utf-8")))
    return found


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("step", choices=["make", "join"])
    p.add_argument("--count", type=int, default=1200)
    p.add_argument("--chunk", type=int, default=40)
    p.add_argument("--seed", type=int, default=18)
    p.add_argument("--more", action="store_true", help="make: keep what's made, add the play logs' new narrations")
    a = p.parse_args()
    if a.step == "make":
        make(a.count, a.chunk, a.seed, a.more)
    else:
        join()


if __name__ == "__main__":
    main()
