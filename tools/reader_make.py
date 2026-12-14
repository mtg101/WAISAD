"""Narrations written to a known answer (plan: "Our own reader, trained"): training data without
anyone labelling it.

The answer is chosen first: where the traveller is (a place from the old autoplays' logs, so it's
real), and what the narration makes happen there (arriving, leaving, staying or travelling on,
only those that can happen from there). Then the storyteller writes a narration a player might
type that makes it happen, told to say it the way players do, often without naming it, in a
voice and length picked at random. Its answer is the one chosen, so nobody labels it; whether the
writing really says it is measured by reading it back (tools/understanding_try.py --items).
Anything close to a test narration is left out (the exam stays unseen).

    python tools/reader_make.py --count 2000        # -> reports/train/made.jsonl, about 1 s each
"""

import argparse
import json
import pathlib
import random
import time
import urllib.request

import reader_data

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "train"
SERVER = "http://127.0.0.1:11434"

# What each movement means, as the understanding test puts it (tools/understanding_try.py).
MEANS = {
    "arriving": "by the end, the traveller has reached a new place and is there now",
    "leaving": "by the end, the traveller has set off from the place they were at and is on the way again",
    "staying": "by the end, the traveller is still at the place they were at (perhaps moving about within it)",
    "travelling_on": "by the end, the traveller is still on the way, as they were (passing things, or pausing, without arriving anywhere)",
}
# How a player might type it: picked at random, so the writing isn't all one voice. Not content: ways of telling.
VOICES = ["in a few words, as typed in a hurry", "in a few words, as typed in a hurry", "in one plain sentence", "in one plain sentence", "in two or three sentences, as a storyteller would",
          "in the first person, \"I\"", "in the first person plural, \"we\"", "chatty, as said aloud, with an um or two",
          "in the past tense", "in the present tense", "mostly about what's seen, the movement only in passing"]

ASK = """You are helping make examples for a game where the player narrates a journey and the world is built from what they say.

Write one narration a player might type next. Where the traveller is now: {context}
In the narration, {means}. Don't name that outright if a player wouldn't: players say it in passing, through what they do and see. Write it {voice}. Make up the place and what's there freely.

Answer with the narration only."""


def write(context: str, move: str, seed: int, rng: random.Random) -> str:
    body = {"model": "qwen3.5:9b", "think": False, "stream": False,
            "messages": [{"role": "user", "content": ASK.format(context=context, means=MEANS[move], voice=rng.choice(VOICES))}],
            "format": {"type": "object", "properties": {"narration": {"type": "string"}}, "required": ["narration"]},
            "options": {"temperature": 1.0, "seed": seed, "num_predict": 300}}
    req = urllib.request.Request(SERVER + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(json.loads(r.read())["message"]["content"])["narration"].strip()


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--count", type=int, default=2000)
    a = p.parse_args()
    rng = random.Random(7)
    # Only starting points that are plainly on the road or plainly at a place, so the choices fit.
    contexts = [it["context"] for it in reader_data.logged() if it["context"].startswith(("on the road", "in the ", "at the "))]
    made, started = [], time.time()
    path = OUT / "made.jsonl"
    with path.open("w", encoding="utf-8") as f:
        for i in range(a.count):
            context = rng.choice(contexts)
            on_road = context.startswith("on the road")
            move = rng.choice(["arriving", "travelling_on"] if on_road else ["arriving", "leaving", "staying"])
            try:
                text = write(context, move, 100 + i, rng)
            except (OSError, ValueError, KeyError) as e:
                print("failed:", e, flush=True)
                continue
            item = {"id": "m%04d" % i, "context": context, "narration": text, "movement": move}
            if reader_data.unseen([item]) and 3 <= len(text) <= 600:
                f.write(json.dumps(item) + "\n")
                f.flush()
                made.append(item)
            if i % 100 == 0:
                print("%d asked, %d kept, %.1f s each" % (i + 1, len(made), (time.time() - started) / (i + 1)), flush=True)
    print("made %d in %.0f min: %s" % (len(made), (time.time() - started) / 60, {m: sum(x["movement"] == m for x in made) for m in MEANS}))


if __name__ == "__main__":
    main()
