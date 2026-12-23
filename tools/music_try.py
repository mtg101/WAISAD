"""Which backing tune each moment gets (23 Dec, "Music always playing"): the game's way
(scripts/scene/scene_sound.gd's BACKING_ASK), tried on the live storyteller.

Takes the moments of a language try-out run in order (each answer's reading, the narration's time and
the answer's weather, as the game words them), shortlists the music in assets/sounds/sounds.json nearest
each by meaning (embeddinggemma, however far, the tune playing now always first), and has the storyteller
pick as the game asks, carried from one moment to the next as in play. Judge by eye and ear: does each
tune suit its moment, and does it change when the scene does? reports/music_try/latest.txt.

    python tools/music_try.py [run.json ...]     # default: the latest dev and beyond runs of draft 47
"""
import json
import math
import pathlib
import re
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = (ROOT / "scripts/scene/scene_sound.gd").read_text(encoding="utf-8")
ASK = re.search(r'const BACKING_ASK := "(.*)"\n', GAME).group(1).replace('\\"', '"')
SHORTLIST = 5
MODEL = "waisad-storyteller"
RUNS = [a for a in sys.argv[1:] if not a.startswith("--")] or [str(ROOT / "reports/language_try" / f) for f in ("d47-beyond-again.json", "d47-dev-again.json")]


def post(path, body):
    req = urllib.request.Request("http://127.0.0.1:11434" + path, json.dumps(body).encode(), {"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=300).read())


def embed(texts):
    return [e for i in range(0, len(texts), 32) for e in post("/api/embed", {"model": "embeddinggemma", "input": texts[i:i + 32], "options": {"num_gpu": 0}})["embeddings"]]


def cos(a, b):
    return sum(x * y for x, y in zip(a, b)) / math.sqrt(sum(x * x for x in a) * sum(y * y for y in b))


def pick(moment, short):
    schema = {"type": "object", "properties": {"sound": {"type": "string", "enum": short + ["none"]}}, "required": ["sound"]}
    messages = [{"role": "system", "content": ASK}, {"role": "user", "content": "The moment: %s\nSounds: %s" % (moment, "; ".join(short))}]
    reply = post("/api/chat", {"model": MODEL, "messages": messages, "format": schema, "stream": False, "think": False, "options": {"temperature": 0.7, "seed": 1}})
    return json.loads(reply["message"]["content"]).get("sound", "none")


def main():
    tunes = [s["about"] for s in json.load(open(ROOT / "assets/sounds/sounds.json", encoding="utf-8")) if s.get("layer") == "music"]
    times = {n["id"]: n.get("time", "day") for n in json.load(open(ROOT / "data/language_narrations.json", encoding="utf-8"))["narrations"]}
    moments = []
    for run in RUNS:
        for nid, answers in json.load(open(run, encoding="utf-8"))["answers"].items():
            a = answers[0] if isinstance(answers, list) and answers else {}
            a = a.get("answer", a) if isinstance(a, dict) else {}
            heard = a.get("heard") if isinstance(a.get("heard"), dict) else {}
            if str(a.get("reading", "")).strip() and not str(heard.get("music", "")).strip():
                moments.append((nid, "%s It is %s, and the weather is %s." % (a["reading"].strip(), times.get(nid, "day"), a.get("weather", "clear"))))
    vectors = embed(tunes + [m for _, m in moments])
    tv, mv = vectors[:len(tunes)], vectors[len(tunes):]
    playing, lines, changes, kept_by_none = "", [], 0, 0
    for (nid, moment), v in zip(moments, mv):
        near = [t for _, t in sorted(((cos(v, b), t) for t, b in zip(tunes, tv)), reverse=True)][:SHORTLIST]
        short = ([playing] + [t for t in near if t != playing][:SHORTLIST - 1]) if playing else near
        got = pick(moment, short)
        if got == "none":
            kept_by_none += 1
            got = playing
        changes += 1 if got != playing else 0
        playing = got
        lines.append("%-24s %-48s <- %s" % (nid[:24], playing[:48], moment[:110]))
    out = ROOT / "reports/music_try"
    out.mkdir(parents=True, exist_ok=True)
    summary = "%d moments, %d tunes in the list: the tune changed %d times, none (kept) %d times; %d different tunes played" % (
        len(moments), len(tunes), changes, kept_by_none, len({ln.split("<-")[0][25:].strip() for ln in lines}))
    (out / "latest.txt").write_text(summary + "\n\n" + "\n".join(lines) + "\n", encoding="utf-8")
    print(summary)
    print("reports/music_try/latest.txt")


if __name__ == "__main__":
    main()
