"""The paper try of the language: can the storyteller write a narration in building blocks?

One small language of primitives (shapes and things, surfaces, scattering, paths
through space, particles, light, the traveller's own path), no menus of content: what concrete
looks like or which things fly is the model's to say. Each narration in
data/language_narrations.json is asked of a model, and the answers are written side by side
for reading, with a loose check of what a right reading has.

    python tools/language_try.py --draft d2 --prompts            # the questions, for a blind reader
    python tools/language_try.py --draft d2 --model qwen3.5:9b   # 2 seeds, its own-words reading first
    python tools/language_try.py --draft d2 --model qwen3.5:9b --no-reading
    python tools/language_try.py --draft d2 --answers FILE --label "blind-claude d2"
    python tools/language_try.py --draft d2 --rescore LABEL      # check a run's answers again
    python tools/language_try.py --compare LABEL LABEL ...       # side by side, as Markdown

Each draft of the language is a file in tools/language_drafts/ (dN.py: its schema(reading) and
INSTRUCTIONS). The narrations come in two sets: "dev", which drafts are written against, and
"held", written at the same time and only ever scored, so a draft can't just learn the test; and
"back" (20 Dec), narrations about what's already round the traveller (their "around", given from
draft 25: does what's there keep its words and its side?).
Results in reports/language_try/: each run's answers and checks, history.jsonl, and the
comparison.
"""

import argparse
import importlib.util
import json
import pathlib
import re
import time
import urllib.request

import llama_server

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "language_try"
SERVER = "http://127.0.0.1:11434"

def draft(name: str):
    """A draft of the language: its module, with schema(reading) and INSTRUCTIONS."""
    path = ROOT / "tools" / "language_drafts" / ("%s.py" % name)
    spec = importlib.util.spec_from_file_location("draft_" + name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _asked(item: dict, lang=None) -> dict:
    """A narration's fields for the prompt: what the traveller rides, a horse-drawn carriage if not said;
    what's round them (from d25: the draft's AROUND, '' if the narration has none); the places been to
    and those pointed at (from d28: the draft's been())."""
    around = item.get("around", [])
    said = getattr(lang, "AROUND", "")
    been = lang.been(item.get("been", []), item.get("pointed", [])) if hasattr(lang, "been") else ""
    return {"riding": "in a horse-drawn carriage", **item,
            "heading": " heading %s" % item["heading"] if item.get("heading") else "",
            "around": said % "; ".join(around) if around and said else "", "been": been,
            "land": lang.land(item["land"]) if hasattr(lang, "land") and "land" in item else ""}


def _prompt(lang, item: dict) -> str:
    """The prompt for a narration: from d27 the field guide depends on what's round the traveller."""
    if hasattr(lang, "instructions"):
        return lang.instructions(item.get("around", [])).format(**_asked(item, lang))
    return lang.INSTRUCTIONS.format(**_asked(item, lang))


def _schema(lang, item: dict, reading: bool) -> dict:
    if hasattr(lang, "instructions"):
        return lang.schema(reading, item.get("around", []))
    return lang.schema(reading)


def narrations() -> list:
    return json.loads((ROOT / "data" / "language_narrations.json").read_text(encoding="utf-8"))["narrations"]


def ask(model: str, prompt: str, answer_schema: dict, seed: int, think: bool = False) -> tuple:
    if llama_server.is_llama(model):
        if think:
            raise SystemExit("thinking isn't offered for llama: models (llama_server.chat asks with it off)")
        text, timing = llama_server.chat([{"role": "user", "content": prompt}], answer_schema, 0.7, seed, 6144)
        try:
            return json.loads(text), timing["seconds"]
        except json.JSONDecodeError:
            return {"error": "no answer (%s tokens)" % timing["tokens"]}, timing["seconds"]
    body = {"model": model, "messages": [{"role": "user", "content": prompt}], "stream": False, "think": think,
            "format": answer_schema, "options": {"temperature": 0.7, "seed": seed, "num_predict": 12288 if think else 6144,
                                                 "num_ctx": 16384 if think else 8192}}  # as the storyteller's own (8,192 from 23 Dec)
    req = urllib.request.Request(SERVER + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    started = time.time()
    with urllib.request.urlopen(req, timeout=600) as r:
        reply = json.loads(r.read())
    try:
        return json.loads(reply["message"]["content"]), time.time() - started
    except json.JSONDecodeError:
        return {"error": "no answer (%s tokens, %s)" % (reply.get("eval_count"), reply.get("done_reason"))}, time.time() - started


def _words(ans: dict, *keys) -> str:
    return json.dumps({k: ans.get(k) for k in keys}).lower()


def _ends(value) -> str:
    """A draft's word for where the traveller ends, as the expectations say it."""
    value = str(value or "").lower()
    return "on the way" if ("on the way" in value or "travel" in value) else ("at a place" if value else "")


def _moves(path) -> str:
    """A draft's word for how a thing moves, as the expectations say it."""
    kind = str((path.get("kind") if isinstance(path, dict) else path) or "").lower()
    for word, canon in [("swing", "swing"), ("flap", "swing"), ("spin", "spin"), ("turn", "spin"), ("circl", "circle"), ("cross", "line"), ("line", "line"), ("pace", "follow"),
                        ("follow", "follow"), ("alongside", "follow"), ("still", "still")]:
        if word in kind:
            return canon
    return kind


def _arranged(value) -> str:
    value = str(value or "").lower()
    for word, canon in [("ring", "ring"), ("line", "line"), ("row", "line"), ("cluster", "cluster"), ("scatter", "scattered")]:
        if word in value:
            return canon
    return value


def _beyond(exp: dict, ans: dict, thing, problems: list) -> None:
    """The world beyond the scene and signs of people (drafts 46 and 47): lit now, dark, lit at dusk;
    what's seen far off (and not built), which way the traveller faces, the sun climbing or going
    down, the land's shape. A thing's lights: draft 46's lit windows on it, or draft 47's lights,
    the thing itself or one hanging on it giving light."""
    things = [t for t in ans.get("things", []) if isinstance(t, dict)]

    def lit(word, when):
        whole = next((t for t in things if not t.get("hangs_on") and re.search(r"(?<![a-z])" + word, (str(t.get("what", "")) + " " + str(t.get("id", ""))).lower())), None) or thing(word)
        if whole is None:
            return None
        windows = float(whole.get("lit_windows", 0) or 0) > 0
        old = windows if when == "now" else windows or bool(whole.get("lit_at_dusk", False))
        ways = ("now",) if when == "now" else ("now", "from dusk")
        own = str(whole.get("id", ""))
        on = [t for t in things if t is whole or (own and str(t.get("hangs_on", "")) == own)]
        return old or any(str(t.get("gives_light", "no")) in ways for t in on)
    for word in exp.get("lit", []):
        if lit(word, "now") is False:
            problems.append("%s not lit" % word)
    for word in exp.get("dark", []):
        if lit(word, "now"):
            problems.append("%s lit" % word)
    for word, lights in exp.get("dusk", []):
        got = lit(word, "dusk")
        if got is not None and got != (lights == "yes"):
            problems.append("%s lit at dusk %s" % (word, got))
    far = [str(f.get("what", "")).lower() for f in ans.get("far_off", []) if isinstance(f, dict)]
    for word in exp.get("far", []):
        if not any(word in f for f in far):
            problems.append("no %s far off (%s)" % (word, "; ".join(far) or "nothing"))
        elif thing(word):
            problems.append("%s built as a thing" % word)
    if "heading" in exp:
        got = ans.get("heading_deg")
        off = abs((float(got) - exp["heading"] + 180) % 360 - 180) if isinstance(got, (int, float)) else 999
        if off > 45:
            problems.append("heading %s, not %s" % (got, exp["heading"]))
    if "sun" in exp:
        going = str((ans.get("light") or {}).get("sun_going", "")) if isinstance(ans.get("light"), dict) else ""
        if going != exp["sun"]:
            problems.append("sun %r, not %s" % (going, exp["sun"]))
    if "lie" in exp:
        rises = [float(g.get("rise_m", 0) or 0) for g in ans.get("ground", []) if isinstance(g, dict)]
        rises += [float(st.get("climb_m", 0) or 0) for st in ans.get("stretches", []) if isinstance(st, dict)]
        shaped = any(abs(r) >= 3 for r in rises)
        if (exp["lie"] == "flat") == shaped:
            problems.append("land %s, not %s (%s)" % ("shaped" if shaped else "flat", exp["lie"], rises))
    if "swells" in exp:
        # How rolling the land is round here (draft 49's swells_m): level under 1 m.
        got = ans.get("swells_m")
        got = float(got) if isinstance(got, (int, float)) else None
        if got is None or (exp["swells"] == "level") != (got < 1):
            problems.append("swells %s, not %s" % (got, exp["swells"]))
    if "rises" in exp:
        # Which way the land beside the way goes from it (rise_m): a glen's sides rise, a cliff top falls away.
        sides = [float(g.get("rise_m", 0) or 0) for g in ans.get("ground", []) if isinstance(g, dict)]
        if not any(r >= 3 if exp["rises"] == "up" else r <= -3 for r in sides):
            problems.append("land beside the way not %s (%s)" % (exp["rises"], sides))


def check(item: dict, ans: dict) -> list:
    """Loose checks of a reading, from the narration's expect: what a right reading has. Problems found."""
    if "error" in ans:
        return [ans["error"]]
    exp, problems = item["expect"], []
    if _ends(ans.get("ends")) != exp["ends"]:
        problems.append("ends %s, not %s" % (ans.get("ends"), exp["ends"]))
    built = _words(ans, "things", "ground", "particles", "stretches", "place")
    for w in exp.get("has", []):
        if w not in built:
            problems.append("no %s" % w)
    for w in exp.get("not", []):
        if w in _words(ans, "ground", "things"):
            problems.append("has %s" % w)
    for w in exp.get("mentioned_only", []):
        # Built: named as a thing, or as the place, not only pointed at ("a signpost to the city").
        named = [re.split(r" (?:to|towards|for|pointing|leading|of) ", str(t.get("what", "")).lower())[0] + " " + str(t.get("id", "")).lower()
                 for t in ans.get("things", [])] + [str(ans.get("place", "")).lower()]
        if any(w in n for n in named):
            problems.append("builds %s (only mentioned)" % w)
    things = ans.get("things", [])
    def thing(w):
        # A word's start, so "crow" isn't the scarecrow.
        return next((t for t in things if re.search(r"(?<![a-z])" + w, (t.get("what", "") + " " + t.get("id", "")).lower())), None)
    for s in [s for g in ans.get("ground", []) if isinstance(g, dict) for s in g.get("scatter", []) if isinstance(s, dict)]:
        # Nothing both a thing and scattered: a well passed came as one well and a field of them.
        sw = str(s.get("what", "")).lower().strip()
        if sw and any(sw in str(t.get("what", "")).lower() for t in things if isinstance(t, dict)):
            problems.append("%s both a thing and scattered" % sw)
    for w in exp.get("stands", []):
        # Among the things, not only the ground: a forest drawn as fallen needles has no trees.
        if thing(w) is None:
            problems.append("%s not a thing" % w)
    if "path" in exp:
        word, kind = exp["path"] if isinstance(exp["path"], list) else (exp["has"][0], exp["path"])
        t = thing(word)
        moves = _moves((t or {}).get("path", {}))
        if t and moves != kind:
            problems.append("%s moves %s, not %s" % (word, moves, kind))
    if "airborne" in exp:
        t = thing(exp["airborne"])
        if t and float((t.get("at") or {}).get("height_m", t.get("height_m", 0)) or 0) <= 0.5:
            problems.append("%s on the ground" % exp["airborne"])
    if "ring" in exp:
        t = thing(exp["ring"])
        if t and _arranged(t.get("arrangement")) != "ring":
            problems.append("%s not a ring (%s)" % (exp["ring"], t.get("arrangement")))
    if "arranged" in exp:
        t = thing(exp["arranged"][0])
        if t and _arranged(t.get("arrangement")) != exp["arranged"][1]:
            problems.append("%s not a %s (%s)" % (exp["arranged"][0], exp["arranged"][1], t.get("arrangement")))
    for word, kind in exp.get("spread", []):
        # Each of a group its own way (draft 42): grouped creatures varied, rows lined up; no spread is all one way.
        t = thing(word)
        spread = float((t or {}).get("facing_spread_deg", 0) or 0)
        if t and kind == "varied" and spread < 45:
            problems.append("%s all one way (spread %g)" % (word, spread))
        if t and kind == "lined" and spread > 15:
            problems.append("%s not lined up (spread %g)" % (word, spread))
    for word in exp.get("later", []):
        # Moving a while after the scene's there (draft 44): a cart that leaves the yard later.
        t = thing(word)
        path = (t or {}).get("path", {}) if isinstance((t or {}).get("path", {}), dict) else {}
        if t and not float(path.get("starts_after_s", 0) or 0) > 0:
            problems.append("%s moves from the start (or never)" % word)
    for word in exp.get("swings", []):
        # Swinging or flapping in place (draft 44): washing, an inn sign, flags.
        t = thing(word)
        parts = [x for x in things if t and x.get("hangs_on") == t.get("id")]
        if t and not any(_moves(x.get("path", {})) == "swing" for x in [t] + parts):
            problems.append("%s doesn't swing (%s)" % (word, _moves(t.get("path", {}))))
    for word, kind in exp.get("reacts", []):
        # What it does as the traveller comes near (draft 44): yes, something; no, nothing.
        t = thing(word)
        path = (t or {}).get("path", {}) if isinstance((t or {}).get("path", {}), dict) else {}
        near = path.get("when_near", {}) if isinstance(path.get("when_near", {}), dict) else {}
        does = str(near.get("does", "nothing") or "nothing")
        if t and kind == "yes" and does == "nothing":
            problems.append("%s doesn't react" % word)
        if t and kind == "no" and does != "nothing":
            problems.append("%s reacts (%s)" % (word, does))
    _beyond(exp, ans, thing, problems)
    if "particles" in exp and not any(w in _words(ans, "particles") for w in exp["particles"]):
        problems.append("no particles of %s" % " or ".join(exp["particles"]))
    if "attached" in exp:
        t = thing(exp["attached"])
        whole = next((x for x in things if x is not t and exp["attached"] in str(x.get("what", "")).lower()), None)
        # Or one thing that is the whole with its part ("a balloon with its basket"): what it's named with is in it too.
        with_whole = t is not None and any(h != exp["attached"] and h in str(t.get("what", "")).lower() for h in exp.get("has", []))
        if whole is None and not with_whole and (t is None or not t.get("hangs_on")):
            problems.append("%s not hung on anything" % exp["attached"])
    if "spins" in exp:
        t = thing(exp["spins"])
        parts = [x for x in things if t and x.get("hangs_on") == t.get("id")]
        def spins(x):
            return _moves(x.get("path", {})) == "spin"
        if t and not any(spins(x) for x in [t] + parts):
            problems.append("%s doesn't turn" % exp["spins"])
    marks = any("already_there" in t for t in things)  # from d27, a thing says which one already round them it is
    for words in exp.get("same", []):
        # Already there, so the same one: every thing named for it keeps its words ("a stone church", not
        # "a church with tall windows", which would be made again); from d27, it's marked as that one
        # (then the game keeps the one drawn, whatever it's called now).
        head = words.split()[-1]
        for t in things:
            named = str(t.get("what", "")).lower().strip()
            if not re.search(r"(?<![a-z])" + head, named):
                continue
            if marks:
                if words not in str(t.get("already_there", "")).lower():
                    problems.append("%s drawn again as %s (already there: '%s')" % (words, named, t.get("already_there", "")))
            elif re.sub(r"^(a|an|the) ", "", named) != words:
                problems.append("%s named again as %s" % (words, named))
    if marks and item.get("around"):
        for w in exp.get("has", []):
            # New, so not one already there.
            t = thing(w)
            if t and str(t.get("already_there", "")):
                problems.append("%s marked as already there (%s)" % (w, t["already_there"]))
    if "named" in exp:
        # The place is a name: the one the narration gives, else one made up (not "a large village").
        place = str(ans.get("name", ans.get("place", ""))).strip()  # from d34 a field of its own
        if exp["named"] and exp["named"].lower() not in place.lower():
            problems.append("place %r, not named %s" % (place, exp["named"]))
        elif not exp["named"] and (not place or place[0] != place[0].upper() or place.lower().split()[0] in ("a", "an", "the")):
            problems.append("place %r is no name" % place)
    if "ways" in exp:
        # Going back the way they came: the way's words in this order over the stretches.
        ways = [str((st.get("way") or {}).get("what", "")).lower() for st in ans.get("stretches", []) if isinstance(st, dict)]
        at = 0
        for w in exp["ways"]:
            found = next((k for k in range(at, len(ways)) if w in ways[k]), None)
            if found is None:
                problems.append("way back not %s (%s)" % (", then ".join(exp["ways"]), ", then ".join(ways) or "no way"))
                break
            at = found
    for word, looks in exp.get("like", []):
        # Like the one at a place pointed at: the thing has its look.
        t = thing(word)
        if t and not any(w in str(t.get("what", "")).lower() for w in looks):
            problems.append("%s (%s) not like it: %s" % (word, t.get("what"), " or ".join(looks)))
    for word, hand in exp.get("sides", []):
        # A thing by its bearing from the way ahead (-90 left, 90 right); a ground by its where.
        t, got = thing(word), None
        if t:
            b = (float((t.get("at") or {}).get("bearing_deg", 0) or 0) + 180) % 360 - 180
            got = "right" if 15 <= b <= 165 else ("left" if -165 <= b <= -15 else "ahead or behind")
        else:
            g = next((g for g in ans.get("ground", []) if word in json.dumps(g.get("surface", "")).lower()), None)
            got = str(g.get("where", "")) if g else None
        if got is not None and got != hand:
            problems.append("%s on the %s, not the %s" % (word, got, hand))
    if exp.get("hazy") and float((ans.get("light") or {}).get("haze", 0) or 0) < 0.5 and not any(
            w in _words(ans, "things", "particles", "ground") for w in ["fog", "mist"]):
        problems.append("not hazy, no fog or mist")
    if exp.get("back_again") and ans.get("somewhere_new"):
        problems.append("somewhere new, though it's back at a place been to")
    if "somewhere_new" in ans:
        if exp.get("no_place") and ans["somewhere_new"]:
            problems.append("somewhere new, for a halt by the way or where it already was")
        if exp.get("new_place") and not ans["somewhere_new"]:
            problems.append("not somewhere new, though it arrives")
    elif exp.get("no_place") and str(ans.get("place", "")).strip():
        problems.append("a place (%s) for a stop by the way" % ans.get("place"))
    ride = re.findall(r"[a-z]+", str(ans.get("riding", "")).lower())
    twice = [t for t in ans.get("things", []) if ride and _moves(t.get("path", {})) == "follow" and ride[-1] in str(t.get("what", "")).lower()]
    if twice and "path" not in exp:
        problems.append("the ride (%s) is a thing too" % ans.get("riding"))
    if "riding" in exp and not any(re.search(r"(?<![a-z])" + w, str(ans.get("riding", "")).lower()) for w in exp["riding"]):
        problems.append("riding %s, not %s" % (ans.get("riding", "nothing"), " or ".join(exp["riding"])))
    # The senses (from d38): the ground round a thing, the weather, what's heard.
    grounds = [g for g in ans.get("ground", []) if isinstance(g, dict)]
    def round_of(word):
        # A ground round the thing: one saying it's round it (d38), or the thing's own (from d39).
        t = thing(word)
        own = (t or {}).get("own_ground")
        mine = [{"surface": own, "path_to_way": own.get("path_to_way")}] if isinstance(own, dict) and str(own.get("what", "")).strip() else []
        return mine + [g for g in grounds if t and str(g.get("round", "")).strip() and str(g.get("round", "")).strip() == str(t.get("id", "")).strip()]
    if "round" in exp:
        word, ground_word = exp["round"]
        if not any(ground_word in json.dumps(g.get("surface", "")).lower() for g in round_of(word)):
            problems.append("no %s round the %s" % (ground_word, word))
    if "path_to" in exp and not any(g.get("path_to_way") for g in round_of(exp["path_to"])):
        problems.append("no path to the %s" % exp["path_to"])
    for w in exp.get("no_thing", []):
        if any(re.search(r"(?<![a-z])" + w, str(t.get("what", "")).lower()) for t in things if isinstance(t, dict)):
            problems.append("%s is a thing" % w)
    for w in exp.get("no_particles", []):
        if w in _words(ans, "particles"):
            problems.append("still particles of %s" % w)
    if "weather" in exp and not any(w in json.dumps(ans.get("weather", "")).lower() for w in exp["weather"]):
        problems.append("weather %r, not %s" % (ans.get("weather", ""), " or ".join(exp["weather"])))
    heard = ans.get("heard") if isinstance(ans.get("heard"), dict) else {}
    if "heard" in exp and not any(w in json.dumps(heard).lower() for w in exp["heard"]):
        problems.append("heard %r, not %s" % (heard, " or ".join(exp["heard"])))
    if "music" in exp and bool(str(heard.get("music", "")).strip()) != exp["music"]:
        problems.append("music %r, though %s" % (heard.get("music", ""), "there's music" if exp["music"] else "there's none"))
    side_ways = [w for w in ans.get("side_ways", []) if isinstance(w, dict)] if isinstance(ans.get("side_ways"), list) else []
    if "side_ways" in exp and len(side_ways) < exp["side_ways"]:
        problems.append("%d side ways, not %d" % (len(side_ways), exp["side_ways"]))
    if exp.get("no_side_ways") and side_ways:
        problems.append("side ways on a plain way: %s" % ", ".join(str(w.get("what", "")) for w in side_ways))
    if exp.get("crossing") and not any(str(w.get("side", "")) == "both" for w in side_ways):
        problems.append("no way crossing on both sides")
    if exp.get("water_way") and not any(w.get("water") is True for w in side_ways):
        problems.append("no water among the side ways")
    stretches = ans.get("stretches", [])
    if exp.get("sharp_turn") and not any(abs(float(s.get("turn_deg", 0))) >= 120 for s in stretches):
        problems.append("no turn of 120 degrees or more")
    if exp.get("climbs") and sum(float(s.get("climb_m", 0)) for s in stretches) <= 0:
        problems.append("doesn't climb")
    if exp.get("falls") and sum(float(s.get("climb_m", 0)) for s in stretches) >= 0:
        problems.append("doesn't go down")
    if exp.get("straight") and any(abs(float(s.get("turn_deg", 0))) > 20 for s in stretches):
        problems.append("turns, though it's straight")
    return problems


def compare(labels: list) -> None:
    runs = {lb: json.loads((OUT / ("%s.json" % _safe(lb))).read_text(encoding="utf-8")) for lb in labels}
    lines = ["# The language, on paper: %s" % ", ".join(labels), ""]
    lines.append("| Reader | Passed | Dev | Held out | Leaving \"ends\" aside | Ran out | Median s | Median characters |")
    lines.append("|---|---|---|---|---|---|---|---|")
    for lb, run in runs.items():
        s = run["summary"]
        lines.append("| %s | %d of %d (%s%%) | %s | %s | %s | %s | %s | %s |" % (
            lb, s["passed"], s["of"], s["pct"], s.get("dev", ""), s.get("held", ""), s.get("no_ends", ""),
            s.get("ran_out", ""), s["median_s"] or "", s.get("median_chars", "")))
    for item in narrations():
        lines += ["", "## %s" % item["id"], "", "*%s* (%s)" % (item["narration"], item["where"]), ""]
        for lb, run in runs.items():
            first = (run["answers"].get(item["id"]) or [{}])[0]
            probs = (run["checks"].get(item["id"]) or [[]])[0]
            lines.append("**%s**: %s" % (lb, "; ".join(probs) if probs else "checks pass"))
            lines.append("")
            lines.append("```json")
            lines.append(json.dumps(first, indent=1)[:4000])
            lines.append("```")
    path = OUT / "compare.md"
    path.write_text("\n".join(lines), encoding="utf-8")
    print("written", path)


FULL = None  # a draft that leaves defaults out (draft 50 on) fills them in before the checks: its full(answer)


def _safe(label: str) -> str:
    return label.replace(":", "_").replace("/", "_").replace(" ", "_")


def summarise(label: str, items: list, answers: dict, times: list) -> dict:
    """Checks every answer; the run's summary, and its checks."""
    checks = {it["id"]: [check(it, FULL(ans) if FULL and isinstance(ans, dict) else ans) for ans in answers.get(it["id"], [])] for it in items}
    def passed(ids, keep=lambda p: True):
        return sum(1 for k in ids for probs in checks[k] if not [p for p in probs if keep(p)])
    def of(ids):
        return sum(len(checks[k]) for k in ids)
    dev = [it["id"] for it in items if it.get("set", "dev") == "dev"]
    held = [it["id"] for it in items if it.get("set") == "held"]
    back = [it["id"] for it in items if it.get("set") == "back"]
    ret = [it["id"] for it in items if it.get("set") == "return"]
    names = [it["id"] for it in items if it.get("set") == "names"]
    n = of(checks)
    chars = sorted(len(json.dumps(a)) for v in answers.values() for a in v if "error" not in a)
    summary = {"label": label, "when": time.strftime("%Y-%m-%d %H:%M"), "passed": passed(checks), "of": n,
               "pct": round(100 * passed(checks) / max(1, n), 1),
               "dev": "%d of %d" % (passed(dev), of(dev)), "held": "%d of %d" % (passed(held), of(held)) if held else "",
               "back": "%d of %d" % (passed(back), of(back)) if back else "",
               "return": "%d of %d" % (passed(ret), of(ret)) if ret else "",
               "names": "%d of %d" % (passed(names), of(names)) if names else "",
               "no_ends": "%d of %d" % (passed(checks, lambda p: not p.startswith("ends ")), n),
               "ran_out": sum(1 for v in answers.values() for a in v if "error" in a),
               "median_s": round(sorted(times)[len(times) // 2], 1) if times else None,
               "median_chars": chars[len(chars) // 2] if chars else None}
    return summary, checks


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--draft", default="d1")
    p.add_argument("--prompts", action="store_true")
    p.add_argument("--model")
    p.add_argument("--no-reading", action="store_true")
    p.add_argument("--think", action="store_true", help="let the model think first")
    p.add_argument("--seeds", type=int, default=2)
    p.add_argument("--first-seed", type=int, default=1, help="the seeds run from this one (for more tries of a run)")
    p.add_argument("--answers")
    p.add_argument("--rescore")
    p.add_argument("--label")
    p.add_argument("--compare", nargs="+")
    p.add_argument("--set", default="", help="only this set of narrations (dev or held)")
    p.add_argument("--only", default="", help="only these narrations (ids, comma-separated)")
    p.add_argument("--been", default="", help="a place been to and its way back, for narrations that don't say ('place: way, way'): from draft 28")
    p.add_argument("--around", default="", help="what's round the traveller, for narrations that don't say ('; '-separated): from draft 25")
    a = p.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    items = [it for it in narrations() if (not a.set or it.get("set", "dev") == a.set) and (not a.only or it["id"] in a.only.split(","))]
    if a.around:
        items = [{"around": a.around.split("; "), **it} for it in items]
    if a.been:
        called, _, back = a.been.partition(": ")
        items = [{"been": [{"called": called, "back": back.split(", ") if back else []}], **it} for it in items]
    if a.compare:
        compare(a.compare)
        return
    lang = draft(a.draft)
    global FULL
    FULL = getattr(lang, "full", None)
    reading = not a.no_reading
    if a.prompts:
        qs = [{"id": it["id"], "prompt": _prompt(lang, it)} for it in items]
        path = OUT / ("prompts_%s.json" % a.draft)
        path.write_text(json.dumps({"schema": lang.schema(True), "questions": qs}, indent=1), encoding="utf-8")
        print("%d questions and the schema in %s" % (len(qs), path))
        return
    times, answers = [], {}
    if a.rescore:
        old = json.loads((OUT / ("%s.json" % _safe(a.rescore))).read_text(encoding="utf-8"))
        answers, label = old["answers"], a.rescore
    elif a.answers:
        given = json.loads(pathlib.Path(a.answers).read_text(encoding="utf-8"))
        answers = {k: v if isinstance(v, list) else [v] for k, v in given.items()}
        label = a.label or pathlib.Path(a.answers).stem
    else:
        label = a.label or "%s %s%s%s" % (a.model, a.draft, "" if reading else " no-reading", " think" if a.think else "")
        for it in items:
            for seed in range(a.first_seed, a.first_seed + a.seeds):
                ans, secs = ask(a.model, _prompt(lang, it), _schema(lang, it, reading), seed, a.think)
                times.append(secs)
                answers.setdefault(it["id"], []).append(ans)
            print(it["id"], "%.1fs" % times[-1], flush=True)
    summary, checks = summarise(label, items, answers, times)
    if a.rescore:
        summary["median_s"] = old["summary"].get("median_s")
    (OUT / ("%s.json" % _safe(label))).write_text(json.dumps({"summary": summary, "answers": answers, "checks": checks}, indent=1), encoding="utf-8")
    with (OUT / "history.jsonl").open("a", encoding="utf-8") as h:
        h.write(json.dumps(summary) + "\n")
    print(json.dumps(summary))
    for k, v in checks.items():
        for probs in v:
            if probs:
                print("  %s: %s" % (k, "; ".join(probs)))


if __name__ == "__main__":
    main()
