"""The paper try of the language: can the storyteller write a narration in building blocks?

Plan step 1. One small language of primitives (shapes and things, surfaces, scattering, paths
through space, particles, light, the traveller's own path), no menus of content: what concrete
looks like or which things fly is the model's to say. Each narration in
data/language_narrations.json is asked of a model, and the answers are written side by side
for reading, with a loose check of what a right reading has.

    python tools/language_try.py --prompts                       # the questions, for a blind reader
    python tools/language_try.py --model qwen3.5:9b              # 3 seeds, its own-words reading first
    python tools/language_try.py --model qwen3.5:9b --no-reading
    python tools/language_try.py --answers FILE --label blind-claude
    python tools/language_try.py --compare LABEL LABEL ...       # side by side, as Markdown

Results in reports/language_try/: each run's answers and checks, history.jsonl, and the
comparison.
"""

import argparse
import json
import pathlib
import time
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "language_try"
SERVER = "http://127.0.0.1:11434"

NUM = {"type": "number"}
WORDS = {"type": "string"}

SURFACE = {
    "type": "object",
    "description": "What a ground, a road or a thing's skin looks like.",
    "properties": {
        "what": {"type": "string", "description": "In plain words, what it is."},
        "colour": {"type": "string", "description": "#rrggbb"},
        "roughness": {"type": "number", "description": "0 glassy to 1 matt"},
        "pattern": {"type": "string", "enum": ["none", "noise", "tiles", "planks", "stripes", "cracks", "ripples"]},
        "pattern_scale_m": NUM,
        "liquid": {"type": "boolean"},
    },
    "required": ["what", "colour", "roughness", "pattern", "pattern_scale_m", "liquid"],
}

AT = {
    "type": "object",
    "description": "Where it is. stretch: the number of the traveller's stretch it's beside (0 first), or -1 for the place the traveller ends at. along: 0 to 1 along that stretch (at a place, 0). bearing_deg: from the way ahead, -90 left, 90 right, 0 ahead, 180 behind. distance_m from the way (or from where the traveller stops). height_m above the ground.",
    "properties": {"stretch": {"type": "integer"}, "along": NUM, "bearing_deg": NUM, "distance_m": NUM, "height_m": NUM},
    "required": ["stretch", "along", "bearing_deg", "distance_m", "height_m"],
}

PATH = {
    "type": "object",
    "description": "How it moves. still; circle (round where it is, radius_m); line (across, heading_deg from the way ahead); follow (keeps pace with the traveller for for_m metres, then goes its own way); spin (turns in place, or its moving parts do: what_spins). speed_m_s.",
    "properties": {
        "kind": {"type": "string", "enum": ["still", "circle", "line", "follow", "spin"]},
        "speed_m_s": NUM, "radius_m": NUM, "heading_deg": NUM, "for_m": NUM,
        "what_spins": {"type": "string", "description": "the part that turns, or '' for the whole"},
    },
    "required": ["kind", "speed_m_s", "radius_m", "heading_deg", "for_m", "what_spins"],
}

THING = {
    "type": "object",
    "description": "Anything there: a building, a creature, a boat, a wall, a tree, a flock. Made from its words.",
    "properties": {
        "id": WORDS,
        "what": {"type": "string", "description": "What it is, in a few plain words (it's designed from these)."},
        "count": {"type": "integer"},
        "size_m": {"type": "array", "items": NUM, "description": "width, depth, height of one"},
        "arrangement": {"type": "string", "enum": ["single", "ring", "line", "cluster", "scattered"], "description": "how the count are laid out; a ring goes round (a wall round a town)"},
        "extent_m": {"type": "number", "description": "how far the arrangement spreads (a ring's radius, a line's length)"},
        "hangs_on": {"type": "string", "description": "the id of the thing it's part of or hangs from, or ''"},
        "at": AT,
        "path": PATH,
        "surface": SURFACE,
    },
    "required": ["id", "what", "count", "size_m", "arrangement", "extent_m", "hangs_on", "at", "path", "surface"],
}

GROUND = {
    "type": "object",
    "description": "A stretch of ground: where, what it's made of, and what grows or lies scattered on it.",
    "properties": {
        "where": {"type": "string", "enum": ["everywhere", "left", "right", "ahead", "around the place"]},
        "stretch": {"type": "integer", "description": "the traveller's stretch it's beside, or -1 for the place"},
        "surface": SURFACE,
        "scatter": {"type": "array", "items": {"type": "object", "properties": {
            "what": WORDS, "per_100_m2": NUM, "size_m": NUM}, "required": ["what", "per_100_m2", "size_m"]}},
    },
    "required": ["where", "stretch", "surface", "scatter"],
}

STRETCH = {
    "type": "object",
    "description": "A stretch of the traveller's way.",
    "properties": {
        "length_m": NUM,
        "turn_deg": {"type": "number", "description": "how far the way turns over it: - left, + right; 180 doubles back"},
        "turn_radius_m": NUM,
        "climb_m": {"type": "number", "description": "how far it rises (- falls)"},
        "way": SURFACE,
        "way_width_m": NUM,
        "hides_what_follows": {"type": "boolean", "description": "does it end out of sight of what's next (a crest, a bend, a tunnel, fog)?"},
    },
    "required": ["length_m", "turn_deg", "turn_radius_m", "climb_m", "way", "way_width_m", "hides_what_follows"],
}

PARTICLES = {
    "type": "object",
    "properties": {
        "what": WORDS, "colour": WORDS, "size_m": NUM, "per_m3": NUM,
        "fall_m_s": {"type": "number", "description": "- rises"},
        "where": {"type": "string", "description": "'everywhere' or the id of what it comes from"},
    },
    "required": ["what", "colour", "size_m", "per_m3", "fall_m_s", "where"],
}

LIGHT = {
    "type": "object",
    "properties": {
        "sun_height_deg": NUM, "sun_colour": WORDS, "sky_colour": WORDS,
        "cloud": {"type": "number", "description": "0 to 1"}, "haze": {"type": "number", "description": "0 to 1"},
    },
    "required": ["sun_height_deg", "sun_colour", "sky_colour", "cloud", "haze"],
}


def schema(reading: bool) -> dict:
    props = {}
    if reading:
        props["reading"] = {"type": "string", "description": "First, in your own words: what the narration says about movement, what's there and where."}
    props["ends"] = {"type": "string", "enum": ["at a place", "on the way"]}
    props["place"] = {"type": "string", "description": "what the place is, in plain words, if the traveller ends at one, else ''"}
    props["stretches"] = {"type": "array", "items": STRETCH, "description": "the traveller's way during the narration, in order (none if they don't move)"}
    props["ground"] = {"type": "array", "items": GROUND}
    props["things"] = {"type": "array", "items": THING}
    props["particles"] = {"type": "array", "items": PARTICLES}
    props["light"] = LIGHT
    props["only_mentioned"] = {"type": "array", "items": WORDS, "description": "things named that aren't there now: remembered, behind, refused, hoped for"}
    return {"type": "object", "properties": props, "required": list(props)}


INSTRUCTIONS = """You turn a player's narration into a world a game will build. The player narrates a journey, and whatever they narrate happens. You write what the narration makes happen, in the building blocks described by the answer's schema: the traveller's way (stretches that turn and climb), the ground beside it (its surface and what's scattered on it), the things there (each with where it is, how it moves and its surface), particles (rain, snow, smoke, sparks...), and the light. Nothing is chosen from a list of kinds: say in plain words what each thing or surface is, and give the numbers for it. Be concrete and physical. Sizes in metres, colours as #rrggbb.

Where the traveller is before the narration: {where}. It is {time}, and the weather is {weather}.

Narration: "{narration}"
"""


def narrations() -> list:
    return json.loads((ROOT / "data" / "language_narrations.json").read_text(encoding="utf-8"))["narrations"]


def ask(model: str, prompt: str, reading: bool, seed: int) -> tuple:
    body = {"model": model, "messages": [{"role": "user", "content": prompt}], "stream": False, "think": False,
            "format": schema(reading), "options": {"temperature": 0.7, "seed": seed, "num_predict": 6144}}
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


def check(item: dict, ans: dict) -> list:
    """Loose checks of a reading, from the narration's expect: what a right reading has. Problems found."""
    if "error" in ans:
        return [ans["error"]]
    exp, problems = item["expect"], []
    if ans.get("ends") != exp["ends"]:
        problems.append("ends %s, not %s" % (ans.get("ends"), exp["ends"]))
    built = _words(ans, "things", "ground", "particles", "stretches", "place")
    for w in exp.get("has", []):
        if w not in built:
            problems.append("no %s" % w)
    for w in exp.get("not", []):
        if w in _words(ans, "ground", "things"):
            problems.append("has %s" % w)
    for w in exp.get("mentioned_only", []):
        if w in _words(ans, "things", "place"):
            problems.append("builds %s (only mentioned)" % w)
    things = ans.get("things", [])
    def thing(w):
        return next((t for t in things if w in (t.get("what", "") + " " + t.get("id", "")).lower()), None)
    if "path" in exp:
        t = thing(exp["has"][0])
        if t and t.get("path", {}).get("kind") != exp["path"]:
            problems.append("%s moves %s, not %s" % (exp["has"][0], t.get("path", {}).get("kind"), exp["path"]))
    if "airborne" in exp:
        t = thing(exp["airborne"])
        if t and float(t.get("at", {}).get("height_m", 0)) < 3:
            problems.append("%s on the ground" % exp["airborne"])
    if "ring" in exp:
        t = thing(exp["ring"])
        if t and t.get("arrangement") != "ring":
            problems.append("%s not a ring (%s)" % (exp["ring"], t.get("arrangement")))
    if "attached" in exp:
        t = thing(exp["attached"])
        if t is None or not t.get("hangs_on"):
            problems.append("%s not hung on anything" % exp["attached"])
    if "spins" in exp:
        t = thing(exp["spins"])
        parts = [x for x in things if t and x.get("hangs_on") == t.get("id")]
        if t and not any(x.get("path", {}).get("kind") == "spin" for x in [t] + parts):
            problems.append("%s doesn't turn" % exp["spins"])
    stretches = ans.get("stretches", [])
    if exp.get("sharp_turn") and not any(abs(float(s.get("turn_deg", 0))) >= 120 for s in stretches):
        problems.append("no turn of 120 degrees or more")
    if exp.get("climbs") and sum(float(s.get("climb_m", 0)) for s in stretches) <= 0:
        problems.append("doesn't climb")
    return problems


def compare(labels: list) -> None:
    runs = {lb: json.loads((OUT / ("%s.json" % _safe(lb))).read_text(encoding="utf-8")) for lb in labels}
    lines = ["# The language, on paper: %s" % ", ".join(labels), ""]
    lines.append("| Reader | Checks passed | Median s |")
    lines.append("|---|---|---|")
    for lb, run in runs.items():
        s = run["summary"]
        lines.append("| %s | %d of %d (%s%%) | %s |" % (lb, s["passed"], s["of"], s["pct"], s["median_s"] or ""))
    for item in narrations():
        lines += ["", "## %s" % item["id"], "", "*%s* (%s)" % (item["narration"], item["where"]), ""]
        for lb, run in runs.items():
            first = run["answers"].get(item["id"], [{}])[0]
            probs = run["checks"].get(item["id"], [[]])[0]
            lines.append("**%s**: %s" % (lb, "; ".join(probs) if probs else "checks pass"))
            lines.append("")
            lines.append("```json")
            lines.append(json.dumps(first, indent=1)[:4000])
            lines.append("```")
    path = OUT / "compare.md"
    path.write_text("\n".join(lines), encoding="utf-8")
    print("written", path)


def _safe(label: str) -> str:
    return label.replace(":", "_").replace("/", "_").replace(" ", "_")


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--prompts", action="store_true")
    p.add_argument("--model")
    p.add_argument("--no-reading", action="store_true")
    p.add_argument("--seeds", type=int, default=3)
    p.add_argument("--answers")
    p.add_argument("--label")
    p.add_argument("--compare", nargs="+")
    a = p.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    items = narrations()
    if a.compare:
        compare(a.compare)
        return
    reading = not a.no_reading
    if a.prompts:
        qs = [{"id": it["id"], "prompt": INSTRUCTIONS.format(**it)} for it in items]
        (OUT / "prompts.json").write_text(json.dumps({"schema": schema(True), "questions": qs}, indent=1), encoding="utf-8")
        print("%d questions and the schema in %s" % (len(qs), OUT / "prompts.json"))
        return
    times, answers = [], {}
    if a.answers:
        given = json.loads(pathlib.Path(a.answers).read_text(encoding="utf-8"))
        answers = {k: v if isinstance(v, list) else [v] for k, v in given.items()}
        label = a.label or pathlib.Path(a.answers).stem
    else:
        for it in items:
            for seed in range(1, a.seeds + 1):
                ans, secs = ask(a.model, INSTRUCTIONS.format(**it), reading, seed)
                times.append(secs)
                answers.setdefault(it["id"], []).append(ans)
            print(it["id"], "%.1fs" % times[-1], flush=True)
        label = a.label or "%s%s" % (a.model, "" if reading else " no-reading")
    checks = {it["id"]: [check(it, ans) for ans in answers.get(it["id"], [])] for it in items}
    passed = sum(1 for v in checks.values() for probs in v if not probs)
    n = sum(len(v) for v in checks.values())
    summary = {"label": label, "when": time.strftime("%Y-%m-%d %H:%M"), "passed": passed, "of": n,
               "pct": round(100 * passed / max(1, n), 1), "median_s": round(sorted(times)[len(times) // 2], 1) if times else None}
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
