"""How well does a model understand a narration, asked plainly, with no rules or lists?

The bench's narrations (data/test_narrations.json) each say what was meant. This asks a model,
in its own words, what each narration makes happen: does the traveller arrive, leave, stay or
travel on; what's here now; what's only mentioned. No examples, no rules about words: just
the question. Scored against what was meant.

    python tools/understanding_try.py --prompts            # the questions alone, for a blind reader
    python tools/understanding_try.py --model llama3.1:8b  # ask a local model (Ollama), 3 seeds
    python tools/understanding_try.py --model llama3.1:8b --no-reading
    python tools/understanding_try.py --answers FILE --label blind-claude   # score answers given

With --reading (the default) the model writes what the narration says in its own words first,
then answers. Every run's summary goes in reports/understanding_try/history.jsonl.
"""

import argparse
import json
import pathlib
import time
import urllib.request

import llama_server

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "understanding_try"
SERVER = "http://127.0.0.1:11434"

MOVES = ["arriving", "leaving", "staying", "travelling_on"]

INSTRUCTIONS = """You are reading a player's narration in a game where the player narrates a journey and the world is built from what they say. Read it as a person would, and say what it makes happen.

Where the traveller is before the narration: {context}

Narration: "{narration}"

Answer:
- movement: by the end of the narration, has the traveller
  - "arriving": reached a new place (a village, an inn, a crossing, a town, a clearing...) and is there now;
  - "leaving": set off from the place they were at, and is on the way again;
  - "staying": still at the place they were at (perhaps moving about within it);
  - "travelling_on": still on the way, as they were (passing things, or pausing, without arriving anywhere).
- here_now: the things really there around the traveller at the end, or passed on the way during it.
- only_mentioned: things named that are not there now: remembered, already behind before this narration began, refused, hoped for, or only imagined.
"""


def narrations() -> list:
    data = json.loads((ROOT / "data" / "test_narrations.json").read_text(encoding="utf-8"))
    out = []
    for each in data["narrations"]:
        kind = each["expect"].get("kind")
        if not kind:
            continue
        state = each.get("state", {})
        where = state.get("where", "on the road")
        at_place = not where.startswith("on the road")
        if kind == "arrive":
            move = "arriving"
        elif kind == "visit":
            move = "staying"
        else:
            move = "leaving" if at_place else "travelling_on"
        mode = state.get("travel_mode") or ("on foot" if at_place else "road")
        context = "%s, travelling %s; it is %s, and the weather is %s." % (
            where, mode if mode == "on foot" else "by " + mode, state.get("time_of_day", "day"), state.get("weather", "clear"))
        not_there = [a.split("_")[0] for a in each["expect"].get("not_built", [])]
        out.append({"id": each["id"], "context": context, "narration": each["narration"], "move": move, "not_there": sorted(set(not_there))})
    return out


def schema(reading: bool) -> dict:
    props = {}
    if reading:
        props["reading"] = {"type": "string", "description": "In your own words, first: what the narration says about movement, what's there and where."}
    props["movement"] = {"type": "string", "enum": MOVES}
    props["here_now"] = {"type": "array", "items": {"type": "string"}}
    props["only_mentioned"] = {"type": "array", "items": {"type": "string"}}
    return {"type": "object", "properties": props, "required": list(props)}


def ask(model: str, prompt: str, reading: bool, seed: int, think: str = "") -> tuple:
    if llama_server.is_llama(model):
        if think == "on":
            raise SystemExit("thinking isn't offered for llama: models (llama_server.chat asks with it off)")
        text, timing = llama_server.chat([{"role": "user", "content": prompt}], schema(reading), 0.7, seed, 4096)
        try:
            return json.loads(text), timing["seconds"]
        except json.JSONDecodeError:
            return {"movement": "no answer (%s tokens)" % timing["tokens"]}, timing["seconds"]
    body = {"model": model, "messages": [{"role": "user", "content": prompt}], "stream": False,
            "format": schema(reading), "options": {"temperature": 0.7, "seed": seed, "num_predict": 4096}}
    if think:
        body["think"] = think == "on"
        if think == "on":
            body["options"]["num_predict"] = 8192
    req = urllib.request.Request(SERVER + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    started = time.time()
    with urllib.request.urlopen(req, timeout=300) as r:
        reply = json.loads(r.read())
    try:
        return json.loads(reply["message"]["content"]), time.time() - started
    except json.JSONDecodeError:
        # No answer: a thinking model that thought to its limit. Counted wrong.
        return {"movement": "no answer (%s tokens)" % reply.get("eval_count")}, time.time() - started


def score(items: list, answers: dict) -> dict:
    right, wrong_there, rows = 0, 0, []
    for it in items:
        for ans in answers.get(it["id"], []):
            ok = ans.get("movement") == it["move"]
            here = " ".join(ans.get("here_now", [])).lower()
            bad = [w for w in it["not_there"] if w in here]
            right += ok
            wrong_there += bool(bad)
            rows.append({"id": it["id"], "meant": it["move"], "said": ans.get("movement"), "ok": ok, "wrongly_there": bad,
                         "reading": ans.get("reading", "")})
    return {"right": right, "of": len(rows), "wrongly_there": wrong_there, "rows": rows}


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--prompts", action="store_true")
    p.add_argument("--model")
    p.add_argument("--no-reading", action="store_true")
    p.add_argument("--seeds", type=int, default=3)
    p.add_argument("--think", choices=["on", "off"], help="a thinking model's own thinking, on or off (left to the model if not given)")
    p.add_argument("--answers")
    p.add_argument("--label")
    a = p.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    items = narrations()
    if a.prompts:
        qs = [{"id": it["id"], "prompt": INSTRUCTIONS.format(**it)} for it in items]
        path = OUT / "prompts.json"
        path.write_text(json.dumps(qs, indent=1), encoding="utf-8")
        print("%d questions in %s" % (len(qs), path))
        return
    reading = not a.no_reading
    times = []
    if a.answers:
        answers = json.loads(pathlib.Path(a.answers).read_text(encoding="utf-8"))
        answers = {k: v if isinstance(v, list) else [v] for k, v in answers.items()}
        label = a.label or pathlib.Path(a.answers).stem
    else:
        answers = {}
        for it in items:
            for seed in range(1, a.seeds + 1):
                ans, secs = ask(a.model, INSTRUCTIONS.format(**it), reading, seed, a.think or "")
                times.append(secs)
                answers.setdefault(it["id"], []).append(ans)
            print(it["id"], [x.get("movement") for x in answers[it["id"]]], "meant", it["move"], flush=True)
        label = a.label or "%s%s%s" % (a.model, "" if reading else " no-reading", " think-" + a.think if a.think else "")
    result = score(items, answers)
    summary = {"label": label, "when": time.strftime("%Y-%m-%d %H:%M"), "right": result["right"], "of": result["of"],
               "pct": round(100 * result["right"] / max(1, result["of"]), 1), "wrongly_there": result["wrongly_there"],
               "median_s": round(sorted(times)[len(times) // 2], 2) if times else None}
    safe = label.replace(":", "_").replace("/", "_").replace(" ", "_")
    (OUT / ("%s.json" % safe)).write_text(json.dumps({"summary": summary, "rows": result["rows"]}, indent=1), encoding="utf-8")
    with (OUT / "history.jsonl").open("a", encoding="utf-8") as h:
        h.write(json.dumps(summary) + "\n")
    print(json.dumps(summary))
    for row in result["rows"]:
        if not row["ok"]:
            print("  wrong:", row["id"], "meant", row["meant"], "said", row["said"])


if __name__ == "__main__":
    main()
