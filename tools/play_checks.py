"""The play checks (plan: "Then: improving"): each issue noted in play has a short scripted play that
shows it (data/play_checks.json), said line by line through the whole game with the live model
(tools/autoplay.py --lines), and checks that say whether it happened: from the run log here, and from
pictures, which an eye (Claude, reading them blind to what's being fixed) answers one question each.
Each play runs three times (runs vary); an issue counts as seen in 2 of 3. A fix is measured on its
own play before and after.

    python tools/play_checks.py                       # every play, three runs each, then the report
    python tools/play_checks.py --only footsteps,train --runs 1
    python tools/play_checks.py --no-pictures         # headless only: the log's checks, no window, no eye
    python tools/play_checks.py --free 40             # and a free play of 40 turns (the save's growth)
    python tools/play_checks.py --report <folder>     # the report again, from a run's folder
    python tools/play_checks.py --eye <folder> <verdicts.json>   # the eye's answers into the report
    python tools/play_checks.py --self-test           # each check on made-up logs (run_tests.py runs it)
    python tools/play_checks.py --fake --runs 1       # the whole tool tried on the fake AI, headless

    -> reports/play_checks/<time>/report.md, runs.json, and for the eye eye/questions.json and the
       pictures (each {"id", "picture", "ask"}; verdicts: [{"id", "seen": true|false, "why"}]).

Plays with pictures run in a window kept behind whatever's in front (tools/launch_quietly.py --behind),
the rest headless. The graphics card's checked first (--anyway to run regardless).
"""

import argparse
import json
import math
import shutil
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

ROOT = Path(__file__).resolve().parent.parent
PLAYS = ROOT / "data" / "play_checks.json"
OUT = ROOT / "reports" / "play_checks"
STAYING = "stopped or staying"
MOVED_IN_PLACE_M = 60.0  # a walk within a place: a village is about 80 m across
SAME_COLOUR = 40.0  # how far apart two colours (0 to 255 each) may be and still be the same green
DARK_SUN_DEG = 15.0  # a "bright" morning's sun is higher than this
HIGH_SUN_DEG = 60.0  # the clock's noon: a sun said higher is drawn lower
SMALLEST_SCENE_M = 100.0


# --- The log, cut into the play's lines ---

def read(log):
    lines = []
    for raw in Path(log).read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            lines.append(json.loads(raw))
        except json.JSONDecodeError:
            pass
    return lines


def turns_of(events):
    """The play's turns: each line said (autoplay_said), its events up to the next, and the
    storyteller's answer to it (its first understood reading; {} if none)."""
    turns, now = [], None
    for e in events:
        if e.get("event") == "autoplay_said":
            now = {"said": e.get("said", ""), "events": [], "answer": {}}
            turns.append(now)
        elif now is not None:
            now["events"].append(e)
            if e.get("event") == "language" and e.get("ok") and not now["answer"]:
                now["answer"] = e.get("answer", {}) or {}
    return turns


def _num(v, default=0.0):
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def _colour(hexed):
    h = str(hexed).lstrip("#")
    if len(h) != 6:
        return None
    try:
        return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    except ValueError:
        return None


def _things(answer):
    return [t for t in answer.get("things", []) if isinstance(t, dict)]


def _turn(turns, line):
    return turns[line - 1] if 0 < line <= len(turns) else None


def _scene_m(answer):
    return max(SMALLEST_SCENE_M, sum(_num(s.get("length_m")) for s in answer.get("stretches", []) if isinstance(s, dict)))


# --- The checks: each (events, turns, args) -> (seen: True/False/None for can't tell, evidence) ---

def lost_reading(events, turns, args):
    """Every line said has its reading (golden rule 1): one that timed out or ran on is dropped."""
    lost = []
    for n, t in enumerate(turns, 1):
        if not t["answer"]:
            why = [str(e.get("error", "")) for e in t["events"] if e.get("event") in ("language", "language_again") and e.get("error")]
            lost.append(f"line {n} \"{t['said']}\" had no reading" + (f" ({why[-1]})" if why else ""))
    return (bool(lost), lost) if turns else (None, ["no lines said"])


def held_up(events, turns, args):
    """Old things made whole while this play's things wait to be made (golden rule 5)."""
    waiting, seen = {}, []
    for e in events:
        kind, what = e.get("event"), str(e.get("what", ""))
        if kind == "design" and e.get("ok"):
            waiting[what] = e.get("at_ms", 0)
        elif kind in ("made", "made_skipped"):
            waiting.pop(what, None)
        elif kind == "made_whole" and waiting and what not in waiting:
            first = min(waiting, key=waiting.get)
            seen.append(f"\"{what}\" made whole ({_num(e.get('ms')) / 1000:.0f} s) while \"{first}\" waited"
                        + (f" and {len(waiting) - 1} more" if len(waiting) > 1 else ""))
    return bool(seen), seen


def high_sun(events, turns, args):
    """A sun said above the clock's noon (60°), drawn lower than said: fixed only if it's seen."""
    seen = [f"line {n}: sun {_num(t['answer'].get('light', {}).get('sun_height_deg')):g}°" for n, t in enumerate(turns, 1)
            if _num(t["answer"].get("light", {}).get("sun_height_deg")) > HIGH_SUN_DEG]
    return bool(seen), seen


def too_big(events, turns, args):
    """No thing bigger than the scene it's in (land given as a thing: 'rolling fields' 300 by 400 m)."""
    seen = []
    for n, t in enumerate(turns, 1):
        scene = _scene_m(t["answer"])
        expected = [e for e in t["events"] if e.get("event") == "expected"]
        # The expected things are logged by name, their sizes beside them in order (`sizes`).
        things = [("", x) for x in _things(t["answer"])] + [("expected ", {"what": w, "size_m": s}) for e in expected
                                                              for w, s in zip(e.get("things", []), e.get("sizes", []))]
        for whose, x in things:
            size = [_num(v) for v in x.get("size_m", [])][:2]
            if size and max(size) > scene:
                seen.append(f"line {n}: {whose}\"{x.get('what', '')}\" {' by '.join(f'{v:g}' for v in size)} m in a {scene:g} m scene")
    return bool(seen), seen


def one_sound_two_layers(events, turns, args):
    """One sound playing from two layers at once (footsteps from the ride and from what's heard round)."""
    now, seen = {}, []
    for e in events:
        if e.get("event") != "sound":
            continue
        now[str(e.get("layer", ""))] = str(e.get("picked", "") or "")
        playing = [(layer, picked) for layer, picked in now.items() if picked]
        for i, (a, pa) in enumerate(playing):
            for b, pb in playing[i + 1:]:
                if pa == pb:
                    note = f"\"{pa}\" on {a} and {b}"
                    if note not in seen:
                        seen.append(note)
    return bool(seen), seen


def stays_in_place(events, turns, args):
    """From line `from` on, the traveller stays in the place arrived at: no new place, no stretch of
    road longer than a walk within it (golden rule 1: they said they're staying)."""
    start = int(args.get("from", 2))
    arrived = _turn(turns, start - 1)
    if arrived is None or not arrived["answer"]:
        return None, [f"line {start - 1} had no reading"]
    place = str(arrived["answer"].get("place", ""))
    seen = []
    for n in range(start, len(turns) + 1):
        a = turns[n - 1]["answer"]
        if not a:
            continue
        road = sum(_num(s.get("length_m")) for s in a.get("stretches", []) if isinstance(s, dict))
        if a.get("somewhere_new") or str(a.get("place", "")) not in ("", place):
            seen.append(f"line {n}: somewhere new, \"{a.get('place', '')}\" (was \"{place}\")")
        elif str(a.get("ends", "")) != STAYING:
            seen.append(f"line {n}: ends \"{a.get('ends', '')}\"")
        elif road > MOVED_IN_PLACE_M:
            seen.append(f"line {n}: {road:g} m of road, staying in a place")
    return bool(seen), seen


def thing_said(events, turns, args):
    """The thing said on line `line` is a thing in the scene, not only mentioned."""
    t, word = _turn(turns, int(args["line"])), str(args["word"]).lower()
    if t is None or not t["answer"]:
        return None, [f"line {args['line']} had no reading"]
    if any(word in str(x.get("what", "")).lower() for x in _things(t["answer"])):
        return False, []
    mentioned = [str(m) for m in t["answer"].get("only_mentioned", []) if word in json.dumps(m).lower()]
    return True, [f"line {args['line']}: no {word} among the things" + (f"; only mentioned: {mentioned[0]}" if mentioned else "")]


def nothing_on_the_way(events, turns, args):
    """Nothing standing on the way: a thing ahead or behind within the scene (within 30° of the way,
    where it isn't moved off to a side) closer to the way's middle than half the way and half itself;
    a line of them laid along it."""
    seen = []
    for n, t in enumerate(turns, 1):
        a = t["answer"]
        widths = [_num(s.get("way_width_m"), 4.0) for s in a.get("stretches", []) if isinstance(s, dict)] or [4.0]
        for x in _things(a):
            at = x.get("at", {}) if isinstance(x.get("at"), dict) else {}
            arrangement = str(x.get("arrangement", ""))
            if arrangement not in ("just one", "in a line") or _num(at.get("height_m")) > 0:
                continue
            bearing = math.radians(_num(at.get("bearing_deg")))
            if abs(math.sin(bearing)) >= 0.5 or _num(at.get("distance_m")) > _scene_m(a):
                continue
            stretch = int(_num(at.get("stretch"), -1))
            half = widths[stretch if 0 <= stretch < len(widths) else -1] / 2
            size = [_num(v) for v in x.get("size_m", [])] or [1.0]
            across = abs(_num(at.get("distance_m")) * math.sin(bearing))
            if across < half + size[0] / 2:
                seen.append(f"line {n}: \"{x.get('what', '')}\" ({arrangement}, x{_num(x.get('count'), 1):g}) at bearing "
                            f"{_num(at.get('bearing_deg')):g}°, {_num(at.get('distance_m')):g} m: {across:.1f} m from the way's middle")
    return bool(seen), seen


def new_names(events, turns, args):
    """Each new place gets a name not used before (an old place's first name came again)."""
    seen = [f"\"{e.get('asked', '')}\" asked again (was \"{e.get('was', '')}\")" for e in events if e.get("event") == "place_name" and e.get("asked_again")]
    names = [str(t["answer"].get("place", "")) for t in turns if t["answer"].get("somewhere_new") and t["answer"].get("place")]
    seen += [f"\"{name}\" named twice" for name in sorted(set(names)) if names.count(name) > 1]
    return bool(seen), seen


def same_ground(events, turns, args):
    """The same ground said again comes back the same colour."""
    word, colours = str(args["word"]).lower(), []
    for line in args["lines"]:
        t = _turn(turns, int(line))
        grounds = [g for g in (t["answer"].get("ground", []) if t else []) if isinstance(g, dict)]
        found = [g.get("surface", {}) for g in grounds if word in str(g.get("surface", {}).get("what", "")).lower()]
        if not found:
            return None, [f"line {line}: no {word} in the ground"]
        colours.append((line, found[0].get("what", ""), found[0].get("colour", "")))
    a, b = _colour(colours[0][2]), _colour(colours[-1][2])
    if a is None or b is None:
        return None, ["a colour that isn't one"]
    apart = math.dist(a, b)
    return apart > SAME_COLOUR, [f"line {c[0]}: {c[1]} {c[2]}" for c in colours] + [f"{apart:.0f} apart"]


def bright(events, turns, args):
    """A bright morning said comes back bright (the light sticking at dusk)."""
    t = _turn(turns, int(args["line"]))
    if t is None or not t["answer"]:
        return None, [f"line {args['line']} had no reading"]
    sun = _num(t["answer"].get("light", {}).get("sun_height_deg"))
    return sun < DARK_SUN_DEG, [f"line {args['line']}: sun {sun:g}°"]


def far_off(events, turns, args):
    """What's seen on the horizon is a far thing (far_off), not a thing nearby."""
    t, word = _turn(turns, int(args["line"])), str(args["word"]).lower()
    if t is None or not t["answer"]:
        return None, [f"line {args['line']} had no reading"]
    if word in json.dumps(t["answer"].get("far_off", [])).lower():
        return False, []
    near = [x for x in _things(t["answer"]) if word in str(x.get("what", "")).lower()]
    return True, [f"line {args['line']}: no {word} far off" + (f"; a thing {_num(near[0].get('at', {}).get('distance_m')):g} m away" if near else "")]


def save_growth(events, turns, args):
    """The save grows no faster later in the journey than early on (a kilobyte a narration)."""
    points = [(int(_num(e.get("told"))), _num(e.get("save_kb"))) for e in events if e.get("event") == "health" and _num(e.get("told")) > 0]
    points = sorted(dict(points).items())
    if len(points) < 6:
        return None, [f"only {len(points)} readings of the save"]
    mid = len(points) // 2

    def rate(part):
        (t0, k0), (t1, k1) = part[0], part[-1]
        return (k1 - k0) / (t1 - t0) if t1 > t0 else 0.0
    early, late = rate(points[:mid + 1]), rate(points[mid:])
    return late > early * 1.5 and late > 0.5, [f"{early:.2f} KB a narration early, {late:.2f} late; {points[-1][1]:g} KB after {points[-1][0]}"]


CHECKS = {f.__name__: f for f in (lost_reading, held_up, high_sun, too_big, one_sound_two_layers, stays_in_place, thing_said,
                                  nothing_on_the_way, new_names, same_ground, bright, far_off, save_growth)}


def check_run(play, every, events):
    turns = turns_of(events)
    out = []
    for c in play.get("checks", []) + [c for c in every if c not in play.get("checks", [])]:
        seen, evidence = CHECKS[c["check"]](events, turns, c)
        out.append({"check": c["check"], "args": {k: v for k, v in c.items() if k != "check"}, "seen": seen, "evidence": evidence[:6]})
    return out


# --- Running the plays ---

def run(args):
    import autoplay
    import card
    from run_tests import godot_binary
    why = "" if args.fake else card.busy(own=autoplay.OWN)
    if why:
        print(f"The graphics card isn't quiet: {why}.")
        if not args.anyway:
            sys.exit("Stopped. Close it, or add --anyway.")
    spec = json.loads(PLAYS.read_text(encoding="utf-8"))
    plays = [p for p in spec["plays"] if not args.only or p["id"] in args.only.split(",")]
    folder = OUT / time.strftime("%Y-%m-%d_%H-%M")
    folder.mkdir(parents=True, exist_ok=True)
    (ROOT / "reports" / ".gdignore").touch()
    godot = godot_binary("")
    autoplay.imported(godot)
    runs = []
    total = len(plays) * args.runs + (1 if args.free else 0)
    for play in plays:
        pictures = bool(play.get("eye")) and not args.no_pictures and not args.fake
        lines = folder / f"{play['id']}.lines.json"
        lines.write_text(json.dumps(play["lines"], indent=1), encoding="utf-8")
        for n in range(1, args.runs + 1):
            print(f"[{len(runs) + 1} of {total}] {play['id']} run {n}" + (" (pictures)" if pictures else ""), flush=True)
            shots = folder / "shots" / f"{play['id']}_{n}" if pictures else None
            log = autoplay.play(godot, speed=1.0 if pictures else 4.0, lines=str(lines),
                                settle=float(play.get("settle", 30)) if pictures else 0.0, shots=str(shots) if shots else "", fake=args.fake)
            runs.append({"play": play["id"], "run": n, "log": log.relative_to(ROOT).as_posix() if log else "",
                         "shots": shots.relative_to(ROOT).as_posix() if shots else ""})
            (folder / "runs.json").write_text(json.dumps({"runs": runs}, indent=1), encoding="utf-8")
    if args.free:
        print(f"[{total} of {total}] a free play of {args.free} turns", flush=True)
        log = autoplay.play(godot, turns=args.free, speed=4.0, fake=args.fake)
        runs.append({"play": "free", "run": 1, "log": log.relative_to(ROOT).as_posix() if log else "", "shots": ""})
        (folder / "runs.json").write_text(json.dumps({"runs": runs}, indent=1), encoding="utf-8")
    print(report(folder))


def eye_questions(folder, spec, runs):
    """The pictures and their questions, for the eye: copied under neutral names, so the eye reads
    each without knowing the play's issue or which round it's from."""
    eye = folder / "eye"
    plays = {p["id"]: p for p in spec["plays"]}
    questions = []
    for r in runs:
        play = plays.get(r["play"], {})
        for ask in play.get("eye", []):
            picture = ROOT / r["shots"] / f"line_{ask['line']:02d}.png" if r["shots"] else None
            if picture is None or not picture.exists():
                continue
            eye.mkdir(exist_ok=True)
            qid = f"{r['play']}_{r['run']}_{ask['line']}"
            shutil.copy(picture, eye / f"{len(questions) + 1:03d}.png")
            questions.append({"id": qid, "picture": f"{len(questions) + 1:03d}.png", "said": play["lines"][ask["line"] - 1], "ask": ask["ask"]})
    if questions:
        (eye / "questions.json").write_text(json.dumps({"how": "Look at each picture and answer its question: seen is true if what's asked "
                                                        "about is there (the problem), false if not. Reply [{\"id\", \"seen\", \"why\"}].",
                                                        "questions": questions}, indent=1), encoding="utf-8")
    return questions


def counted(seen_runs, runs):
    """Seen in 2 of 3 runs counts (one run: that run)."""
    return seen_runs >= max(1, round(runs * 2 / 3))


def report(folder):
    folder = Path(folder).resolve()
    spec = json.loads(PLAYS.read_text(encoding="utf-8"))
    runs = json.loads((folder / "runs.json").read_text(encoding="utf-8"))["runs"]
    plays = {p["id"]: p for p in spec["plays"]} | {"free": {"id": "free", "issue": "A free play (the save's growth)", "lines": [],
                                                           "checks": [{"check": "save_growth"}]}}
    verdicts = {}
    if (folder / "eye" / "verdicts.json").exists():
        verdicts = {v["id"]: v for v in json.loads((folder / "eye" / "verdicts.json").read_text(encoding="utf-8"))}
    questions = eye_questions(folder, spec, runs)
    md = [f"# The play checks: {folder.name}", "", f"{len(runs)} runs of {len({r['play'] for r in runs})} plays; "
          "an issue counts as seen in 2 of 3 runs. Lines from data/play_checks.json.", ""]
    summary, detail = [], []
    every = spec.get("every_play", [])
    for pid in dict.fromkeys(r["play"] for r in runs):
        play, mine = plays[pid], [r for r in runs if r["play"] == pid]
        results = []
        for r in mine:
            events = read(ROOT / r["log"]) if r["log"] and (ROOT / r["log"]).exists() else []
            results.append(check_run(play, every if pid != "free" else [], events) if events else [])
        detail.append(f"## {play['issue']} (`{pid}`)")
        for c in play.get("checks", []) + ([c for c in every if c not in play.get("checks", [])] if pid != "free" else []):
            got = [next((x for x in res if x["check"] == c["check"] and x["args"] == {k: v for k, v in c.items() if k != "check"}), None) for res in results]
            told = [g for g in got if g and g["seen"] is not None]
            seen = [g for g in told if g["seen"]]
            verdict = "can't tell" if not told else ("SEEN" if counted(len(seen), len(told)) else "not seen")
            name = c["check"] + (f" ({', '.join(f'{k} {v}' for k, v in c.items() if k != 'check')})" if len(c) > 1 else "")
            line = f"- **{name}:** {verdict}, {len(seen)} of {len(told)} runs"
            if c in play.get("checks", []) or seen:
                detail.append(line)
                for g in (seen or told or [x for x in got if x])[:1]:
                    detail += [f"  - {ev}" for ev in g["evidence"]]
            if c in play.get("checks", []):
                summary.append(f"- {play['issue']}: **{verdict}** ({c['check']}, {len(seen)} of {len(told)})")
            elif seen:
                summary.append(f"- In `{pid}`, {c['check']}: **{verdict}** ({len(seen)} of {len(told)})")
        for ask in play.get("eye", []):
            answers = [verdicts.get(f"{pid}_{r['run']}_{ask['line']}") for r in mine]
            given = [a for a in answers if a]
            asked = sum(1 for q in questions if q["id"].startswith(f"{pid}_") and q["id"].endswith(f"_{ask['line']}"))
            if not given:
                state = f"waiting ({asked} pictures to judge)" if asked else "no pictures (headless)"
                detail.append(f"- **eye, line {ask['line']}:** {state}: {ask['ask']}")
                continue
            seen = [a for a in given if a.get("seen")]
            verdict = "SEEN" if counted(len(seen), len(given)) else "not seen"
            detail.append(f"- **eye, line {ask['line']}:** {verdict}, {len(seen)} of {len(given)}: {ask['ask']}")
            detail += [f"  - {a.get('why', '')}" for a in (seen or given)[:2]]
            summary.append(f"- {play['issue']} (eye, line {ask['line']}): **{verdict}** ({len(seen)} of {len(given)})")
        detail += [f"- run {r['run']}: {r['log'] or 'no log'}" + (f", pictures {r['shots']}" if r["shots"] else "") for r in mine] + [""]
    waiting = [q for q in questions if q["id"] not in verdicts]
    md += ["## Summary", ""] + summary + [""]
    if waiting:
        md += [f"**Eye:** {len(waiting)} pictures waiting, `{(folder / 'eye' / 'questions.json').relative_to(ROOT).as_posix()}`; "
               f"answers in with `python tools/play_checks.py --eye {folder.relative_to(ROOT).as_posix()} <verdicts.json>`.", ""]
    md += detail
    (folder / "report.md").write_text("\n".join(md), encoding="utf-8")
    return "\n".join(md[:len(summary) + 8]) + f"\n\nReport: {(folder / 'report.md').relative_to(ROOT).as_posix()}"


def take_eye(folder, verdicts_path):
    folder = Path(folder).resolve()
    given = json.loads(Path(verdicts_path).read_text(encoding="utf-8"))
    given = given.get("verdicts", given) if isinstance(given, dict) else given
    (folder / "eye").mkdir(exist_ok=True)
    (folder / "eye" / "verdicts.json").write_text(json.dumps(given, indent=1), encoding="utf-8")
    print(report(folder))


# --- Each check on made-up logs ---

def self_test():
    def said(text):
        return {"event": "autoplay_said", "said": text}

    def language(**answer):
        return {"event": "language", "ok": True, "answer": answer}

    thing = {"what": "cottage", "count": 1, "size_m": [6, 8, 5], "arrangement": "in a line", "at": {"stretch": -1, "bearing_deg": 0, "distance_m": 10, "height_m": 0}}
    side = dict(thing, at={"stretch": -1, "bearing_deg": 90, "distance_m": 10, "height_m": 0})
    road = [{"length_m": 150, "way_width_m": 4}]
    cases = [
        ("lost_reading", {}, [said("a"), language(), said("b"), {"event": "language_again", "error": "ran on"}], True),
        ("lost_reading", {}, [said("a"), language(place="x")], False),
        ("held_up", {}, [{"event": "design", "ok": True, "what": "lamp"}, {"event": "made_whole", "what": "old hound", "ms": 60000}], True),
        ("held_up", {}, [{"event": "design", "ok": True, "what": "lamp"}, {"event": "made", "what": "lamp"}, {"event": "made_whole", "what": "lamp"}], False),
        ("high_sun", {}, [said("a"), language(light={"sun_height_deg": 75})], True),
        ("high_sun", {}, [said("a"), language(light={"sun_height_deg": 50})], False),
        ("too_big", {}, [said("a"), language(stretches=road), {"event": "expected", "things": ["rolling fields"], "sizes": [[300, 400, 2]]}], True),
        ("too_big", {}, [said("a"), language(stretches=road, things=[thing])], False),
        ("one_sound_two_layers", {}, [{"event": "sound", "layer": "ride", "picked": "footsteps"}, {"event": "sound", "layer": "around", "picked": "footsteps"}], True),
        ("one_sound_two_layers", {}, [{"event": "sound", "layer": "ride", "picked": "footsteps"}, {"event": "sound", "layer": "around", "picked": "waves"}], False),
        ("stays_in_place", {"from": 2}, [said("a"), language(place="Brack", ends=STAYING), said("b"), language(place="Brack", ends=STAYING,
                                                                                                               stretches=[{"length_m": 200}])], True),
        ("stays_in_place", {"from": 2}, [said("a"), language(place="Brack", ends=STAYING), said("b"), language(place="Brack", ends=STAYING)], False),
        ("thing_said", {"line": 1, "word": "tower"}, [said("a"), language(only_mentioned=["a wizard's tower somewhere"])], True),
        ("thing_said", {"line": 1, "word": "tower"}, [said("a"), language(things=[dict(thing, what="wizard's tower")])], False),
        ("nothing_on_the_way", {}, [said("a"), language(stretches=road, things=[thing])], True),
        ("nothing_on_the_way", {}, [said("a"), language(stretches=road, things=[side])], False),
        ("nothing_on_the_way", {}, [said("a"), language(stretches=road, things=[dict(thing, arrangement="just one", at={"bearing_deg": 0, "distance_m": 3000})])], False),
        ("new_names", {}, [{"event": "place_name", "asked": "Gullhaven", "was": "Gullhaven", "asked_again": True}], True),
        ("new_names", {}, [said("a"), language(place="A", somewhere_new=True), said("b"), language(place="B", somewhere_new=True)], False),
        ("same_ground", {"lines": [1, 2], "word": "grass"}, [said("a"), language(ground=[{"surface": {"what": "long grass", "colour": "#5a8a3a"}}]),
                                                             said("b"), language(ground=[{"surface": {"what": "grass", "colour": "#a0c060"}}])], True),
        ("same_ground", {"lines": [1, 2], "word": "grass"}, [said("a"), language(ground=[{"surface": {"what": "grass", "colour": "#5a8a3a"}}]),
                                                             said("b"), language(ground=[{"surface": {"what": "grass", "colour": "#5c8c3c"}}])], False),
        ("bright", {"line": 1}, [said("a"), language(light={"sun_height_deg": 5})], True),
        ("bright", {"line": 1}, [said("a"), language(light={"sun_height_deg": 30})], False),
        ("far_off", {"line": 1, "word": "spire"}, [said("a"), language(things=[dict(thing, what="church spire")])], True),
        ("far_off", {"line": 1, "word": "spire"}, [said("a"), language(far_off=[{"what": "a church spire"}])], False),
        ("save_growth", {}, [{"event": "health", "told": t, "save_kb": t if t < 10 else 9 + (t - 9) * 4} for t in range(1, 30, 2)], True),
        ("save_growth", {}, [{"event": "health", "told": t, "save_kb": t * 1.0} for t in range(1, 20, 2)], False),
    ]
    failed = []
    for name, args, events, want in cases:
        seen, evidence = CHECKS[name](events, turns_of(events), args)
        if seen != want:
            failed.append(f"{name} {args}: seen {seen}, wanted {want} ({evidence})")
    spec = json.loads(PLAYS.read_text(encoding="utf-8"))
    for play in spec["plays"]:
        for c in play.get("checks", []) + spec.get("every_play", []):
            if c["check"] not in CHECKS:
                failed.append(f"{play['id']}: no check called {c['check']}")
        for ask in play.get("eye", []):
            if not 0 < ask["line"] <= len(play["lines"]):
                failed.append(f"{play['id']}: the eye asks about line {ask['line']} of {len(play['lines'])}")
    print("Play checks' self-test: " + ("passed, %d cases" % len(cases) if not failed else "FAILED\n  " + "\n  ".join(failed)))
    return not failed


def main():
    ap = argparse.ArgumentParser(description="The play checks: scripted plays, checked from the log and by the eye.")
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--only", default="", help="these plays (ids, comma-separated)")
    ap.add_argument("--no-pictures", action="store_true", help="every play headless: the log's checks only")
    ap.add_argument("--free", type=int, default=0, help="and a free play of this many turns (the save's growth)")
    ap.add_argument("--anyway", action="store_true", help="run even if the graphics card is busy")
    ap.add_argument("--fake", action="store_true", help="the fake AI, headless: the tool itself tried, nothing measured")
    ap.add_argument("--report", default="", help="only the report, from this run's folder")
    ap.add_argument("--eye", nargs=2, metavar=("FOLDER", "VERDICTS"), help="the eye's answers into a run's report")
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()
    if args.self_test:
        sys.exit(0 if self_test() else 1)
    if args.report:
        print(report(args.report))
    elif args.eye:
        take_eye(*args.eye)
    else:
        run(args)


if __name__ == "__main__":
    main()
