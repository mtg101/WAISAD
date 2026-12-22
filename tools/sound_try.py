"""Which sound each heard thing gets (20 Dec): the game's way (scripts/scene/scene_sound.gd), tried.

Takes the heard words and rides from language try-out answers (draft 39 on: `heard`), shortlists the
sounds in assets/sounds/sounds.json nearest each by meaning (embeddinggemma), and has the storyteller
pick from the shortlist as the game asks it (scene_sound.gd's ASK), or none. Judge the list by eye:
does each sound pass for what's heard? reports/sound_try/latest.txt. Coverage, the library's measure (plan: a
bigger sound library): how many heard things get a sound that fits (a second question judges each pick:
fits, rough or wrong, as the pick alone nearly always picks something), kept in reports/sound_try/history.jsonl.

    python tools/sound_try.py [answers ...]     # default: every language try-out answer from draft 39 on
    python tools/sound_try.py --model=waisad-storyteller-2 answers.json   # another storyteller picks
    python tools/sound_try.py --list=old.json   # another sound list (git show <commit>:assets/sounds/sounds.json), to compare
    python tools/sound_try.py --things          # placed sounds (22 Dec): the things made in play (the game's made/kept.json),
                                                # each asked as the game asks (THING_ASK) which sound it makes itself, or none;
                                                # judged too when none (is it really silent?): reports/sound_try/things_latest.txt
"""
import json, math, pathlib, re, sys, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASK = re.search(r'const ASK := "(.*)"\n', (ROOT / 'scripts/scene/scene_sound.gd').read_text(encoding='utf-8')).group(1).replace('\\"', '"')
THINGS = "--things" in sys.argv
if THINGS:  # placed sounds: the game's question for a thing, and what it's told
    ASK = re.search(r'const THING_ASK := "(.*)"\n', (ROOT / 'scripts/scene/scene_sound.gd').read_text(encoding='utf-8')).group(1).replace('\\"', '"')
SAID = "Thing" if THINGS else "Heard"
SHORTLIST, NEAR = 5, 0.45
ASK = open(next(a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--ask=")), encoding="utf-8").read().strip() if any(a.startswith("--ask=") for a in sys.argv[1:]) else ASK  # a wording to try
ANSWERS = [a for a in sys.argv[1:] if not a.startswith("--")] or sorted(str(f) for f in (ROOT / 'reports/language_try').glob('*.json') if re.search(r'_d(39|[4-9]\d)', f.name))
lines = []
LIST = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--list=")), str(ROOT / "assets/sounds/sounds.json"))  # another list, to compare (an older library)
MODEL = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--model=")), "waisad-storyteller")  # another storyteller picking (a retrain); the judge stays the same, so the measure does
sounds = json.load(open(LIST, encoding="utf-8"))
abouts = [s["about"] for s in sounds]
words = set()
for f in ANSWERS:
    for v in json.load(open(f, encoding="utf-8"))["answers"].values():
        for a in v:
            a = a.get("answer", a) if isinstance(a, dict) else {}
            h = a.get("heard") if isinstance(a.get("heard"), dict) else {}
            for k in ("around", "music"):
                if str(h.get(k, "")).strip(): words.add(h[k].strip())
            if str(a.get("riding", "")).strip(): words.add(str(a["riding"]).strip())
def post(path, body):
    r = urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:11434" + path, json.dumps(body).encode(), {"Content-Type": "application/json"}), timeout=300)
    return json.loads(r.read())
emb = lambda t: post("/api/embed", {"model": "embeddinggemma", "input": t, "options": {"num_gpu": 0}})["embeddings"]
cos = lambda a, b: sum(x*y for x, y in zip(a, b)) / math.sqrt(sum(x*x for x in a) * sum(y*y for y in b))
if THINGS:
    import os
    words = set(json.load(open(os.path.expandvars(r"%APPDATA%/Godot/app_userdata/WAISAD/made/kept.json"), encoding="utf-8")))
words = sorted(words)
missed = []
JUDGE = ("A game plays a recorded sound for what its story says is heard. Would a listener, told what's heard, take this "
         "recording for it? fits: yes, it passes for it. Near or far doesn't matter (the game plays it quieter or louder); where "
         "several things are heard, it fits if it's one of the main ones; and where the sound is the same, the place needn't match "
         "(wind over a hill and wind across open country sound alike). rough: the same family but plainly not it (a river for a "
         "waterfall, rain for hail); wrong: something else.")


THING_JUDGE = ("A game plays a recorded sound from a thing in its scene, as the sound that thing makes. Would a passer-by take "
               "the recording as coming from that thing (a church's bells, an inn's talk and laughter, a mill's wheel, a flock bleating)? "
               "fits: yes; rough: it could come from there but it's not quite the thing's own (wind in a tree that's only standing there); "
               "wrong: that thing doesn't make that sound (a house playing a brook, a fence playing footsteps).")
SILENT = ("A game shows a thing standing in a scene. Does it make a sound of its own that a passer-by would hear (a mill's wheel, "
          "a flock, an inn full of people, a fountain, church bells)? Most things are silent: a wall, a house, a well, a bench, a "
          "cart standing, a stone. Answer silent or sounds.")


def silent(thing):
    """Whether a thing the game leaves silent is: fits if it is, wrong if it plainly makes a sound."""
    schema = {"type": "object", "properties": {"answer": {"type": "string", "enum": ["silent", "sounds"]}}, "required": ["answer"]}
    msg = [{"role": "system", "content": SILENT}, {"role": "user", "content": "Thing: %s" % thing}]
    rep = post("/api/chat", {"model": "waisad-storyteller", "messages": msg, "stream": False, "think": False, "format": schema,
                             "options": {"temperature": 0, "seed": 1}})
    return "fits" if json.loads(rep["message"]["content"])["answer"] == "silent" else "wrong"


if THINGS:
    JUDGE = THING_JUDGE


def judge(heard, sound):
    """A second question, apart from the pick (which nearly always picks something): does it pass?"""
    schema = {"type": "object", "properties": {"verdict": {"type": "string", "enum": ["fits", "rough", "wrong"]}}, "required": ["verdict"]}
    msg = [{"role": "system", "content": JUDGE}, {"role": "user", "content": "%s: %s\nThe recording: %s" % (SAID, heard, sound)}]
    rep = post("/api/chat", {"model": "waisad-storyteller", "messages": msg, "stream": False, "think": False, "format": schema,
                             "options": {"temperature": 0, "seed": 1}})
    return json.loads(rep["message"]["content"])["verdict"]


va = emb(abouts); vw = emb(words)
for w, v in zip(words, vw):
    near = sorted(((cos(v, b), a) for a, b in zip(abouts, va)), reverse=True)
    short = [a for c, a in near if c >= NEAR][:SHORTLIST]
    if not short and THINGS:
        verdict = silent(w)  # nothing near: silent in the game; right if it is
        lines.append("%-60s -> (nothing near)  [%s]" % (w[:60], verdict))
        if verdict != "fits":
            missed.append(w)
        continue
    if not short:
        lines.append("%-60s -> (nothing near)" % w[:60]); missed.append(w); continue
    schema = {"type": "object", "properties": {"sound": {"type": "string", "enum": short + ["none"]}}, "required": ["sound"]}
    msg = [{"role": "system", "content": ASK}, {"role": "user", "content": "%s: %s\nSounds: %s" % (SAID, w, "; ".join(short))}]
    rep = post("/api/chat", {"model": MODEL, "messages": msg, "stream": False, "think": False, "format": schema, "options": {"temperature": 0, "seed": 1}})
    picked = json.loads(rep["message"]["content"])["sound"]
    verdict = (silent(w) if picked == "none" else judge(w, picked)) if THINGS else "none" if picked == "none" else judge(w, picked)
    lines.append("%-60s -> %s  [%s]" % (w[:60], picked, verdict))
    if verdict != "fits":
        missed.append(w)
out = ROOT / "reports" / "sound_try"
out.mkdir(parents=True, exist_ok=True)
summary = "%d sounds: %d of %d %s get one that fits (%d%%)" % (len(sounds), len(words) - len(missed), len(words), "things (silent counted)" if THINGS else "heard things", round(100 * (len(words) - len(missed)) / max(1, len(words))))
lines.append(summary)
with open(out / "history.jsonl", "a", encoding="utf-8") as f:
    f.write(json.dumps({"sounds": len(sounds), "things" if THINGS else "heard": len(words), "missed": len(missed)}) + "\n")
(out / ("things_latest.txt" if THINGS else "latest.txt")).write_text("\n".join(lines) + "\n", encoding="utf-8")
print("\n".join(lines[-60:]))
