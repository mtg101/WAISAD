"""Things the right size (20 Dec): every made thing's size, from the play logs, against how big one usually is.

A thing's size comes from the storyteller's answer (`size_m`, width, depth, height) and the drawer fits
it to that; a scattered thing has no size in the answer, so it's drawn at its design's (the parts'
longest side), and a made shape or a stand-in (each about a metre across as made) is scaled to that.
This takes the things and scattered things from the play logs, asks the designer for each as the game
does (scripts/scene/scene_designs.gd's ASK), and lists the answer's height, the design's, and which
the drawer goes by; where they're more than twice apart, one of them is wrong (judged by eye against
how big one usually is: reports/size_try/latest.md).

    python tools/size_try.py [--most 40] [--model waisad-storyteller]
"""

import argparse
import glob
import json
import pathlib
import re
import time
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "size_try"
SERVER = "http://127.0.0.1:11434"
VEC = {"type": "array", "items": {"type": "number"}}
SCHEMA = {"type": "object", "properties": {"looks": {"type": "string"}, "parts": {"type": "array", "items": {"type": "object", "properties": {
    "part": {"type": "string"}, "shape": {"type": "string", "enum": ["box", "sphere", "cylinder", "cone", "torus", "capsule"]},
    "size_m": VEC, "at_m": VEC, "turn_deg": VEC, "colour": {"type": "string"}},
    "required": ["part", "shape", "size_m", "at_m", "turn_deg", "colour"]}}}, "required": ["looks", "parts"]}


def _asks() -> tuple:
    src = (ROOT / "scripts" / "scene" / "scene_designs.gd").read_text(encoding="utf-8")
    return re.search(r'const ASK := """(.*?)"""', src, re.S).group(1), re.search(r'const LOOKS_FIRST := """(.*?)"""', src, re.S).group(1)


def from_logs() -> tuple:
    """{words: (heights said, the narration)} for things, {words: (the ground, the narration)} for scattered things."""
    things, scattered = {}, {}
    for f in sorted(glob.glob(str(ROOT / "logs" / "run_*.jsonl"))):
        said = ""
        for line in open(f, encoding="utf-8"):
            if '"event":"sent"' in line:
                said = json.loads(line).get("said", "")
            if '"event":"language"' not in line:
                continue
            answer = json.loads(line).get("answer") or {}
            for t in answer.get("things", []):
                size = t.get("size_m") or []
                words = str(t.get("what", "")).strip().lower()
                if words and len(size) == 3:
                    things.setdefault(words, ([], said))[0].append((size, str(t.get("colour", ""))))
            for g in answer.get("ground", []):
                for sc in g.get("scatter", []):
                    words = str(sc.get("what", "")).strip().lower()
                    if words:
                        scattered.setdefault(words, (str((g.get("surface") or {}).get("what", "the ground")), said))
    return things, scattered


def design_height(model: str, words: str, about: str, narration: str) -> float:
    ask, looks = _asks()
    body = {"model": model, "messages": [{"role": "user", "content": ask % (words, about, narration) + looks}], "stream": False, "think": False,
            "format": SCHEMA, "options": {"temperature": 0.7, "seed": 1, "num_predict": 3000}}
    req = urllib.request.Request(SERVER + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=300) as r:
        reply = json.loads(r.read())
    try:
        parts = json.loads(reply["message"]["content"])["parts"]
    except (json.JSONDecodeError, KeyError):
        return 0.0
    tops = [p["at_m"][1] + p["size_m"][1] for p in parts if len(p.get("at_m", [])) == 3 and len(p.get("size_m", [])) == 3]
    return round(max(tops), 2) if tops else 0.0


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--model", default="waisad-storyteller")
    p.add_argument("--most", type=int, default=40, help="how many of each, the most often said first")
    a = p.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    things, scattered = from_logs()
    rows = []
    for words, (sizes, narration) in sorted(things.items(), key=lambda kv: -len(kv[1][0]))[:a.most]:
        size, colour = sizes[0]
        about = "One is about %s m (width, depth, height); its main colour is %s." % (size, colour)
        said = sorted(s[2] for s, _ in sizes)[len(sizes) // 2]
        designed = design_height(a.model, words, about, narration)
        rows.append({"kind": "thing", "words": words, "said_m": said, "designed_m": designed, "drawn_m": said,
                     "apart": round(max(said, designed) / max(0.01, min(said, designed)), 1) if said and designed else None})
    for words, (ground, narration) in list(scattered.items())[:a.most]:
        designed = design_height(a.model, words, "Many of these lie scattered on %s: make one, at its real size." % ground, narration)
        rows.append({"kind": "scattered", "words": words, "said_m": None, "designed_m": designed, "drawn_m": designed, "apart": None})
    lines = ["# Sizes (%s): the answer's height, the design's, and what's drawn" % time.strftime("%Y-%m-%d %H:%M"), "",
             "A thing is drawn at the answer's height; a scattered thing at its design's. Judge each by eye against how big one usually is.", "",
             "| | words | answer (m) | design (m) | drawn (m) | apart |", "|---|---|---|---|---|---|"]
    for r in rows:
        lines.append("| %s | %s | %s | %s | %s | %s |" % (r["kind"], r["words"], r["said_m"] if r["said_m"] is not None else "",
                                                       r["designed_m"], r["drawn_m"], ("**%sx**" % r["apart"]) if r["apart"] and r["apart"] > 2 else (r["apart"] or "")))
    (OUT / "latest.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    (OUT / "latest.json").write_text(json.dumps(rows, indent=1), encoding="utf-8")
    apart = [r for r in rows if r["apart"] and r["apart"] > 2]
    print("%d things, %d scattered; %d things with the answer and design more than twice apart; reports/size_try/latest.md" % (
        sum(r["kind"] == "thing" for r in rows), sum(r["kind"] == "scattered" for r in rows), len(apart)))


if __name__ == "__main__":
    main()
