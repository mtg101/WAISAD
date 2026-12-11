#!/usr/bin/env python3
"""What a night of autoplay taught the game, on one page: words the word book learned (by kind),
lessons kept (by the problem they fixed), whether lessons help (first tries right with one and
without), retries over the night, and what looks wrong.

    python tools/night_report.py                                  # the latest night (tools/overnight.py's log)
    python tools/night_report.py --night reports/autoplay/overnight_2026-12-06.log
    python tools/night_report.py --since "2026-12-06 21:46" --until "2026-12-07 05:48"
    python tools/night_report.py --forget sword candle            # take words out of the word book
    python tools/night_report.py --drop-lessons "doesn't leave it"  # take out lessons with this in their problems

Reads the game's own word book and lessons (user://, the game's user data folder) and the run logs
in logs/ from the night. The report goes to reports/night/<date>.md. --forget and --drop-lessons
keep a copy of the file first (<name>.before_<time>.json, beside it).

What it flags (warnings, at the top):
- a word called "not a thing" that the kit has as a thing, or that was designed and built that night
  (the first night: swords and candles, from the designer);
- a word taught by the designer (it answers for one sighting, not the word);
- a word the book has as one kind and the checks' own lists as another (the lists win);
- one kind of problem behind most of the night's lessons (the first night: a check that was wrong);
- retries rising from the first quarter of the night to the last, by more than chance;
- the traveller lingering: told to move on, it left a place less than half the time;
- the lessons at their limit, so the oldest went;
- lessons not helping: first tries no more often right with a lesson than without, at a place or on
  the way (the second night's lessons made the bench worse).
"""
import argparse
import collections
import json
import math
import os
import re
import shutil
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
USER = Path(os.path.expandvars("%APPDATA%")) / "Godot" / "app_userdata" / "WAISAD"
OUT = ROOT / "reports" / "night"
# The checks' own lists (the word book is read after them): the file, the const, the kind.
HAND_LISTS = [
    ("scripts/spec/coverage.gd", "NOT_THINGS", "not_thing"),
    ("scripts/spec/coverage.gd", "PEOPLE_WORDS", "person"),
    ("scripts/spec/spec_rules.gd", "WAY_PARTS", "way"),
    ("scripts/spec/spec_rules.gd", "PLACE_WORDS", "place"),
    ("scripts/spec/spec_rules.gd", "TYPE_WORDS", "place"),
    ("scripts/spec/spec_rules.gd", "WHOLE_PLACES", "place"),
]
KINDS = ["thing", "not_thing", "person", "way", "place"]
LESSONS_MOST = 200
# One kind of problem behind more than this share of the night's lessons is worth a look.
ONE_RULE = 0.4
# How much more often a first try must be right with a lesson than without, for lessons to be helping.
LESSONS_BETTER = 0.03
# Autoplay tells the traveller to move on after this many turns at one place (Traveller.LINGER) ...
LINGER = 3
# ... and it should leave at least this share of the times it's told (the fourth night: 55%).
LEFT_MOST = 0.5


def hand_lists() -> dict:
    """{word: kind} from the checks' lists, and the kit's words as things."""
    out = {}
    for file, name, kind in HAND_LISTS:
        text = (ROOT / file).read_text(encoding="utf-8")
        found = re.search(r"const %s := \[(.*?)\]" % name, text, re.S)
        for word in re.findall(r'"([^"]+)"', found.group(1)) if found else []:
            out.setdefault(word, kind)
    catalogue = json.loads((ROOT / "assets" / "catalogue.json").read_text(encoding="utf-8"))
    for asset in catalogue.get("assets", []):
        for word in asset.get("words", []):
            if " " not in word:
                out.setdefault(word, "thing")
    return out


def stamp(path: Path):
    found = re.search(r"(\d{4}-\d\d-\d\d_\d\d-\d\d-\d\d)", path.name)
    return datetime.strptime(found.group(1), "%Y-%m-%d_%H-%M-%S") if found else None


def night_from(log: Path) -> tuple:
    """(start, end, [autoplay report paths]) from tools/overnight.py's log."""
    text = log.read_text(encoding="utf-8")
    day = datetime.strptime(re.search(r"(\d{4}-\d\d-\d\d)", log.name).group(1), "%Y-%m-%d")
    reports = [ROOT / p.replace("\\", "/") for p in re.findall(r"(reports[\\/]autoplay[\\/]\S+\.md)", text)]
    times = [stamp(r) for r in reports if stamp(r)]
    start = min(times) if times else day
    started = re.search(r"from (\d\d):(\d\d)", text)
    if started:
        start = day.replace(hour=int(started.group(1)), minute=int(started.group(2)))
    end = datetime.now()
    done = re.search(r"Done at (\d\d):(\d\d)", text)
    if done and times:
        last = max(times)
        end = last.replace(hour=int(done.group(1)), minute=int(done.group(2)))
        if end < last:
            end = end.replace(day=last.day + 1)
    return start, end, reports


def events(start, end):
    """Every run log event between start and end, with the file it's in: [(file, event)]."""
    out = []
    for path in sorted((ROOT / "logs").glob("run_*.jsonl")):
        when = stamp(path)
        if when is None or when < start or when > end:
            continue
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            try:
                out.append((path.name, json.loads(line)))
            except ValueError:
                pass
    return out


def run_figures(reports: list) -> list:
    """[(time, retried, stuck, fell back, turns)] from the autoplay reports."""
    out = []
    for path in reports:
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        turns = re.search(r"\*\*Turns:\*\* (\d+)", text)
        if turns and int(turns.group(1)) == 0:
            continue
        number = [re.search(pattern, text) for pattern in
                  (r"\*\*retried:\*\* (\d+)", r"\*\*Stuck:\*\* (\d+)", r"\*\*fell back to keywords:\*\* (\d+)")]
        out.append((stamp(path), *[int(n.group(1)) if n else 0 for n in number], int(turns.group(1)) if turns else 0))
    return sorted(out, key=lambda r: r[0] or datetime.min)


def problem_kind(problem: str) -> str:
    """A problem with its particulars taken out, so alike ones count together."""
    kind = re.sub(r"(?<![A-Za-z])'[^']*'(?![A-Za-z])", "'…'", problem)
    kind = re.sub(r"\bnamed an? [a-z_ ]+?, but", "named a …, but", kind)
    kind = re.sub(r"\bat the [a-z_ ]+? and this", "at the … and this", kind)
    kind = re.sub(r"\bbuilt from [a-z_]+, but an? [a-z_ ]+ is [a-z_]+", "built from …, but a … is …", kind)
    kind = re.sub(r"\(.*$", "", kind)
    return kind.split(":")[0].strip()[:110]


def first_tries(by_file: dict) -> list:
    """Each narration the storyteller was asked: {"lesson": the closest lesson shown (0 if none),
    "place": at a place, "problems": the first reply's, "way" and "turn": autoplay's}. From the run logs, in order: a
    narration's lessons_used and its first reply come before its narration event."""
    out = []
    for evs in by_file.values():
        lesson, problems, way, turn = 0.0, None, "", 0
        for e in evs:
            kind = e.get("event")
            if kind == "autoplay_said":
                way, turn = str(e.get("way", "")), int(e.get("turn", 0))
            elif kind == "lessons_used":
                lesson = max([float(u.get("closeness", 0)) for u in e.get("used", [])] or [0.0])
            elif kind == "reply" and int(e.get("attempt", 0)) == 1:
                problems = [str(p) for p in e.get("problems", [])]
            elif kind == "narration":
                if problems is not None and e.get("source") in ("llm", "fallback"):
                    out.append({"lesson": lesson, "place": bool((e.get("state") or {}).get("place")), "problems": problems,
                                "way": way, "turn": turn, "fell_back": e.get("source") == "fallback"})
                lesson, problems, way = 0.0, None, ""
    return out


def right_first(tries: list) -> str:
    """"61% of 840", or "none"."""
    if not tries:
        return "none"
    return "%d%% of %d" % (round(100 * sum(1 for t in tries if not t["problems"]) / len(tries)), len(tries))


def by_way(tries: list) -> list:
    """Lines for the report: for each way of telling it the traveller was given (data/narration_ways.json),
    how often the first try was right, and how many fell back to keywords. Worst first."""
    ways = {}
    for t in tries:
        if t.get("way"):
            ways.setdefault(t["way"], []).append(t)
    if not ways:
        return []
    lines = ["## By way of telling it", "",
             "The traveller tells each turn a different way (data/narration_ways.json). Worst first: a way that's often wrong "
             "first time shows what the game doesn't understand yet.", "",
             "| Way | First try right | Fell back | Commonest problem |", "|---|---|---|---|"]
    def rate(ts):
        return sum(1 for t in ts if not t["problems"]) / len(ts)
    for way, ts in sorted(ways.items(), key=lambda kv: rate(kv[1])):
        kinds = collections.Counter(problem_kind(p) for t in ts for p in set(t["problems"]))
        top = kinds.most_common(1)[0][0] if kinds else ""
        lines.append("| %s | %s | %d | %s |" % (way, right_first(ts), sum(1 for t in ts if t["fell_back"]), top))
    return lines


def by_turn(tries: list) -> list:
    """Lines for the report: first tries right by turn of the run, in tens. A run's later turns have
    had more retries (the fourth night: 94% right in turns 1 to 10, 92% in 21 to 30)."""
    tens = collections.defaultdict(list)
    for t in tries:
        if t.get("turn"):
            tens[(t["turn"] - 1) // 10].append(t)
    if not tens:
        return []
    lines = ["## By turn of the run", "", "| Turns | First try right | Commonest problem |", "|---|---|---|"]
    for ten, ts in sorted(tens.items()):
        kinds = collections.Counter(problem_kind(p) for t in ts for p in set(t["problems"]))
        lines.append("| %d to %d | %s | %s |" % (ten * 10 + 1, ten * 10 + 10, right_first(ts), kinds.most_common(1)[0][0] if kinds else ""))
    return lines


def lingering(by_file: dict) -> tuple:
    """(turns the traveller was told to move on, after LINGER turns at one place; how many of them
    left it: arrived somewhere, went back or travelled, rather than another visit)."""
    told, left = 0, 0
    for evs in by_file.values():
        nudged = set()
        for e in evs:
            if e.get("event") == "autoplay_said" and int((e.get("context") or {}).get("lingering", 0)) >= LINGER:
                nudged.add(int(e.get("turn", 0)))
            elif e.get("event") == "autoplay_played" and int(e.get("turn", 0)) in nudged:
                told += 1
                left += 1 if e.get("kind") != "visit" else 0
    return told, left


def rose(runs: list, quarter: int) -> tuple:
    """(retries a run in the night's first quarter, in its last, whether the rise is more than
    chance: over twice the spread counts of retries have by chance, as Poisson counts do)."""
    first, last = runs[:quarter], runs[-quarter:]
    a = sum(r[1] for r in first) / len(first)
    b = sum(r[1] for r in last) / len(last)
    return a, b, b - a > 2 * math.sqrt(a / len(first) + b / len(last))


# Words for where a quest can be heading: the checks' place words and a few more a quest names.
GOAL_PLACES = {"inn", "tavern", "village", "hamlet", "town", "city", "mill", "watermill", "windmill", "farm", "port", "harbour", "harbor",
               "station", "castle", "church", "chapel", "monastery", "abbey", "priory", "cottage", "camp", "market", "quay", "wharf", "smithy",
               "forge", "fortress", "fort", "lighthouse", "island", "coast", "sea", "shore", "lake", "tower", "ruins", "ruin", "temple", "shrine",
               "bridge", "crossing", "ford", "clearing", "glade", "valley", "moor", "mountains", "mountain", "pass", "cave", "palace", "manor"}


# Words for the land a name can be of ("the Brindlemark Hills", "the Elwynn river"): a name before
# one isn't the place of that name.
NAMED_LAND = {"hills", "hill", "forest", "woods", "wood", "river", "mountains", "mountain", "moor", "moors", "valley", "vale",
              "road", "lake", "downs", "fells", "marshes", "marsh", "heath", "ridge", "pass", "falls"}


def _place_words(part: str) -> list:
    """The place words and names in a part of a quest; a place with a name is reached by its name
    ("the village of Brindlemark", not any village; "the River Elwynn", not any river)."""
    places, names = [], []
    for i, w in enumerate(re.findall(r"[A-Za-z']+", part)):
        bare = w.lower().removesuffix("'s")
        if bare in GOAL_PLACES:
            places.append(bare)
        elif w[0].isupper() and i > 0 and bare not in ("duke", "king", "queen", "lord", "lady", "the") and bare not in NAMED_LAND:
            names.append(bare)
    return names or places


def quest_goal(quest: str) -> tuple:
    """(the words for where a quest is heading, the words for the place it's in): the place words
    and names in the part after its last "to the", "find the", "reach (the)" or "visit the", up to
    a comma ("Carry a letter ... to the Duke's castle, by way of ...": castle; "Find the village of
    Brindlemark": village, brindlemark). A goal "in the" somewhere ("the great market in the walled
    city") is only reached there: a village's market isn't the city's; a goal with no place words of
    its own ("the hermit who lives in the mountains") is that place. ([], []) if it names none."""
    found = list(re.finditer(r"\b(?:to the|find the|find|reach the|reach|visit the|ride to|return to) ", quest, re.I))
    if not found:
        return [], []
    rest = quest[found[-1].end():]
    # Up to where it says where the place is ("the fortress on the moor", "the market in the city").
    parts = re.split(r"(,| and | on the | in the | near the | by the | where | beyond )", rest)
    within = _place_words(re.split(r",| and | where ", parts[2])[0]) if len(parts) > 2 and parts[1] == " in the " else []
    goal = _place_words(parts[0])
    # A goal named only by where it is ("the hermit who lives in the mountains"): that place.
    return (goal, within) if goal else (within, [])


def quests(by_file: dict) -> list:
    """Each autoplay run: {"quest", "goal": its words, "turns", "reached": the first turn that arrived
    at or visited the goal (its words in the reply's "ends"), "said" and "ends": that turn's, "arrivals"}."""
    out = []
    for evs in by_file.values():
        done = [e for e in evs if e.get("event") == "autoplay_done"]
        if not done:
            continue
        quest = str(done[-1].get("quest", ""))
        goal, within = quest_goal(quest)
        run = {"quest": quest, "goal": goal, "within": within, "turns": int(done[-1].get("turns", 0)), "reached": 0, "said": "", "ends": "", "arrivals": 0}
        turn = 0
        for e in evs:
            if e.get("event") == "autoplay_said":
                turn = int(e.get("turn", 0))
            spec = e.get("spec") if isinstance(e.get("spec"), dict) else {}
            if e.get("event") != "narration" or str(spec.get("kind", "")) not in ("arrive", "visit"):
                continue
            run["arrivals"] += 1 if spec.get("kind") == "arrive" else 0
            # Where the game understood the narration left the traveller ("ends"), not what it
            # talked of: "trying to locate any sign of Brindlemark" isn't being there.
            said = [w.removesuffix("'s") for w in re.findall(r"[a-z']+", str(spec.get("ends", "")).lower())]
            # A name before a word for the land is the land's ("the foot of the Brindlemark Hills"
            # isn't the village of Brindlemark: the fourth night).
            # (Unless the quest names that land too: "the source of the River Elwynn".)
            words = {w for i, w in enumerate(said) if w in GOAL_PLACES or i + 1 >= len(said) or said[i + 1] not in NAMED_LAND
                     or said[i + 1] in quest.lower()}
            if goal and not run["reached"] and any(g in words for g in goal) and (not within or any(w in words for w in within)):
                run["reached"], run["said"], run["ends"] = turn, str(e.get("narration", "")), str(spec.get("ends", ""))
        out.append(run)
    return out


def quest_lines(runs: list) -> list:
    """Lines for the report: did each run's quest get where it was heading?"""
    if not runs:
        return []
    reached = [r for r in runs if r["reached"]]
    lines = ["## Did quests get there?", "",
             "Whether each run arrived at or visited the place its quest heads for, and on which turn: its words in where the "
             "game understood a narration left the traveller (the reply's \"ends\"), not in what it talked of. Judged by words, "
             "so read the sentence. A quest with no goal words isn't judged.", "",
             "- **Reached:** %d of %d runs with a goal; **arrivals a run:** %.1f" % (
                 len(reached), sum(1 for r in runs if r["goal"]), sum(r["arrivals"] for r in runs) / len(runs)), "",
             "| Quest | Heading for | Reached | Where it left them | Said |", "|---|---|---|---|---|"]
    for r in runs:
        lines.append("| %s | %s | %s | %s | %s |" % (r["quest"][:90], (", ".join(r["goal"]) + (" (in the %s)" % ", ".join(r["within"]) if r.get("within") else "")) or "(none found)",
                                                  "turn %d of %d" % (r["reached"], r["turns"]) if r["reached"] else "no",
                                                  r["ends"].replace("|", "/"), r["said"][:100].replace("|", "/")))
    return lines


def lessons_help(tries: list) -> tuple:
    """(lines for the report, a warning or ""): first tries right with a lesson and without."""
    lines = ["## Do lessons help?", "",
             "How often the first try was right (no problems), for narrations shown a lesson and those not. "
             "Lessons go to narrations like ones that went wrong before, so they get the harder ones: compare like with like, "
             "at a place and on the way.", "",
             "| | With a lesson | Without |", "|---|---|---|"]
    if tries and not any(t["lesson"] for t in tries):
        return ["## Do lessons help?", "",
                "None were shown: the game keeps lessons but doesn't show them (Lessons.SHOWN, off since the third night, 10 Dec). "
                "To measure them, the bench: `python tools/bench.py --lessons <the game's lessons.json>`. "
                "First tries right: %s." % right_first(tries)], ""
    for name, where in (("At a place", True), ("On the way", False), ("All", None)):
        part = [t for t in tries if where is None or t["place"] == where]
        lines.append("| %s | %s | %s |" % (name, right_first([t for t in part if t["lesson"]]), right_first([t for t in part if not t["lesson"]])))
    lines += ["", "By how alike the closest lesson was:", "", "| Closeness | First try right |", "|---|---|"]
    for low, high in ((0.65, 0.7), (0.7, 0.8), (0.8, 1.01)):
        lines.append("| %.2f to %.2f | %s |" % (low, min(high, 1.0), right_first([t for t in tries if low <= t["lesson"] < high])))
    with_, without = [t for t in tries if t["lesson"]], [t for t in tries if not t["lesson"]]
    counts = collections.Counter(problem_kind(p) for t in tries for p in t["problems"])
    if counts:
        lines += ["", "Each kind of problem, in how many first tries:", "", "| Problem | With a lesson | Without |", "|---|---|---|"]
        for kind, _ in counts.most_common(8):
            share = lambda part: "%d%%" % round(100 * sum(1 for t in part if any(problem_kind(p) == kind for p in t["problems"])) / len(part)) if part else "-"
            lines.append("| %s | %s | %s |" % (kind, share(with_), share(without)))
    warning = ""
    # Like with like: at a place and on the way, each with enough of both to say.
    worse = []
    for name, where in (("at a place", True), ("on the way", False)):
        a = [t for t in with_ if t["place"] == where]
        b = [t for t in without if t["place"] == where]
        if len(a) >= 50 and len(b) >= 50:
            rate = lambda part: sum(1 for t in part if not t["problems"]) / len(part)
            if rate(a) <= rate(b) + LESSONS_BETTER:
                worse.append("%s %s with, %s without" % (name, right_first(a), right_first(b)))
    if worse:
        warning = "**Lessons aren't helping:** first tries right " + "; ".join(worse) + ". See \"Do lessons help?\" below."
    return lines, warning


def backup(path: Path) -> Path:
    copy = path.with_name("%s.before_%s.json" % (path.stem, datetime.now().strftime("%Y-%m-%d_%H-%M-%S")))
    shutil.copy2(path, copy)
    return copy


def forget(words: list, user: Path) -> None:
    path = user / "word_book.json"
    book = json.loads(path.read_text(encoding="utf-8"))
    copy = backup(path)
    gone = [w for w in words if book["words"].pop(w.lower(), None) is not None]
    path.write_text(json.dumps(book), encoding="utf-8")
    print("Took %d of %d out of the word book (a copy: %s): %s" % (len(gone), len(words), copy.name, ", ".join(gone) or "none"))


def drop_lessons(text: str, user: Path) -> None:
    path = user / "lessons.json"
    kept = json.loads(path.read_text(encoding="utf-8"))
    copy = backup(path)
    before = len(kept["lessons"])
    kept["lessons"] = [l for l in kept["lessons"] if not any(text in str(p) for p in l.get("problems", []))]
    path.write_text(json.dumps(kept), encoding="utf-8")
    print("Took %d of %d lessons out (a copy: %s)" % (before - len(kept["lessons"]), before, copy.name))


def report(start, end, reports: list, user: Path) -> str:
    book_path, lessons_path = user / "word_book.json", user / "lessons.json"
    book = json.loads(book_path.read_text(encoding="utf-8"))["words"] if book_path.exists() else {}
    lessons = json.loads(lessons_path.read_text(encoding="utf-8"))["lessons"] if lessons_path.exists() else []
    lists = hand_lists()
    all_events = events(start, end)
    runs = run_figures(reports)

    # What was learned, with the narration it came in (the next one told, or the sighting before).
    learned = []
    by_file = collections.defaultdict(list)
    for file, e in all_events:
        by_file[file].append(e)
    designed_fine = set()
    for file, evs in by_file.items():
        for i, e in enumerate(evs):
            if e.get("event") == "designed" and int(e.get("parts", 0)) > 0:
                designed_fine.add(str(e.get("words", "")))
            if e.get("event") != "word_learned":
                continue
            # The narration it came in: the nearest one with the word in it, before or after.
            # ("eddy" in "eddies": its first letters).
            word = str(e.get("word", "")).lower()
            stem = word[:-1] if len(word) > 3 else word
            near = sorted((abs(j - i), str(n.get("narration", ""))) for j, n in enumerate(evs)
                          if n.get("narration") and stem in str(n.get("narration", "")).lower())
            said = near[0][1] if near else ""
            learned.append({"word": str(e.get("word", "")), "is": str(e.get("is", "")), "from": str(e.get("from", "")), "said": said})
    kept = [e for _, e in all_events if e.get("event") == "lesson_kept"]
    used = [e for _, e in all_events if e.get("event") == "lessons_used"]
    rechecked = [e for _, e in all_events if e.get("event") == "lessons_rechecked"]
    dropped = [n for e in rechecked for n in e.get("dropped", [])]
    told = [e for _, e in all_events if e.get("event") == "narration" and e.get("source") in ("llm", "fallback")]
    tries = first_tries(by_file)
    help_lines, help_warning = lessons_help(tries)

    warnings = []
    word_warnings = []
    differ = []
    for w in learned:
        word, kind, now = w["word"], w["is"], book.get(w["word"])
        gone = "" if now is not None else " (no longer in the book)"
        if kind == "not_thing" and lists.get(word) == "thing":
            word_warnings.append("**%s** was called not a thing, but the kit has it as a thing%s." % (word, gone))
        elif kind == "not_thing" and word in designed_fine:
            word_warnings.append("**%s** was called not a thing, but it was designed and built that night%s." % (word, gone))
        elif w["from"] == "designer":
            word_warnings.append("**%s** was taught by the designer as %s, for one sighting%s: \"%s\"" % (word, kind.replace("_", " "), gone, w["said"][:160]))
        if word in lists and lists[word] != kind:
            differ.append("%s (book: %s, lists: %s)" % (word, kind.replace("_", " "), lists[word].replace("_", " ")))
    problems = collections.Counter()
    examples = collections.defaultdict(list)
    for e in kept:
        for p in e.get("problems", [])[:1]:
            problems[problem_kind(str(p))] += 1
            examples[problem_kind(str(p))].append(str(e.get("narration", "")))
    if kept:
        top, n = problems.most_common(1)[0]
        if n > ONE_RULE * len(kept):
            warnings.append("**%d of the %d lessons kept** fixed one kind of problem: \"%s\". A check behind most lessons may be wrong: "
                            "read its examples below." % (n, len(kept), top))
    quarter = max(1, -(-len(runs) // 4))
    if len(runs) >= 8:
        first, last, more = rose(runs, quarter)
        if more:
            warnings.append("**Retries rose through the night,** more than by chance: %.1f a run in the first quarter, %.1f in the last." % (first, last))
    told_on, left = lingering(by_file)
    if told_on and left < LEFT_MOST * told_on:
        warnings.append("**The traveller lingers:** told to move on after %d turns at a place, it left %d of %d times." % (LINGER, left, told_on))
    if help_warning:
        warnings.append(help_warning)
    if len(lessons) >= LESSONS_MOST:
        warnings.append("**The lessons are at their limit** (%d): the oldest went as new ones came." % LESSONS_MOST)
    warnings += word_warnings
    if differ:
        warnings.append("**The book and the checks' lists disagree** (the lists win, so it changes nothing yet): " + ", ".join(sorted(differ)))

    lines = ["# Night report: %s to %s" % (start.strftime("%Y-%m-%d %H:%M"), end.strftime("%Y-%m-%d %H:%M")), ""]
    turns = sum(r[4] for r in runs)
    by_kind = collections.Counter(w["is"] for w in learned)
    lines += ["- **Autoplay runs:** %d (%d turns); **narrations told:** %d, retried %d, fell back to keywords %d; stuck %d" % (
        len(runs), turns, len(told), sum(1 for e in told if int(e.get("attempts", 1)) > 1),
        sum(1 for e in told if e.get("source") == "fallback"), sum(r[2] for r in runs)),
        "- **Words learned:** %d (%s); the book has %d" % (len(learned), ", ".join("%s %d" % (k, by_kind[k]) for k in KINDS if by_kind[k]), len(book)),
        "- **Lessons:** %d kept, %d narrations had some; %d in the file now (at most %d)" % (len(kept), len(used), len(lessons), LESSONS_MOST),
        "- **Judged again** (kept under checks since changed): %d, of which %d no longer right and dropped" % (
            sum(int(e.get("checked", 0)) for e in rechecked), len(dropped)),
        "- **Moving on:** told to leave after %d turns at a place %d times, it left %d (%s)" % (
            LINGER, told_on, left, "%d%%" % round(100 * left / told_on) if told_on else "-"),
        ""]
    lines += ["## Look at these first", ""]
    lines += ["- " + w for w in warnings] if warnings else ["Nothing looks wrong."]
    lines += ["", "## Retries over the night", "", "| Part of the night | Runs | Retries a run | Stuck | Fell back |", "|---|---|---|---|---|"]
    for i in range(0, len(runs), quarter):
        part = runs[i:i + quarter]
        lines.append("| %s to %s | %d | %.1f | %d | %d |" % (part[0][0].strftime("%H:%M") if part[0][0] else "?", part[-1][0].strftime("%H:%M") if part[-1][0] else "?",
                                                         len(part), sum(r[1] for r in part) / len(part), sum(r[2] for r in part), sum(r[3] for r in part)))
    lines += [""] + help_lines
    lines += [""] + quest_lines(quests(by_file))
    turn_lines = by_turn(tries)
    if turn_lines:
        lines += [""] + turn_lines
    way_lines = by_way(tries)
    if way_lines:
        lines += [""] + way_lines
    lines += ["", "## Lessons, by the problem they fixed", ""]
    for kind, n in problems.most_common():
        lines.append("- **%d**: %s" % (n, kind))
        for said in examples[kind][:2]:
            lines.append("  - \"%s\"" % said[:200])
    if not problems:
        lines.append("None kept.")
    if dropped:
        lines += ["", "## Lessons dropped when judged again", ""] + ["- \"%s\"" % n[:200] for n in dropped[:20]]
        if len(dropped) > 20:
            lines.append("- and %d more" % (len(dropped) - 20))
    lines += ["", "## Words learned, by kind", ""]
    for kind in KINDS:
        words = [w for w in learned if w["is"] == kind]
        if not words:
            continue
        lines.append("**%s** (%d): %s" % (kind.replace("_", " "), len(words), ", ".join(sorted(w["word"] + ("*" if w["from"] == "designer" else "") for w in words))))
        lines.append("")
    lines += ["\\* taught by the designer.", "",
              "## To undo", "",
              "- A word: `python tools/night_report.py --forget <word> ...` (asked again next time it comes up).",
              "- Lessons: `python tools/night_report.py --drop-lessons \"<words from their problem>\"`.",
              "- Both keep a copy first, beside the file: %s" % user.as_posix(), ""]
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser(description="What a night of autoplay taught the game.")
    ap.add_argument("--night", default="", help="tools/overnight.py's log (else the latest)")
    ap.add_argument("--since", default="", help="instead of a night's log: from this time (YYYY-MM-DD HH:MM)")
    ap.add_argument("--until", default="", help="with --since: to this time (else now)")
    ap.add_argument("--user", default=str(USER), help="the game's user data folder")
    ap.add_argument("--forget", nargs="+", default=[], help="take these words out of the word book")
    ap.add_argument("--drop-lessons", default="", help="take out lessons with this in their problems")
    args = ap.parse_args()
    user = Path(args.user)
    if args.forget or args.drop_lessons:
        if args.forget:
            forget(args.forget, user)
        if args.drop_lessons:
            drop_lessons(args.drop_lessons, user)
        return
    if args.since:
        start = datetime.strptime(args.since, "%Y-%m-%d %H:%M")
        end = datetime.strptime(args.until, "%Y-%m-%d %H:%M") if args.until else datetime.now()
        reports = [p for p in (ROOT / "reports" / "autoplay").glob("20*.md") if stamp(p) and start <= stamp(p) <= end]
    else:
        nights = sorted((ROOT / "reports" / "autoplay").glob("overnight_*.log"))
        log = Path(args.night) if args.night else (nights[-1] if nights else None)
        if log is None or not log.exists():
            sys.exit("No night's log (tools/overnight.py writes one); give --since instead.")
        start, end, reports = night_from(log)
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / ("%s.md" % start.strftime("%Y-%m-%d"))
    path.write_text(report(start, end, reports, user), encoding="utf-8")
    print("Night report: %s" % path.relative_to(ROOT).as_posix())


if __name__ == "__main__":
    main()
