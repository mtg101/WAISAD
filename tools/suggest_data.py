"""Suggestion sets for our own storyteller to learn from (plan: "Now: our own storyteller").

The game asks the storyteller for suggestions of what to say next (scripts/narration/suggestions.gd):
four on the way, eight stopped at a place. The 4B trained only on the language wrote some sets
with "none" in them, so Claude writes good sets, word for word to the game's own question, and the
4B learns them beside its language answers (tools/language_train.py).

Where the traveller is comes from the language's training answers (reports/train/language/
train.jsonl, Claude's): one that goes on is a situation on the way; one that stops at a place is a
situation there, with the things the answer put round it (some with the things left unknown, as
when a place's name has changed). A few have nothing said yet.

    python tools/suggest_data.py make      # -> reports/train/suggest/to_answer_NN.json (40 each)
    (Claude agents write answers_NN.json: [{"id", "answer": {kind: text}}])
    python tools/suggest_data.py join      # the game's checks -> train.jsonl {id, messages, answer}
    python tools/suggest_data.py try --model waisad-storyteller   # the held-back tenth, asked and checked
"""

import argparse
import json
import pathlib
import random
import subprocess
import sys
import time
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
LANGUAGE = ROOT / "reports" / "train" / "language"
OUT = ROOT / "reports" / "train" / "suggest"
CHUNK = 40
START = 10  # with nothing said yet


def godot() -> str:
    return (ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip()


def asked(items: list) -> list:
    """Each context's question (and an answer's problems), as the game makes them."""
    OUT.mkdir(parents=True, exist_ok=True)
    src, dst = OUT / "_contexts.json", OUT / "_asked.json"
    src.write_text(json.dumps(items), encoding="utf-8")
    subprocess.run([godot(), "--headless", "--path", str(ROOT), "-s", "tools/suggest_prompts.gd", "--",
                    "--contexts=" + str(src), "--out=" + str(dst)], cwd=ROOT, check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return json.loads(dst.read_text(encoding="utf-8"))


def situations(way: int, place: int, seed: int) -> list:
    items = {it["id"]: it for it in json.loads((LANGUAGE / "items.json").read_text(encoding="utf-8"))}
    rows = [json.loads(line) for line in (LANGUAGE / "train.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    rnd = random.Random(seed)
    rnd.shuffle(rows)
    going, stopped = [], []
    for r in rows:
        it, ans = items[r["id"]], r["answer"]
        context = {"time_of_day": it["time"], "weather": it["weather"], "travel_mode": ans.get("riding") or it["riding"], "recent": [it["narration"]]}
        if ans.get("ends") == "stopped or staying" and str(ans.get("place", "")).strip():
            things = []
            for t in ans.get("things", []):
                if t.get("what") and t["what"] not in things:
                    things.append(t["what"])
            context.update({"here": True, "where": ans["place"], "place": "at %s, looking round" % ans["place"]})
            if things and rnd.random() < 0.8:
                context["things"] = things
                if len(things) > 2 and rnd.random() < 0.3:
                    context["been_to"] = [rnd.choice(things)]
            stopped.append({"id": "s_" + r["id"], "context": context})
        elif ans.get("ends") == "still travelling":
            context["where"] = "on the way"
            going.append({"id": "s_" + r["id"], "context": context})
    out = going[:way] + stopped[:place]
    for k in range(START):
        it = items[rows[-1 - k]["id"]]
        out.append({"id": "s_start%02d" % k, "context": {"time_of_day": it["time"], "weather": it["weather"], "travel_mode": it["riding"], "recent": []}})
    rnd.shuffle(out)
    return out


def make(way: int, place: int, seed: int) -> None:
    chosen = situations(way, place, seed)
    rows = asked(chosen)
    contexts = {c["id"]: c["context"] for c in chosen}
    for k in range(0, len(rows), CHUNK):
        part = [{"id": r["id"], "kinds": r["kinds"], "system": r["messages"][0]["content"], "user": r["messages"][1]["content"]} for r in rows[k:k + CHUNK]]
        (OUT / ("to_answer_%02d.json" % (k // CHUNK))).write_text(json.dumps(part, indent=1), encoding="utf-8")
    (OUT / "situations.json").write_text(json.dumps(contexts, indent=1), encoding="utf-8")
    print("%d situations (%d at a place) in %d chunks in %s" % (len(rows), sum(r["here"] for r in rows), -(-len(rows) // CHUNK), OUT))


def join() -> None:
    contexts = json.loads((OUT / "situations.json").read_text(encoding="utf-8"))
    answers = {}
    for path in sorted(OUT.glob("answers_*.json")):
        for a in json.loads(path.read_text(encoding="utf-8")):
            answers[a["id"]] = a["answer"]
    rows = asked([{"id": k, "context": contexts[k], "answer": v} for k, v in answers.items() if k in contexts])
    kept, failed = [], []
    for r in rows:
        if r["problems"]:
            failed.append({"id": r["id"], "problems": r["problems"], "answer": answers[r["id"]]})
            continue
        kept.append({"id": r["id"], "messages": r["messages"], "answer": {k: answers[r["id"]][k] for k in r["kinds"]}})
    (OUT / "train.jsonl").write_text("".join(json.dumps(k) + "\n" for k in kept), encoding="utf-8")
    (OUT / "failed.json").write_text(json.dumps(failed, indent=1), encoding="utf-8")
    print("%d answered of %d; %d kept, %d failed the game's checks (failed.json)" % (len(answers), len(contexts), len(kept), len(failed)))


def held_back() -> list:
    """The tenth tools/language_train.py holds back (the same shuffle)."""
    sets = [json.loads(line) for line in (OUT / "train.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    random.Random(1).shuffle(sets)
    return sets[:len(sets) // 10]


def ask(model: str, messages: list, schema: dict, seed: int) -> tuple:
    body = {"model": model, "messages": messages, "format": schema, "think": False, "stream": False,
            "options": {"temperature": 0.7, "seed": seed, "num_predict": 600}}
    started = time.time()
    req = urllib.request.Request("http://127.0.0.1:11434/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        text = json.loads(r.read())["message"]["content"]
    try:
        return json.loads(text), time.time() - started
    except ValueError:
        return {}, time.time() - started


def try_model(model: str, seeds: int) -> None:
    contexts = json.loads((OUT / "situations.json").read_text(encoding="utf-8"))
    held = held_back()
    schemas = {r["id"]: r["schema"] for r in asked([{"id": h["id"], "context": contexts[h["id"]]} for h in held])}
    got, took = [], []
    for seed in range(1, seeds + 1):
        for h in held:
            answer, s = ask(model, h["messages"], schemas[h["id"]], seed)
            took.append(s)
            got.append({"id": h["id"], "seed": seed, "context": contexts[h["id"]], "answer": answer})
    rows = asked(got)
    clean = sum(1 for r in rows if not r["problems"])
    empty = sum(1 for g in got for v in g["answer"].values() if len(str(v).split()) < 3)
    out = {"model": model, "when": time.strftime("%Y-%m-%d %H:%M"), "sets": len(rows), "clean": clean, "short_or_none": empty,
           "median_s": round(sorted(took)[len(took) // 2], 1), "runs": [dict(g, problems=r["problems"]) for g, r in zip(got, rows)]}
    (OUT / ("try_%s.json" % model.replace(":", "_").replace("/", "_"))).write_text(json.dumps(out, indent=1), encoding="utf-8")
    with (OUT / "history.jsonl").open("a", encoding="utf-8") as f:
        f.write(json.dumps({k: v for k, v in out.items() if k != "runs"}) + "\n")
    print("%s: %d of %d sets pass the game's checks; %d suggestions under 3 words; median %.1f s" % (model, clean, len(rows), empty, out["median_s"]))


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("what", choices=["make", "join", "try"])
    p.add_argument("--model", default="waisad-storyteller")
    p.add_argument("--seeds", type=int, default=2)
    p.add_argument("--way", type=int, default=160)
    p.add_argument("--place", type=int, default=160)
    p.add_argument("--seed", type=int, default=19)
    a = p.parse_args()
    if a.what == "make":
        make(a.way, a.place, a.seed)
    elif a.what == "join":
        join()
    else:
        try_model(a.model, a.seeds)


if __name__ == "__main__":
    sys.exit(main())
