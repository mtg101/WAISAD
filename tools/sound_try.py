"""Which sound each heard thing gets (20 Dec): the game's way (scripts/scene/scene_sound.gd), tried.

Takes the heard words and rides from language try-out answers (draft 39 on: `heard`), shortlists the
sounds in assets/sounds/sounds.json nearest each by meaning (embeddinggemma), and has the storyteller
pick from the shortlist as the game asks it (scene_sound.gd's ASK), or none. Judge the list by eye:
does each sound pass for what's heard? reports/sound_try/latest.txt.

    python tools/sound_try.py [answers ...]     # default: reports/language_try/senses_d39.json and dev_d39.json
"""
import json, math, pathlib, re, sys, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASK = re.search(r'const ASK := "(.*)"\n', (ROOT / 'scripts/scene/scene_sound.gd').read_text(encoding='utf-8')).group(1).replace('\\"', '"')
SHORTLIST, NEAR = 5, 0.45
ANSWERS = sys.argv[1:] or [str(ROOT / 'reports/language_try/senses_d39.json'), str(ROOT / 'reports/language_try/dev_d39.json')]
lines = []
sounds = json.load(open(ROOT / "assets/sounds/sounds.json", encoding="utf-8"))
abouts = [s["about"] for s in sounds]
words = set()
for f in ANSWERS:
    for v in json.load(open(f, encoding="utf-8"))["answers"].values():
        for a in v:
            h = a.get("heard") or {}
            for k in ("around", "music"):
                if str(h.get(k, "")).strip(): words.add(h[k].strip())
            if a.get("riding"): words.add(a["riding"].strip())
def post(path, body):
    r = urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:11434" + path, json.dumps(body).encode(), {"Content-Type": "application/json"}), timeout=300)
    return json.loads(r.read())
emb = lambda t: post("/api/embed", {"model": "embeddinggemma", "input": t, "options": {"num_gpu": 0}})["embeddings"]
cos = lambda a, b: sum(x*y for x, y in zip(a, b)) / math.sqrt(sum(x*x for x in a) * sum(y*y for y in b))
words = sorted(words)
va = emb(abouts); vw = emb(words)
for w, v in zip(words, vw):
    near = sorted(((cos(v, b), a) for a, b in zip(abouts, va)), reverse=True)
    short = [a for c, a in near if c >= NEAR][:SHORTLIST]
    if not short:
        lines.append("%-60s -> (nothing near)" % w[:60]); continue
    schema = {"type": "object", "properties": {"sound": {"type": "string", "enum": short + ["none"]}}, "required": ["sound"]}
    msg = [{"role": "system", "content": ASK}, {"role": "user", "content": "Heard: %s\nSounds: %s" % (w, "; ".join(short))}]
    rep = post("/api/chat", {"model": "waisad-storyteller", "messages": msg, "stream": False, "think": False, "format": schema, "options": {"temperature": 0, "seed": 1}})
    lines.append("%-60s -> %s" % (w[:60], json.loads(rep["message"]["content"])["sound"]))
out = ROOT / "reports" / "sound_try"
out.mkdir(parents=True, exist_ok=True)
(out / "latest.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
print("\n".join(lines))
