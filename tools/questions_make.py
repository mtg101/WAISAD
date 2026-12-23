"""Every other question the storyteller's asked, for training beside the reading (plan: the night of 21 Dec).

From Claude's checked reading answers (reports/train/language_d41/train.jsonl), each other question is
built as the game asks it, by the game's own code (tools/questions_make.gd): a design and a picture
prompt for each thing, what's expected, a place name on arriving somewhere new, a stand-in for each
thing among the made things, a sound for each heard among the sounds. The shortlists come from the
game's embedder and cut-offs (embeddinggemma on the processor, SceneStandIns' and SceneSound's NEAR
and SHORTLIST). `make` writes a sample of each in chunks for Claude agents to answer blind; `join`
checks each answer (it fits its schema; a picture prompt that doesn't run away; a place name that's a
name), keeps at most SAME_MOST about the same words in each question, and writes reports/train/questions/<question>.jsonl: {id, messages, answer}, which
tools/language_train.py mixes in.

    python tools/questions_make.py make --per 10 --chunk 60      # a sample of each, one chunk
    python tools/questions_make.py make --per 0                  # only built.json (for tools/questions_score.py pick)
    python tools/questions_make.py join
"""

import argparse
import json
import math
import os
import pathlib
import random
import re
import subprocess
import sys
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import language_data  # noqa: E402
import name_try  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "train" / "questions"
KEPT = pathlib.Path(os.path.expandvars(r"%APPDATA%\Godot\app_userdata\WAISAD\made\kept.json"))
SOUNDS = ROOT / "assets" / "sounds" / "sounds.json"
PREFIX = "title: none | text: "  # embeddinggemma's "document", as OllamaBackend.EMBED_PREFIXES
SAME_MOST = 5  # answers kept about the same words in one question: every reading has its ride, so "in a horse-drawn carriage" came 97 times in 400 sound picks
PROMPT_MOST = 700  # characters: a picture prompt longer than this has run away (3 in the first playtest ran to 2,048 tokens)


def _const(path: str, name: str) -> float:
    return float(re.search(r"const %s := ([\d.]+)" % name, (ROOT / path).read_text(encoding="utf-8")).group(1))


STAND_IN = (_const("scripts/scene/scene_stand_ins.gd", "NEAR"), int(_const("scripts/scene/scene_stand_ins.gd", "SHORTLIST")))
SOUND = (_const("scripts/scene/scene_sound.gd", "NEAR"), int(_const("scripts/scene/scene_sound.gd", "SHORTLIST")))


def embed(texts: list) -> list:
    out = []
    for k in range(0, len(texts), 64):
        body = json.dumps({"model": "embeddinggemma", "input": [PREFIX + t for t in texts[k:k + 64]], "options": {"num_gpu": 0}}).encode()
        req = urllib.request.Request("http://127.0.0.1:11434/api/embed", body, {"Content-Type": "application/json"})
        out += json.loads(urllib.request.urlopen(req, timeout=300).read())["embeddings"]
    return out


def cosine(a: list, b: list) -> float:
    return sum(x * y for x, y in zip(a, b)) / (math.sqrt(sum(x * x for x in a)) * math.sqrt(sum(y * y for y in b)) or 1.0)


def shortlists(words: list, among: list, cut: tuple) -> dict:
    """{words: the nearest of among by meaning, nearest first, none further than the game's NEAR}; only words with any."""
    near_at, most = cut
    vectors = embed(sorted(set(among)) + sorted(set(words)))
    them = dict(zip(sorted(set(among)) + sorted(set(words)), vectors))
    found = {}
    for w in set(words):
        near = sorted(((cosine(them[w], them[a]), a) for a in set(among) if a != w), reverse=True)
        picked = [a for c, a in near if c >= near_at][:most]
        if picked:
            found[w] = picked
    return found


def answers() -> list:
    items = {it["id"]: it for it in json.loads((language_data.OUT / "items.json").read_text(encoding="utf-8"))}
    rows = [json.loads(line) for line in (language_data.OUT / "train.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    return [{"id": r["id"], "narration": items[r["id"]]["narration"], "answer": r["answer"]} for r in rows if r["id"] in items]


def make(per: int, chunk: int, seed: int) -> None:
    given = answers()
    things = [str(t.get("what", "")).strip() for a in given for t in a["answer"].get("things", []) if str(t.get("what", "")).strip()]
    heard = [str(w).strip() for a in given for w in list((a["answer"].get("heard") or {}).values()) + [a["answer"].get("riding", "")] if str(w).strip()]
    made = list(json.loads(KEPT.read_text(encoding="utf-8")).keys()) if KEPT.exists() else []
    sounds = [s["about"] for s in json.loads(SOUNDS.read_text(encoding="utf-8"))]
    stand = shortlists(things, made, STAND_IN) if made else {}
    sound = shortlists(heard, sounds, SOUND)
    for a in given:
        mine = {str(t.get("what", "")).strip() for t in a["answer"].get("things", [])}
        a["stand_in"] = {w: stand[w] for w in mine if w in stand}
        said = {str(w).strip() for w in list((a["answer"].get("heard") or {}).values()) + [a["answer"].get("riding", "")]}
        a["sound"] = {w: sound[w] for w in said if w in sound}
    OUT.mkdir(parents=True, exist_ok=True)
    asked, built = OUT / "asked.json", OUT / "built.json"
    asked.write_text(json.dumps(given), encoding="utf-8")
    godot = (ROOT / "tools" / "godot_path.txt").read_text(encoding="utf-8").strip()
    subprocess.run([godot, "--headless", "--path", str(ROOT), "-s", "res://tools/questions_make.gd", "--", "--answers=%s" % asked, "--out=%s" % built],
                   check=True, capture_output=True, timeout=600)
    rows = json.loads(built.read_text(encoding="utf-8"))
    if per == 0:
        print("built %d questions from %d reading answers in %s" % (len(rows), len(given), built))
        return
    scored = OUT / "score" / "set.json"  # tools/questions_score.py's: never trained on
    kept_out = {r["id"] for r in json.loads(scored.read_text(encoding="utf-8"))} if scored.exists() else set()
    rows = [r for r in rows if r["id"] not in kept_out]
    by = {}
    for r in rows:
        by.setdefault(r["question"], []).append(r)
    done = {k for path in OUT.glob("to_answer_*.json") for k in (r["id"] for r in json.loads(path.read_text(encoding="utf-8"))["items"])}
    picked = []
    for question, these in sorted(by.items()):
        fresh = [r for r in these if r["id"] not in done]
        random.Random(seed).shuffle(fresh)
        picked += fresh[:per]
    n = len(list(OUT.glob("to_answer_*.json")))
    first = n
    for k in range(0, len(picked), chunk):
        part = {"how": "Answer each item's messages with one JSON object fitting its schema, as the storyteller would.", "items": picked[k:k + chunk]}
        (OUT / ("to_answer_%02d.json" % n)).write_text(json.dumps(part, indent=1), encoding="utf-8")
        n += 1
    counts = {q: sum(1 for r in picked if r["question"] == q) for q in sorted(by)}
    print("from %d reading answers: %s there are; %s picked, in chunks %d to %d in %s" % (
        len(given), ", ".join("%d %s" % (len(v), q) for q, v in sorted(by.items())), ", ".join("%d %s" % (v, q) for q, v in counts.items()), first, n - 1, OUT))


def problems(row: dict, ans) -> list:
    """Where an answer won't do: it doesn't fit its schema, or its question's own check."""
    if any("%s" in m["content"] for m in row["messages"]):  # a question built unfilled (23 Dec: every place name read 'The narration: "%s"')
        return ["the question still holds %s: built wrong"]
    found = language_data.fits(ans, row["schema"])
    if found:
        return found
    if row["question"] == "picture_prompt" and not 0 < len(ans["prompt"].strip()) <= PROMPT_MOST:
        found.append("prompt of %d characters (none, or over %d: runs away)" % (len(ans["prompt"]), PROMPT_MOST))
    if row["question"] == "place_name":
        # As the naming try-out checks: the narration's name word for word, else a proper name not made of what it is.
        said = re.search(r'The narration: "(.*)"\n', row["messages"][-1]["content"])
        given = row["words"] if said and row["words"] and row["words"].lower() in said.group(1).lower() else ""
        # The reading's place is a name already (from draft 34) unless it's plain words: keeping it is right too.
        named = row["words"].strip() and not name_try.check(row["words"].strip(), "", "")
        wrong = "" if named and ans["name"].strip() == row["words"].strip() else name_try.check(ans["name"].strip(), "" if named else row["words"], given)
        if wrong:
            found.append("%r: %s" % (ans["name"], wrong))
    if row["question"] == "design" and not ans.get("parts"):
        found.append("a design with no parts")
    return found


def join() -> None:
    rows = {r["id"]: r for path in sorted(OUT.glob("to_answer_*.json")) for r in json.loads(path.read_text(encoding="utf-8"))["items"]}
    given = {}
    for path in sorted(OUT.glob("answers_*.json")):
        given.update(json.loads(path.read_text(encoding="utf-8")))
    kept, failed = {}, {}
    for key, ans in given.items():
        if key not in rows:
            continue
        found = problems(rows[key], ans)
        if found:
            failed[key] = found
        else:
            kept.setdefault(rows[key]["question"], []).append({"id": key, "messages": rows[key]["messages"], "answer": ans})
    for question, rows_kept in kept.items():
        # Balance, not content: the same thing's answers past SAME_MOST teach the model nothing new.
        seen = {}
        balanced = []
        for row in rows_kept:
            words = rows[row["id"]]["words"]
            seen[words] = seen.get(words, 0) + 1
            if not words or seen[words] <= SAME_MOST:
                balanced.append(row)
        kept[question] = balanced
    for question in sorted(set(r["question"] for r in rows.values())):
        with (OUT / ("%s.jsonl" % question)).open("w", encoding="utf-8") as f:
            for row in kept.get(question, []):
                f.write(json.dumps(row) + "\n")
        asked = sum(1 for k in given if k in rows and rows[k]["question"] == question)
        bad = sum(1 for k in failed if rows[k]["question"] == question)
        print("%s: %d answered of %d asked; %d kept, %d failed, %d passed but left out as more of the same (over %d about the same words)" % (
            question, asked, sum(1 for r in rows.values() if r["question"] == question), len(kept.get(question, [])),
            bad, asked - bad - len(kept.get(question, [])), SAME_MOST))
    (OUT / "failed.json").write_text(json.dumps(failed, indent=1), encoding="utf-8")


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("step", choices=["make", "join"])
    p.add_argument("--per", type=int, default=10, help="make: how many of each question")
    p.add_argument("--chunk", type=int, default=60)
    p.add_argument("--seed", type=int, default=21)
    a = p.parse_args()
    if a.step == "make":
        make(a.per, a.chunk, a.seed)
    else:
        join()


if __name__ == "__main__":
    main()
