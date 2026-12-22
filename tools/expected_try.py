"""The expected filled in (plan): what anyone would expect round a scene that wasn't said, tried on paper.

Each narration in data/expected_narrations.json is first read in the language (the game's draft,
--language), then asked an expected draft's question (tools/expected_drafts/eN.py: its ASK and
schema) with the narration and what was drawn. Checked loosely (new things, kinds, side ways, and
nothing the narration rules out, nothing already drawn), and the answers kept for the eye, in
reports/expected_try/<label>.json and .md.

    python tools/expected_try.py --draft e1 [--language d39] [--seeds 2] [--label NAME]
    python tools/expected_try.py --draft e3 --paper   (the draft's prompt for tests/data/expected_answer.json,
        written to tests/data/expected_prompt_<draft>.txt: the game's prompt is checked against it word for word)
"""

import argparse
import importlib.util
import json
import pathlib
import re
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import language_try as lt  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "expected_try"


def draft(name: str):
    spec = importlib.util.spec_from_file_location("expected_" + name, ROOT / "tools" / "expected_drafts" / ("%s.py" % name))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def drawn(ans: dict) -> str:
    """What was drawn, in short: the way, the ground, the things and where."""
    ways = ["%s %dm" % ((s.get("way") or {}).get("what", "a way"), s.get("length_m", 0)) for s in ans.get("stretches", []) if isinstance(s, dict)]
    ground = ["%s (%s)%s" % ((g.get("surface") or {}).get("what", ""), g.get("where", ""),
                             "".join(", with %s scattered" % sc.get("what", "") for sc in g.get("scatter", []) if isinstance(sc, dict)))
              for g in ans.get("ground", []) if isinstance(g, dict)]
    things = []
    for t in ans.get("things", []):
        if isinstance(t, dict):
            at = t.get("at") or {}
            things.append("%s%s at %dm along stretch %s, %s, %dm off" % (
                t.get("what", ""), " x%d" % t["count"] if t.get("count", 1) > 1 else "", at.get("along_m", 0), at.get("stretch", 0),
                "right" if float(at.get("bearing_deg", 0) or 0) > 15 else ("left" if float(at.get("bearing_deg", 0) or 0) < -15 else "ahead"), at.get("distance_m", 0)))
    return "the way: %s; the ground: %s; things: %s; the traveller ends %s." % (
        ", then ".join(ways) or "none", "; ".join(ground) or "none", "; ".join(things) or "none", ans.get("ends", ""))


def check(item: dict, said: dict, ans: dict) -> list:
    if "error" in ans:
        return [ans["error"]]
    exp, problems = item["expect"], []
    new = [t for t in ans.get("things", []) if isinstance(t, dict)]
    whats = [str(t.get("what", "")).lower() for t in new]
    said_whats = [str(t.get("what", "")).lower() for t in said.get("things", []) if isinstance(t, dict)] + [
        str(sc.get("what", "")).lower() for g in said.get("ground", []) if isinstance(g, dict) for sc in g.get("scatter", []) if isinstance(sc, dict)]
    if len(new) < exp.get("new", 0):
        problems.append("%d new, not %d" % (len(new), exp["new"]))
    kinds = {re.sub(r"^(a|an|the|some) ", "", w) for w in whats} | {str(s.get("what", "")).lower() for s in ans.get("scatter", []) if isinstance(s, dict)}
    if len(kinds) < exp.get("kinds", 0):
        problems.append("%d kinds, not %d" % (len(kinds), exp["kinds"]))
    if len(ans.get("side_ways", [])) < exp.get("side_ways", 0):
        problems.append("%d side ways, not %d" % (len(ans.get("side_ways", [])), exp["side_ways"]))
    if len(ans.get("side_ways", [])) > exp.get("most_side_ways", 99):
        problems.append("%d side ways in wild country" % len(ans.get("side_ways", [])))
    for sw in ans.get("side_ways", []):
        if isinstance(sw, dict) and not 10 <= float(sw.get("angle_deg", 90) or 0) <= 170:
            problems.append("%s at %s degrees" % (sw.get("what", "a side way"), sw.get("angle_deg")))
    signs = [t for t in ans.get("left_at_work", ans.get("signs", [])) if isinstance(t, dict)]  # drafts 8 and 9; draft 7 called it signs
    signs += [t for t in new if t.get("which") == "left at work"]  # draft 10 on: one list, each saying which it is
    if len(signs) < exp.get("signs", 0):
        problems.append("%d signs of what's going on, not %d" % (len(signs), exp["signs"]))
    if len(signs) > exp.get("most_signs", 99):
        problems.append("%d signs of what's going on in wild country" % len(signs))
    life = [t for t in ans.get("life", []) if isinstance(t, dict)]  # draft 9 on
    moving = [t for t in new + [x for x in signs if x not in new] + life if str((t.get("path") or {}).get("kind", "still")) != "still"]
    if len(moving) < exp.get("moving", 0):
        problems.append("%d moving, not %d" % (len(moving), exp["moving"]))
    for w in exp.get("none", []):
        if any(re.search(r"(?<![a-z])" + w, x) for x in whats):
            problems.append("%s, though the narration rules it out" % w)
    plain = lambda w: re.sub(r"^(a|an|the|some|tall|small|big|large|old) ", "", w.strip())
    for w in whats:
        if w and any(plain(w) in plain(x) or plain(x) in plain(w) for x in said_whats if x):
            problems.append("%s: more of what's drawn" % w)
    return problems


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--draft", default="e1")
    p.add_argument("--language", default="d44")
    p.add_argument("--model", default="waisad-storyteller")
    p.add_argument("--seeds", type=int, default=2)
    p.add_argument("--label")
    p.add_argument("--rescore", help="check a run's saved answers again")
    p.add_argument("--paper", action="store_true", help="write the draft's prompt for the fixed answer, for the game's test")
    args = p.parse_args()
    if args.paper:
        lang, exp = lt.draft(args.language), draft(args.draft)
        fixed = json.loads((ROOT / "tests" / "data" / "expected_answer.json").read_text(encoding="utf-8"))
        text = exp.ASK.format(guide="\n".join(lang.guide(exp.schema(lang))), narration=fixed["narration"], drawn=drawn(fixed["answer"]))
        (ROOT / "tests" / "data" / ("expected_prompt_%s.txt" % args.draft)).write_bytes(text.encode("utf-8"))
        return
    if args.rescore:
        items = {i["id"]: i for i in json.loads((ROOT / "data" / "expected_narrations.json").read_text(encoding="utf-8"))["narrations"]}
        saved = json.loads((OUT / ("%s.json" % args.rescore)).read_text(encoding="utf-8"))
        runs = [(k, r) for k, rs in saved.items() for r in rs]
        bad = [(k, check(items[k], r["said"], r["expected"])) for k, r in runs]
        for k, problems in bad:
            print("%-20s %s" % (k, "; ".join(problems) or "ok"))
        print("%s: %d of %d" % (args.rescore, sum(not pr for _, pr in bad), len(bad)))
        return
    lang, exp = lt.draft(args.language), draft(args.draft)
    items = json.loads((ROOT / "data" / "expected_narrations.json").read_text(encoding="utf-8"))["narrations"]
    guide = "\n".join(lang.guide(exp.schema(lang)))
    label = args.label or "%s_%s" % (args.draft, args.language)
    out, passed, total, times = {}, 0, 0, []
    for item in items:
        base = {"where": "on the road through farmland", "time": "day", "weather": "clear", **item}
        out[item["id"]] = []
        for seed in range(1, args.seeds + 1):
            said, _ = lt.ask(args.model, lt._prompt(lang, base), lt._schema(lang, base, False), seed)
            prompt = exp.ASK.format(guide=guide, narration=item["narration"], drawn=drawn(said) if "error" not in said else "nothing")
            started = time.time()
            ans, _ = lt.ask(args.model, prompt, exp.schema(lang), seed)
            times.append(time.time() - started)
            problems = check(item, said, ans)
            total += 1
            passed += not problems
            out[item["id"]].append({"said": said, "expected": ans, "problems": problems})
            print("%-20s seed %d  %4.1fs  %s" % (item["id"], seed, times[-1], "; ".join(problems) or "ok"))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ("%s.json" % label)).write_text(json.dumps(out, indent=1), encoding="utf-8")
    lines = ["# Expected %s (%d of %d)" % (label, passed, total), ""]
    for k, runs in out.items():
        for r in runs:
            e = r["expected"]
            lines.append("- **%s**: %s | life: %s | at work: %s | scatter: %s | side ways: %s | %s" % (
                k, "; ".join("%s x%s%s" % (t.get("what"), t.get("count"), "" if str((t.get("path") or {}).get("kind", "still")) == "still" else " (%s)" % t["path"]["kind"])
                             for t in e.get("things", []) if isinstance(t, dict)),
                "; ".join("%s (%s)" % (t.get("what"), (t.get("path") or {}).get("kind", "still")) for t in e.get("life", []) if isinstance(t, dict)),
                "; ".join(str(t.get("what")) for t in e.get("left_at_work", e.get("signs", [])) + [x for x in e.get("things", []) if isinstance(x, dict) and x.get("which") == "left at work"] if isinstance(t, dict)),
                "; ".join(str(s.get("what")) for s in e.get("scatter", []) if isinstance(s, dict)),
                "; ".join(str(s.get("what")) for s in e.get("side_ways", []) if isinstance(s, dict)), "; ".join(r["problems"]) or "ok"))
    (OUT / ("%s.md" % label)).write_text("\n".join(lines) + "\n", encoding="utf-8")
    ways = [w for runs in out.values() for r in runs for w in r["expected"].get("side_ways", []) if isinstance(w, dict)]
    print("side ways: %d (%d crossing, %d water, %d at a slant under 50 degrees)" % (
        len(ways), sum(w.get("side") == "both" for w in ways), sum(w.get("water") is True for w in ways),
        sum(10 <= float(w.get("angle_deg", 90) or 90) < 50 for w in ways)))
    print("%s: %d of %d, median %.1fs" % (label, passed, total, sorted(times)[len(times) // 2]))


if __name__ == "__main__":
    main()
