"""Scores for the questions that had none (plan: the night of 21 Dec): stand-ins, designs, picture prompts.

A fixed set of each, built as the game asks them (tools/questions_make.py's built.json), kept out of
the training sample (questions_make.py skips their ids), is asked of a model and scored:
  - stand-ins: the model's pick against Claude's (Claude answers the set once: score/answers_*.json);
  - designs: fitting the schema, with parts, and the whole within twice the reading's size each way
    (its height, and its longest side against the longer of width and depth);
  - picture prompts: none that run away (an answer, under PROMPT_MOST characters, not out of tokens).

    python tools/questions_score.py pick --stand-in 40 --design 30 --picture 30
    python tools/questions_score.py run --model waisad-storyteller --label before
"""

import argparse
import json
import pathlib
import random
import re
import sys
import time
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import language_data  # noqa: E402
import questions_make  # noqa: E402

SCORE = questions_make.OUT / "score"
SET = SCORE / "set.json"
FACTOR = 2.0  # a design's whole this many times the reading's size, either way, is wrong


def pick(counts: dict, seed: int) -> None:
    rows = json.loads((questions_make.OUT / "built.json").read_text(encoding="utf-8"))
    taken = {k for path in questions_make.OUT.glob("to_answer_*.json") for k in (r["id"] for r in json.loads(path.read_text(encoding="utf-8"))["items"])}
    chosen = []
    for question, n in counts.items():
        these = [r for r in rows if r["question"] == question and r["id"] not in taken]
        if question == "design":
            these = [r for r in these if sized(r)]
        random.Random(seed).shuffle(these)
        chosen += these[:n]
    SCORE.mkdir(parents=True, exist_ok=True)
    SET.write_text(json.dumps(chosen, indent=1), encoding="utf-8")
    stand = [r for r in chosen if r["question"] == "stand_in"]
    (SCORE / "to_answer_stand_in.json").write_text(json.dumps({"how": "Answer each item's messages with one JSON object fitting its schema, as the storyteller would.", "items": stand}, indent=1), encoding="utf-8")
    print("the score set: %s, in %s (stand-ins for Claude to answer: to_answer_stand_in.json)" % (
        ", ".join("%d %s" % (sum(1 for r in chosen if r["question"] == q), q) for q in counts), SET))


def sized(row: dict):
    """The reading's size of the thing (width, depth, height), from the question's words; None for scatter and rides."""
    m = re.search(r"One is about \[([\d., ]+)\] m", row["messages"][-1]["content"])
    if not m:
        return None
    size = [float(x) for x in m.group(1).split(",") if x.strip()]
    return size if len(size) == 3 and all(s > 0 for s in size) else None


def whole(design: dict) -> tuple:
    """A design's whole: (longest side across, height), from its parts' sizes and places (x length, y height, z width)."""
    lo, hi = [1e9] * 3, [-1e9] * 3
    for p in design.get("parts", []):
        at, size = (p.get("at_m") or [0, 0, 0]) + [0, 0, 0], (p.get("size_m") or [0, 0, 0]) + [0, 0, 0]
        for k in range(3):
            low = at[k] if k == 1 else at[k] - size[k] / 2
            lo[k], hi[k] = min(lo[k], low), max(hi[k], low + size[k])
    return max(hi[0] - lo[0], hi[2] - lo[2]), hi[1] - lo[1]


def ask(model: str, row: dict, seed: int = 1) -> tuple:
    body = {"model": model, "messages": row["messages"], "stream": False, "think": False, "format": row["schema"],
            "options": {"seed": seed, "num_predict": 2048}}
    started = time.time()
    req = urllib.request.Request("http://127.0.0.1:11434/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    reply = json.loads(urllib.request.urlopen(req, timeout=600).read())
    seconds = time.time() - started
    text = reply.get("message", {}).get("content", "")
    if reply.get("done_reason") == "length":
        return None, seconds, "out of tokens"
    try:
        return json.loads(text), seconds, ""
    except json.JSONDecodeError:
        return None, seconds, "no JSON"


def run(model: str, label: str, only: str = "") -> None:
    rows = [r for r in json.loads(SET.read_text(encoding="utf-8")) if not only or r["question"] in only.split(",")]
    claude = {}
    for path in SCORE.glob("answers_*.json"):
        claude.update(json.loads(path.read_text(encoding="utf-8")))
    got = {q: [0, 0] for q in ("stand_in", "design", "picture_prompt") if not only or q in only.split(",")}
    wrong = []
    for row in rows:
        q = row["question"]
        if q == "stand_in" and row["id"] not in claude:
            continue
        ans, seconds, error = ask(model, row)
        ok, why = False, error
        if ans is not None:
            problems = language_data.fits(ans, row["schema"])
            if problems:
                why = problems[0]
            elif q == "stand_in":
                ok = ans["stand_in"] == claude[row["id"]]["stand_in"]
                why = "" if ok else "picked %s, Claude %s" % (ans["stand_in"], claude[row["id"]]["stand_in"])
            elif q == "design":
                across, high = whole(ans)
                w, d, h = sized(row)
                ok = bool(ans.get("parts")) and 1 / FACTOR <= high / h <= FACTOR and 1 / FACTOR <= across / max(w, d) <= FACTOR
                why = "" if ok else "%.1f m across, %.1f high, for %s" % (across, high, [w, d, h])
            elif q == "picture_prompt":
                ok = 0 < len(ans["prompt"].strip()) <= questions_make.PROMPT_MOST
                why = "" if ok else "%d characters" % len(ans["prompt"])
        got[q][0] += ok
        got[q][1] += 1
        if not ok:
            wrong.append("%s %s: %s" % (q, row["words"], why))
    line = {"label": label, "model": model, "when": time.strftime("%Y-%m-%d %H:%M"), **{q: "%d of %d" % tuple(v) for q, v in got.items()}}
    with (SCORE / "history.jsonl").open("a", encoding="utf-8") as f:
        f.write(json.dumps(line) + "\n")
    for w in wrong:
        print("  " + w)
    print(json.dumps(line))


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("step", choices=["pick", "run"])
    p.add_argument("--stand-in", type=int, default=40)
    p.add_argument("--design", type=int, default=30)
    p.add_argument("--picture", type=int, default=30)
    p.add_argument("--seed", type=int, default=12)
    p.add_argument("--model", default="waisad-storyteller")
    p.add_argument("--label", default="")
    p.add_argument("--only", default="", help="run: these questions only (comma-separated)")
    a = p.parse_args()
    if a.step == "pick":
        pick({"stand_in": a.stand_in, "design": a.design, "picture_prompt": a.picture}, a.seed)
    else:
        run(a.model, a.label or a.model, a.only)


if __name__ == "__main__":
    main()
