"""The builder check: could one builder build everything the language's answers say?

Plan step 1. Reads the saved answers of language_try runs as a builder would, and for each
primitive asks: is there enough here to build it without guessing? Every check is about
structure (a reference that points nowhere, a number missing or impossible, a part with no
whole), never about content: what a thing is stays the model's to say (golden rules 3 and 4).
It also counts what the builder must be able to do: the paths, arrangements, surfaces and
particles it meets, and how many different things it would have to design.

    python tools/builder_check.py                                  # Qwen's d6 runs
    python tools/builder_check.py --draft d9 FILE.json ...         # any runs, by file name in reports/language_try/

The draft says what its words mean: from d9, -1 is where the traveller is at the end, stopped
or not (the draft's AT_END_WHILE_TRAVELLING), and surfaces say whether they're water and
things which way they face, so those are checked when the draft has them. From d11, a blank
stretch length or particle source is the builder's to fill (BLANKS_ARE_THE_BUILDERS).

Writes reports/language_try/builder_check.md.
"""

import argparse
import collections
import importlib.util
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "language_try"
DEFAULT = ["qwen3.5_9b_d6.json", "qwen3.5_9b_d6_held.json", "qwen3.5_9b_d6_seeds_3-4.json"]
HEX = re.compile(r"^#[0-9a-fA-F]{6}$")


def num(x) -> bool:
    return isinstance(x, (int, float)) and not isinstance(x, bool)


def check(ans: dict, at_end: bool = False, newer: bool = False, blanks_ok: bool = False) -> list:
    """(primitive, problem) for everything a builder couldn't build without guessing."""
    out = []
    stretches = ans.get("stretches") or []
    n = len(stretches)
    staying = ans.get("ends") == "stopped or staying"

    def stretch_ref(prim, i):
        if not isinstance(i, int):
            out.append((prim, "stretch isn't a number"))
        elif i == -1 and not staying and not at_end:
            out.append((prim, "at the place (-1), but the traveller doesn't stop anywhere"))
        elif i < -1 or i >= max(n, 1) and not (i == 0 and n == 0):
            out.append((prim, "stretch %d, but there are %d stretches" % (i, n)))

    if "riding" in ans and not str(ans.get("riding", "")).strip():
        out.append(("riding", "nothing ridden"))
    if ans.get("ends") == "still travelling" and n == 0:
        out.append(("stretches", "still travelling, but no stretch to travel"))
    if staying and not ans.get("place") and n > 0:
        out.append(("place", "stops after travelling, but no place named"))
    for s in stretches:
        if not num(s.get("length_m")) or s["length_m"] <= 0:
            if not blanks_ok:
                out.append(("stretches", "no length"))
        elif num(s.get("climb_m")) and abs(s["climb_m"]) > s["length_m"]:
            out.append(("stretches", "climbs more than its length (%s in %s m)" % (s["climb_m"], s["length_m"])))
        if not num(s.get("way_width_m")) or s["way_width_m"] <= 0:
            out.append(("stretches", "no width"))
        if not HEX.match(str((s.get("way") or {}).get("colour", ""))):
            out.append(("surface", "way colour not #rrggbb"))
        if newer and not isinstance((s.get("way") or {}).get("water"), bool):
            out.append(("surface", "way doesn't say whether it's water"))

    for g in ans.get("ground") or []:
        stretch_ref("ground", g.get("stretch"))
        if not HEX.match(str((g.get("surface") or {}).get("colour", ""))):
            out.append(("surface", "ground colour not #rrggbb"))
        for sc in g.get("scatter") or []:
            if not num(sc.get("per_100_m2")) or sc["per_100_m2"] <= 0:
                out.append(("scatter", "no density"))
            elif sc["per_100_m2"] > 1000:
                out.append(("scatter", "%s per 100 m2" % sc["per_100_m2"]))

    things = ans.get("things") or []
    ids = [t.get("id") for t in things]
    for i in set(ids):
        if ids.count(i) > 1:
            out.append(("things", "id '%s' used twice" % i))
    for t in things:
        size = t.get("size_m")
        if not (isinstance(size, list) and len(size) == 3 and all(num(v) and v > 0 for v in size)):
            out.append(("size", "size isn't three positive numbers: %s" % (size,)))
        count = t.get("count")
        if not isinstance(count, int) or count < 1:
            out.append(("things", "count %s" % (count,)))
        arr = t.get("arrangement")
        if arr in ("ring round", "in a line", "cluster", "scattered") and not (num(t.get("extent_m")) and t["extent_m"] > 0):
            out.append(("arrangement", "%s with no extent" % arr))
        if arr == "just one" and isinstance(count, int) and count > 1:
            out.append(("arrangement", "just one, but count %d" % count))
        parent = t.get("hangs_on") or ""
        if parent and parent not in ids:
            out.append(("hangs_on", "hangs on '%s', which isn't there" % parent))
        if parent and parent == t.get("id"):
            out.append(("hangs_on", "hangs on itself"))
        at = t.get("at") or {}
        if not parent:
            stretch_ref("at", at.get("stretch"))
        metres = "along_m" in at  # from d10, along is in metres
        for k in ("along_m" if metres else "along", "bearing_deg", "distance_m", "height_m"):
            if not num(at.get(k)):
                out.append(("at", "no %s" % k))
        if not metres and num(at.get("along")) and not 0 <= at["along"] <= 1:
            out.append(("at", "along %s" % at["along"]))
        if metres and num(at.get("along_m")):
            i = at.get("stretch")
            whole = stretches[i].get("length_m") if isinstance(i, int) and 0 <= i < n else None
            if at["along_m"] < 0 or num(whole) and whole > 0 and at["along_m"] > whole:
                out.append(("at", "along_m %s of a stretch %s m long" % (at["along_m"], whole)))
        if num(at.get("height_m")) and at["height_m"] < 0:
            out.append(("at", "below the ground"))
        if not HEX.match(str(t.get("colour", ""))):
            out.append(("things", "colour not #rrggbb"))
        if newer and not num(t.get("facing_deg")):
            out.append(("things", "no facing"))
        path = t.get("path") or {}
        kind = path.get("kind")
        if kind != "still" and not (num(path.get("speed_m_s")) and path["speed_m_s"] > 0) and kind != "spinning in place":
            out.append(("path", "%s at no speed" % kind))
        if kind == "following the traveller" and not (num(path.get("for_m")) and path["for_m"] > 0):
            out.append(("path", "follows for no distance"))
        if kind == "passing across and away" and not num(path.get("heading_deg")):
            out.append(("path", "passes with no heading"))
        if kind == "spinning in place" and not path.get("what_spins"):
            out.append(("path", "spins, but nothing named to spin"))
        if kind != "still" and t.get("arrangement") == "ring round":
            out.append(("path", "a ring that moves"))

    for p in ans.get("particles") or []:
        where = p.get("where") or ""
        if where not in ("everywhere",) and where not in ids and not (blanks_ok and where == ""):
            out.append(("particles", "come from '%s', which isn't there" % where))
        if not num(p.get("per_m3")) or p["per_m3"] <= 0:
            out.append(("particles", "no density"))
        if not num(p.get("fall_m_s")):
            out.append(("particles", "no fall speed"))

    light = ans.get("light") or {}
    for k in ("sun_height_deg", "cloud", "haze"):
        if not num(light.get(k)):
            out.append(("light", "no %s" % k))
    for k in ("cloud", "haze"):
        if num(light.get(k)) and not 0 <= light[k] <= 1:
            out.append(("light", "%s %s" % (k, light[k])))
    return out


def census(ans: dict, tally: dict) -> None:
    """What the builder meets: how often each primitive, path and arrangement comes up."""
    tally["answers"] += 1
    tally["stretches"] += len(ans.get("stretches") or [])
    for s in ans.get("stretches") or []:
        if num(s.get("turn_deg")) and abs(s["turn_deg"]) >= 1:
            tally["turning stretches"] += 1
        if num(s.get("climb_m")) and abs(s["climb_m"]) >= 1:
            tally["climbing stretches"] += 1
        if s.get("hides_what_follows"):
            tally["stretches that hide what follows"] += 1
        tally.surfaces.add((s.get("way") or {}).get("what", "").lower())
    for g in ans.get("ground") or []:
        tally["grounds"] += 1
        tally.surfaces.add((g.get("surface") or {}).get("what", "").lower())
        for sc in g.get("scatter") or []:
            tally["scatters"] += 1
            tally.designs.add(sc.get("what", "").lower())
    for t in ans.get("things") or []:
        tally["things"] += 1
        tally.designs.add(t.get("what", "").lower())
        tally.paths[(t.get("path") or {}).get("kind")] += 1
        tally.arrangements[t.get("arrangement")] += 1
        if t.get("hangs_on"):
            tally["parts hanging on a whole"] += 1
        if num((t.get("at") or {}).get("height_m")) and t["at"]["height_m"] > 0.5:
            tally["in the air"] += 1
        if (t.get("at") or {}).get("stretch") == -1:
            tally["at the place"] += 1
    for p in ans.get("particles") or []:
        tally["particles"] += 1
        tally.particles.add(p.get("what", "").lower())
    tally["only mentioned"] += len(ans.get("only_mentioned") or [])


class Tally(collections.Counter):
    def __init__(self):
        super().__init__()
        self.surfaces, self.designs, self.particles = set(), set(), set()
        self.paths, self.arrangements = collections.Counter(), collections.Counter()


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--draft", default="d6")
    p.add_argument("--out", default="builder_check.md")
    p.add_argument("files", nargs="*")
    args = p.parse_args()
    spec = importlib.util.spec_from_file_location("draft", ROOT / "tools" / "language_drafts" / ("%s.py" % args.draft))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    at_end = getattr(module, "AT_END_WHILE_TRAVELLING", False)
    newer = "facing_deg" in json.dumps(module.schema(True))
    blanks_ok = getattr(module, "BLANKS_ARE_THE_BUILDERS", False)
    files = args.files or DEFAULT
    problems, by_narration, tally = collections.Counter(), collections.defaultdict(list), Tally()
    answers = 0
    for name in files:
        run = json.loads((OUT / name).read_text(encoding="utf-8"))
        for nid, tries in run["answers"].items():
            for ans in tries:
                if "error" in ans:
                    continue
                answers += 1
                census(ans, tally)
                for prim, what in check(ans, at_end, newer, blanks_ok):
                    problems[(prim, re.sub(r"[-\d.]+", "N", what) if prim in ("stretches", "scatter", "at", "light", "size") else what)] += 1
                    by_narration[nid].append("%s: %s" % (prim, what))
    with_problems = sum(1 for name in files for nid, tries in json.loads((OUT / name).read_text(encoding="utf-8"))["answers"].items()
                        for ans in tries if "error" not in ans and check(ans, at_end, newer, blanks_ok))
    lines = ["# The builder check", "", "Draft %s. Runs: %s" % (args.draft, ", ".join(files)), "",
             "**%d answers; %d buildable without guessing, %d with something a builder would have to guess.**" % (
                 answers, answers - with_problems, with_problems), "",
             "## What a builder would have to guess", "", "| Primitive | Problem | Times |", "|---|---|---|"]
    lines += ["| %s | %s | %d |" % (p, w, c) for (p, w), c in problems.most_common()]
    lines += ["", "## What the builder meets", "", "| | Times |", "|---|---|"]
    lines += ["| %s | %d |" % (k, v) for k, v in tally.most_common()]
    lines += ["", "**Paths:** " + ", ".join("%s %d" % kv for kv in tally.paths.most_common()),
              "", "**Arrangements:** " + ", ".join("%s %d" % kv for kv in tally.arrangements.most_common()),
              "", "**Different things to design:** %d (things and scatter, by their words)" % len(tally.designs),
              "", "**Different surfaces:** %d" % len(tally.surfaces),
              "", "**Different particles:** %d: %s" % (len(tally.particles), ", ".join(sorted(tally.particles))),
              "", "## By narration", ""]
    for nid, found in sorted(by_narration.items()):
        lines.append("- **%s:** %s" % (nid, "; ".join(sorted(set(found)))))
    (OUT / args.out).write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines[:40]))


if __name__ == "__main__":
    main()
