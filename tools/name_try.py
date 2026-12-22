"""The naming question, tried (20 Dec): on reaching somewhere new, the storyteller's asked the place's own name.

Told to put the name in the language's place field (drafts 32 to 34), the trained 4B kept names the
narration gave but never made one up ("the large village"). So it's asked on its own, as the stand-ins
are: the narration, the place as the storyteller put it, and the question. Scored: a given name kept
word for word; with none given, a proper name made up, not the place's own words ("Large Village").

    python tools/name_try.py [--model waisad-storyteller] [--seeds 3] [--ask wording.txt --label name] [--used]

Each seed's cases are one journey: a made-up name another place already has counts as wrong ("used
already"). --used tells the question the names given so far (USED); --again N asks again, otherwise seeded, when a
name's already another place's, as the game does.

The game's question is scripts/scene/scene_place_names.gd's ASK, word for word.
"""

import argparse
import json
import pathlib
import re
import time
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "name_try"
SERVER = "http://127.0.0.1:11434"

# The game's question since 22 Dec: the narration alone (told the place as the storyteller put it too, it
# handed that back as the name: 12 of 36, against this 23 of 36).
ASK = ("A traveller in a story has just arrived somewhere new.\n"
       "The narration: \"%s\"\n"
       "What is this place's own name? If the narration calls it by a proper name, one you would find on a map or a sign, give that name, "
       "word for word. If not, make up a name of its own for it, as real places and inns have: a proper name that suits it, not made "
       "from the words of what it is.")
# Told the names already given in the story, so a made-up one isn't used twice (22 Dec: Hartley's 4 times
# in 24; places are kept by name, so two of the same would be one place). Only when there are some.
USED = "\nNames other places in this story already have, so not one of these: %s."
SCHEMA = {"type": "object", "properties": {"name": {"type": "string"}}, "required": ["name"]}

# (narration, the place as draft 32 put it, the name given or "" for one to make up)
CASES = [
    ("We arrive at a village called Almondberry.", "Almondberry", "Almondberry"),
    ("At last we reach the market town of Kettlewick.", "Kettlewick", "Kettlewick"),
    ("We roll into Bramblecote, a hamlet of five cottages.", "the hamlet of Bramblecote", "Bramblecote"),
    ("Our carriage clatters through the gates of the walled city of Westmere.", "the walled city of Westmere", "Westmere"),
    ("We arrive at a large village.", "the large village", ""),
    ("We come down to a fishing harbour.", "the fishing harbour", ""),
    ("We stop at an inn at a crossroads for the night.", "the crossroads inn", ""),
    ("High in the mountains we reach a monastery.", "the mountain monastery", ""),
    # From play (22 Dec): the storyteller's place capitalised, kept as if it were a name.
    ("We rode on through fields of wheat and past a row of beech trees until we reached a village.", "Village", ""),
    ("We came to a market town with a busy square, a stone church and stalls of fruit.", "Market Town", ""),
    ("We stop at a busy market square full of stalls.", "Market Square", ""),
    ("We ride into a village by a river, where geese are wandering across the lane and a heron stands in the shallows.", "A village by the river", ""),
]


def ask(model: str, prompt: str, seed: int) -> tuple:
    body = {"model": model, "messages": [{"role": "user", "content": prompt}], "stream": False, "think": False, "format": SCHEMA,
            "options": {"temperature": 0.7, "seed": seed, "num_predict": 200}}
    req = urllib.request.Request(SERVER + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    started = time.time()
    with urllib.request.urlopen(req, timeout=300) as r:
        reply = json.loads(r.read())
    try:
        return str(json.loads(reply["message"]["content"]).get("name", "")).strip(), time.time() - started
    except json.JSONDecodeError:
        return "", time.time() - started


def check(name: str, place: str, given: str, narration: str = "") -> str:
    """'' if right, else what's wrong (made of the place's words, or the narration's: 22 Dec)."""
    if given:
        return "" if name == given else "not the name given (%s)" % given
    words = set(re.findall(r"[a-z]+", name.lower())) - {"the", "a", "an", "of"}
    theirs = set(re.findall(r"[a-z]+", (place + " " + narration).lower())) - {"the", "a", "an", "of"}
    if not name or name[0] != name[0].upper() or name.lower().split()[0] in ("a", "an"):
        return "no proper name"
    if name.lower() in ("thornbury", "ashcombe"):
        return "the question's own example"
    if words and len(words & theirs) * 2 >= len(words):
        return "made of what it is"
    return ""


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--model", default="waisad-storyteller")
    p.add_argument("--seeds", type=int, default=3)
    p.add_argument("--ask", help="a wording to try instead (a file, with the two %s)")
    p.add_argument("--label", default="")
    p.add_argument("--used", action="store_true", help="tell the question the names already given (USED)")
    p.add_argument("--again", type=int, default=0, help="a name another place has: asked again, otherwise seeded, up to this many times (as the game does)")
    a = p.parse_args()
    asking = pathlib.Path(a.ask).read_text(encoding="utf-8").strip() if a.ask else ASK
    OUT.mkdir(parents=True, exist_ok=True)
    rows, right, times = [], 0, []
    for seed in range(1, a.seeds + 1):
        used = []
        for narration, place, given in CASES:
            prompt = asking % ((narration, place) if asking.count("%s") == 2 else (narration,))
            if a.used and used:
                prompt += USED % ", ".join(used)
            name, secs = ask(a.model, prompt, seed)
            for tries in range(a.again):
                if given or name.lower() not in [u.lower() for u in used]:
                    break
                name, more = ask(a.model, prompt, seed + 7919 * (tries + 1))
                secs += more
            times.append(secs)
            wrong = check(name, place, given, narration)
            if not wrong and not given and name.lower() in [u.lower() for u in used]:
                wrong = "used already"
            used.append(name)
            right += not wrong
            rows.append({"narration": narration, "place": place, "given": given, "name": name, "wrong": wrong})
            print("%-70s %-28s %s" % (narration[:70], name, wrong or "ok"))
    times.sort()
    summary = {"when": time.strftime("%Y-%m-%d %H:%M"), "label": a.label, "right": right, "of": len(rows), "median_s": round(times[len(times) // 2], 2)}
    (OUT / "latest.json").write_text(json.dumps({"summary": summary, "rows": rows}, indent=1), encoding="utf-8")
    with (OUT / "history.jsonl").open("a", encoding="utf-8") as h:
        h.write(json.dumps(summary) + "\n")
    print(json.dumps(summary))


if __name__ == "__main__":
    main()
