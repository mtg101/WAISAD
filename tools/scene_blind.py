"""Two rounds of scene pictures, judged blind by Claude (the eye that can tell rounds apart).

    python tools/scene_blind.py make s4 s2 <folder>   pairs <id>_A.png / <id>_B.png in a shuffled order, words.json, and a hidden key
    python tools/scene_blind.py score <folder> <verdicts.json> ...   unblinds Claude's verdicts and adds the result to reports/scenes/blind.jsonl

Each verdict: {"id", "better": "A"|"B"|"same", "score_A", "score_B", "why"} (Claude agents fill these in,
reading the pictures without knowing which round is which). See tests.md, "Scenes as pictures".
"""
import json
import random
import shutil
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCENES = ROOT / "reports" / "scenes"


def make(this, that, folder):
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    items = json.loads((ROOT / "data" / "language_narrations.json").read_text(encoding="utf-8"))["narrations"]
    rnd = random.Random(time.time_ns())
    key, words = {"rounds": [this, that]}, []
    for n in items:
        pictures = [SCENES / r / ("%s.png" % n["id"]) for r in (this, that)]
        if not all(p.exists() for p in pictures):
            continue
        order = [0, 1] if rnd.random() < 0.5 else [1, 0]
        for letter, i in zip("AB", order):
            shutil.copy(pictures[i], folder / ("%s_%s.png" % (n["id"], letter)))
        key[n["id"]] = {"A": (this, that)[order[0]], "B": (this, that)[order[1]]}
        words.append({"id": n["id"], "words": n["narration"]})
    (folder / "words.json").write_text(json.dumps(words, indent=1), encoding="utf-8")
    (folder.parent / (folder.name + "_key.json")).write_text(json.dumps(key), encoding="utf-8")
    print("%d pairs in %s (the key beside it, not in it)" % (len(words), folder))


def score(folder, files):
    folder = Path(folder)
    key = json.loads((folder.parent / (folder.name + "_key.json")).read_text(encoding="utf-8"))
    this, that = key.pop("rounds")
    if this == that or "same" in (this, that):
        sys.exit("two different rounds, neither called 'same'")
    rows = list({r["id"]: r for f in files for r in json.loads(Path(f).read_text(encoding="utf-8"))}.values())
    wins = {this: [], that: [], "same": []}
    marks = {this: 0.0, that: 0.0}
    for r in rows:
        k = key[r["id"]]
        better = str(r.get("better", "")).upper()
        wins[k[better] if better in ("A", "B") else "same"].append(r["id"])
        marks[k["A"]] += float(r.get("score_A", 0))
        marks[k["B"]] += float(r.get("score_B", 0))
    n = max(1, len(rows))
    result = {"this": this, "that": that, "when": time.strftime("%Y-%m-%d %H:%M"), "pairs": len(rows),
              "better": {r: len(v) for r, v in wins.items()}, "mean": {r: round(m / n, 2) for r, m in marks.items()},
              "worse_ids": wins[that], "verdicts": rows}
    with (SCENES / "blind.jsonl").open("a", encoding="utf-8") as f:
        f.write(json.dumps(result) + "\n")
    print("%s better in %d, %s better in %d, too close %d" % (this, len(wins[this]), that, len(wins[that]), len(wins["same"])))
    print("marks out of 10: %s %.1f, %s %.1f" % (this, marks[this] / n, that, marks[that] / n))
    print("%s worse at: %s" % (this, ", ".join(wins[that])))


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    if sys.argv[1] == "make":
        make(sys.argv[2], sys.argv[3], sys.argv[4])
    else:
        score(sys.argv[2], sys.argv[3:])
