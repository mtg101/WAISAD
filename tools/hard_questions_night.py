"""The hard question asked on its own, the proper run (plan: "Two readers checking each other").

Every way of asking (tools/understanding_try.py: plain, --alone, --stops, thinking) on
each model, three seeds, one after another; then one table of what happens (four movements) and
the game's own question (stopped, or on the way), with seconds an answer. Long: run overnight.

    python tools/hard_questions_night.py                     # everything, about 2 hours
    python tools/hard_questions_night.py --models qwen3.5:9b --seeds 1 --ways plain,stops

The log and the table go in reports/understanding_try/night_<date>.log and .md; each run's own
answers as understanding_try saves them, and its summary in history.jsonl.
"""

import argparse
import json
import pathlib
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "understanding_try"

WAYS = {
    "plain": ["--think", "off"],
    "alone": ["--think", "off", "--alone"],
    "stops": ["--think", "off", "--stops"],
    "alone-think": ["--think", "on", "--alone"],
    "stops-think": ["--think", "on", "--stops"],
}


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--models", default="qwen3.5:9b,qwen3.5:4b")
    p.add_argument("--ways", default=",".join(WAYS))
    p.add_argument("--seeds", type=int, default=3)
    a = p.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y-%m-%d_%H-%M")
    began = time.strftime("%Y-%m-%d %H:%M")
    log = OUT / ("night_%s.log" % stamp)
    rows = []
    for model in a.models.split(","):
        for way in a.ways.split(","):
            label = "%s %s night" % (model, way)
            _answers_path(label).unlink(missing_ok=True)  # an earlier night's answers never stand in for tonight's
            with log.open("a", encoding="utf-8") as f:
                f.write("== %s %s\n" % (label, time.strftime("%H:%M")))
                f.flush()
                subprocess.run([sys.executable, str(ROOT / "tools" / "understanding_try.py"), "--model", model, "--seeds", str(a.seeds),
                                "--label", label] + WAYS[way], stdout=f, stderr=subprocess.STDOUT, check=False)
            summary = _last(label, began)
            if summary:
                rows.append((model, way, summary))
        subprocess.run(["ollama", "stop", model], check=False, capture_output=True)
    table = ["| Model | Way | What happens | Stopped or on the way | Seconds an answer |", "|---|---|---|---|---|"]
    for model, way, s in rows:
        table.append("| %s | %s | %s | %s%% | %s |" % (model, way, "-" if s.get("pct") is None else "%s%%" % s["pct"], s.get("ends_pct"), s.get("median_s")))
    for model in a.models.split(","):
        pair = _pair(model)
        if pair:
            table.append("| %s | with the meaning reader: agreed, its answer; not, thinking's | %s%% | %s%% | (thinking on %s) |" % (
                model, pair["pct"], pair["ends_pct"], pair["thought"]))
    (OUT / ("night_%s.md" % stamp)).write_text("\n".join(table) + "\n", encoding="utf-8")
    print("\n".join(table))


def _answers_path(label: str) -> pathlib.Path:
    return OUT / ("%s.json" % label.replace(":", "_").replace("/", "_").replace(" ", "_"))


def _rows(label: str) -> dict:
    """A run's answers, {id: [row per seed]}, as understanding_try saved them."""
    path = _answers_path(label)
    if not path.exists():
        return {}
    out = {}
    for row in json.loads(path.read_text(encoding="utf-8"))["rows"]:
        out.setdefault(row["id"], []).append(row)
    return out


def _pair(model: str) -> dict:
    """The model asked alone and the meaning reader together: where they agree, the model's answer;
    where not, the model's answer with thinking. Scored on both questions."""
    meaning = {r["id"]: r["said"] for r in json.loads((OUT / "meaning_reader.json").read_text(encoding="utf-8"))["rows"]} \
        if (OUT / "meaning_reader.json").exists() else {}
    alone, think = _rows("%s alone night" % model), _rows("%s alone-think night" % model)
    if not (meaning and alone and think) or sum(k in meaning for k in alone) < 0.9 * len(alone):
        return {}  # the meaning reader's answers aren't on the same narrations
    right = ends = total = thought = 0
    for key, rows in alone.items():
        for i, row in enumerate(rows):
            use = row
            if row["said"] != meaning.get(key) and key in think and i < len(think[key]):
                use, thought = think[key][i], thought + 1
            right += use["ok"]
            ends += use["ends_ok"]
            total += 1
    return {"pct": round(100 * right / total, 1), "ends_pct": round(100 * ends / total, 1), "thought": "%d of %d" % (thought, total)}


def _last(label: str, since: str = "") -> dict:
    """The newest summary in history.jsonl with this label (from `since` on)."""
    found = {}
    for line in (OUT / "history.jsonl").read_text(encoding="utf-8").splitlines():
        s = json.loads(line)
        if s.get("label") == label and s.get("when", "") >= since:
            found = s
    return found


if __name__ == "__main__":
    main()
    import backup  # what can't be remade, to the private backup
    backup.run()
