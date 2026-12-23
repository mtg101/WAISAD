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
                                                # judged too when none (is it really silent?): reports/sound_try/things_latest.txt;
                                                # the judge scored against the eye's verdicts (tools/sound_eye.json)
    python tools/sound_try.py --things --judge-ask=wording.txt   # another wording for the judge, scored against the eye
    python tools/sound_try.py --things --eye-only --judge-ask=wording.txt   # only the things the eye judged (quick)
    python tools/sound_try.py --things --kept=copy.json   # a copy of kept.json, so a retrain's before and after judge the same things
    python tools/sound_try.py --things --kept=copy.json --export=dir/thing_sound.json   # half the things as the game asks, for training; the other half to measure on (dir/kept_measure.json)

    python tools/sound_try.py --judge-eye=tools/sound_eye_heard.json --judge=<model>   # a judge of heard picks scored against the eye

The judge is waisad-storyteller-2 (--judge=<model> for another), pinned so a retrained storyteller is judged as the one before was.
"""
import hashlib, json, math, pathlib, re, sys, urllib.request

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
JUDGE_MODEL = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--judge=")), "waisad-storyteller-2")  # pinned: the game's storyteller till 23 Dec's retrain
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
emb = lambda t: [e for i in range(0, len(t), 32) for e in post("/api/embed", {"model": "embeddinggemma", "input": t[i:i + 32], "options": {"num_gpu": 0}})["embeddings"]]  # 32 at a time: 276 in one ask crashed Ollama's embedder (23 Dec)
cos = lambda a, b: sum(x*y for x, y in zip(a, b)) / math.sqrt(sum(x*x for x in a) * sum(y*y for y in b))
if THINGS:
    import os
    KEPT = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--kept=")), os.path.expandvars(r"%APPDATA%/Godot/app_userdata/WAISAD/made/kept.json"))  # a copy, so before and after judge the same things
    words = set(json.load(open(KEPT, encoding="utf-8")))
EYE = json.load(open(ROOT / "tools/sound_eye.json", encoding="utf-8"))["sounds"] if THINGS else {}  # the eye's verdicts the judge was worded on
HELD = json.load(open(ROOT / "tools/sound_eye.json", encoding="utf-8")).get("held_out", {}) if THINGS else {}  # and those it never saw: its honest score
if "--eye-only" in sys.argv:  # only the things the eye judged: quick, for trying the judge's wording
    words = set(EYE) | set(HELD)
words = sorted(words)
missed = []
JUDGE = ("A game plays a recorded sound for what its story says is heard. Would a listener, told what's heard, take this "
         "recording for it? fits: yes, it passes for it. Near or far doesn't matter (the game plays it quieter or louder); where "
         "several things are heard, it fits if it's one of the main ones; and where the sound is the same, the place needn't match "
         "(wind over a hill and wind across open country sound alike). rough: the same family but plainly not it (a river for a "
         "waterfall, rain for hail); wrong: something else.")


THING_JUDGE = (  # 23 Dec: what the thing sounds like first, then fits or wrong; 54 of 66 with the eye (the wording before: 26, no fits)
    "A game plays a recorded sound from a thing in its scene, as the sound that thing makes while it stands there. "
    "First say in a few words what a passer-by would hear from that thing (a church: its bells; an inn: talk and "
    "laughter; a watermill: its wheel and the water; a flock: bleating; a well, a bench, a haystack, a lamp post: "
    "nothing of their own). Then the verdict: fits if the recording is that sound, near enough (the exact building, "
    "how near or far, how loud don't matter); wrong if it's something else: a sound only made when someone uses it "
    "or walks on it, the weather, or what its name happens to mention (a hamlet called Brookend isn't a brook).")
SILENT = ("A game shows a thing standing in a scene. Does it make a sound of its own that a passer-by would hear (a mill's wheel, "
          "a flock, an inn full of people, a fountain, church bells)? Most things are silent: a wall, a house, a well, a bench, a "
          "cart standing, a stone. Answer silent or sounds.")


def silent(thing):
    """Whether a thing the game leaves silent is: fits if it is, wrong if it plainly makes a sound."""
    schema = {"type": "object", "properties": {"answer": {"type": "string", "enum": ["silent", "sounds"]}}, "required": ["answer"]}
    msg = [{"role": "system", "content": SILENT}, {"role": "user", "content": "Thing: %s" % thing}]
    rep = post("/api/chat", {"model": JUDGE_MODEL, "messages": msg, "stream": False, "think": False, "format": schema,
                             "options": {"temperature": 0, "seed": 1}})
    return "fits" if json.loads(rep["message"]["content"])["answer"] == "silent" else "wrong"


if THINGS:
    JUDGE = THING_JUDGE
JUDGE = next((open(a.split("=", 1)[1], encoding="utf-8").read().strip() for a in sys.argv[1:] if a.startswith("--judge-ask=")), JUDGE)  # a wording to try
judged = {}  # thing -> (sound, verdict), for scoring the judge against the eye


def judge(heard, sound):
    """A second question, apart from the pick (which nearly always picks something): does it pass?"""
    verdicts = ["fits", "wrong"] if THINGS else ["fits", "rough", "wrong"]  # a thing's own sound or not: given rough, the 4B said it of most that fit
    schema = {"type": "object", "properties": {"verdict": {"type": "string", "enum": verdicts}}, "required": ["verdict"]}
    if THINGS:  # what the thing sounds like first, in its own words, then the verdict (asked straight, it said wrong of most that fit)
        schema = {"type": "object", "properties": {"thing_sounds_like": {"type": "string"}, "verdict": {"type": "string", "enum": verdicts}},
                  "required": ["thing_sounds_like", "verdict"]}
    msg = [{"role": "system", "content": JUDGE}, {"role": "user", "content": "%s: %s\nThe recording: %s" % (SAID, heard, sound)}]
    rep = post("/api/chat", {"model": JUDGE_MODEL, "messages": msg, "stream": False, "think": False, "format": schema,
                             "options": {"temperature": 0, "seed": 1}})
    return json.loads(rep["message"]["content"])["verdict"]


HEARD_EYE = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--judge-eye=")), "")
if HEARD_EYE and not THINGS:  # the judge of heard picks scored against the eye's verdicts on the same picks (23 Dec: a judge that's neither storyteller)
    eyed = json.load(open(HEARD_EYE, encoding="utf-8"))["picks"]
    said = [(e, judge(e["heard"], e["recording"])) for e in eyed]
    same = sum(1 for e, v in said if (v == "fits") == (e["eye"] == "fits"))
    exact = sum(1 for e, v in said if v == e["eye"])
    fit_n = sum(1 for e, v in said if e["eye"] == "fits")
    print("%s agrees with the eye on %d of %d picks, fits or not (fits %d of %d, not %d of %d); %d of %d exactly (fits, rough, wrong)" % (
        JUDGE_MODEL, same, len(said), sum(1 for e, v in said if e["eye"] == "fits" and v == "fits"), fit_n,
        sum(1 for e, v in said if e["eye"] != "fits" and v != "fits"), len(said) - fit_n, exact, len(said)))
    for e, v in said:
        if (v == "fits") != (e["eye"] == "fits"):
            print("  disagrees: %s -> %s (eye %s, judge %s)" % (e["heard"][:40], e["recording"][:40], e["eye"], v))
    sys.exit(0)
EXPORT = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--export=")), "")  # placed sounds for training: half the things, the other half kept to measure on
if EXPORT and THINGS:
    import random
    mixed = list(words)
    random.Random(23).shuffle(mixed)
    words, held = sorted(mixed[:len(mixed) // 2]), sorted(mixed[len(mixed) // 2:])
    kept_all = json.load(open(KEPT, encoding="utf-8"))
    pathlib.Path(EXPORT).with_name("kept_measure.json").write_text(json.dumps({w: kept_all[w] for w in held}), encoding="utf-8")
va = emb(abouts); vw = emb(words)
if EXPORT and THINGS:  # each as the game asks it, for Claude agents to answer (tools/questions_make.py joins them)
    rows = []
    for w, v in zip(words, vw):
        short = [a for c, a in sorted(((cos(v, b), a) for a, b in zip(abouts, va)), reverse=True) if c >= NEAR][:SHORTLIST]
        if short:
            rows.append({"id": "thing_sound_%s" % hashlib.md5(w.encode()).hexdigest()[:8], "question": "thing_sound", "words": w,
                         "messages": [{"role": "system", "content": ASK}, {"role": "user", "content": "%s: %s\nSounds: %s" % (SAID, w, "; ".join(short))}],
                         "schema": {"type": "object", "properties": {"sound": {"type": "string", "enum": short + ["none"]}}, "required": ["sound"]}})
    pathlib.Path(EXPORT).write_text(json.dumps({"how": "Answer each item's messages with one JSON object fitting its schema, as the storyteller would.", "items": rows}, indent=1), encoding="utf-8")
    print("%d of %d things to answer in %s; %d kept to measure on in kept_measure.json beside it" % (len(rows), len(words), EXPORT, len(held)))
    sys.exit(0)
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
    if picked != "none":
        judged[w] = (picked, verdict)
    lines.append("%-60s -> %s  [%s]" % (w[:60], picked, verdict))
    if verdict != "fits":
        missed.append(w)
out = ROOT / "reports" / "sound_try"
out.mkdir(parents=True, exist_ok=True)
summary = "%d sounds: %d of %d %s get one that fits (%d%%)" % (len(sounds), len(words) - len(missed), len(words), "things (silent counted)" if THINGS else "heard things", round(100 * (len(words) - len(missed)) / max(1, len(words))))
lines.append(summary)
for name, EYE in ((("the wording's own", EYE), ("held out", HELD)) if THINGS else ()):  # the judge against the eye, where the pick is the eye's: does it say what the eye does?
    scored = [(w, EYE[w]["eye"], v) for w, (p, v) in judged.items() if w in EYE and EYE[w]["sound"] == p and EYE[w]["eye"] != "either"]
    agree = [w for w, e, v in scored if (v == "fits") == (e == "fits")]
    fit_ok = sum(1 for w, e, v in scored if e == "fits" and v == "fits"); fit_n = sum(1 for w, e, v in scored if e == "fits")
    wrong_ok = sum(1 for w, e, v in scored if e == "wrong" and v != "fits"); wrong_n = len(scored) - fit_n
    lines.append("The judge agrees with the eye on %d of %d picks, %s (fits %d of %d, wrong %d of %d)" % (len(agree), len(scored), name, fit_ok, fit_n, wrong_ok, wrong_n))
    lines += ["  disagrees: %s -> %s (eye %s, judge %s)" % (w[:40], judged[w][0][:40], e, v) for w, e, v in scored if w not in agree]
with open(out / "history.jsonl", "a", encoding="utf-8") if "--eye-only" not in sys.argv else open(out / "eye_only.jsonl", "a", encoding="utf-8") as f:
    f.write(json.dumps({"sounds": len(sounds), "things" if THINGS else "heard": len(words), "missed": len(missed)}) + "\n")
(out / ("things_latest.txt" if THINGS else "latest.txt")).write_text("\n".join(lines) + "\n", encoding="utf-8")
print("\n".join(lines[-60:]))
