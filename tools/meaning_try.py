#!/usr/bin/env python3
"""M9 step 2's try-out: can the kit be matched by meaning? Embeds each catalogue entry
(assets/catalogue.json) and each thing in tests/data/meaning_words.json with embeddinggemma, picks
the nearest entry for each thing, and finds the threshold that best tells "this is in the kit"
from "nothing in the kit is near enough". Several ways of writing the entries and the things are
tried side by side.

    python tools/meaning_try.py            # on the processor (the card stays free)
    python tools/meaning_try.py --gpu      # on the graphics card (0.7 GB)

Writes reports/meaning_try/summary.json and adds a line to reports/meaning_try/history.jsonl, so
runs can be compared. The model is only unloaded if this run loaded it, and then by letting it time
out, not by name: KTBT uses the same model.
"""
import argparse
import json
import math
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SERVER = "http://127.0.0.1:11434"
MODEL = "embeddinggemma"
# Google's prompts for embeddinggemma (as scripts/llm/ollama_backend.gd uses them).
SEARCH = ("task: search result | query: ", "title: none | text: ")
SIMILAR = ("task: sentence similarity | query: ", "task: sentence similarity | query: ")


def post(path, body, timeout=300):
    request = urllib.request.Request(SERVER + path, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=timeout) as reply:
        return json.loads(reply.read())


def loaded():
    with urllib.request.urlopen(SERVER + "/api/ps", timeout=10) as reply:
        return [m["name"] for m in json.loads(reply.read()).get("models", [])]


def embed(texts, gpu, keep):
    body = {"model": MODEL, "input": texts, "keep_alive": keep}
    if not gpu:
        body["options"] = {"num_gpu": 0}
    return post("/api/embed", body)["embeddings"]


def cosine(a, b):
    return sum(x * y for x, y in zip(a, b)) / (math.sqrt(sum(x * x for x in a)) * math.sqrt(sum(y * y for y in b)) or 1.0)


def entries(catalogue, how):
    """[(asset id, text)]: one text per entry, or with "each word", one per word and the description
    (an entry is then as near as its nearest text)."""
    out = []
    for asset in catalogue["assets"]:
        words = ", ".join(asset.get("words", []))
        if how == "description":
            out.append((asset["id"], asset.get("description", asset["id"])))
        elif how == "words":
            out.append((asset["id"], words))
        elif how == "both":
            out.append((asset["id"], f"{asset.get('description', '')}. Also called: {words}"))
        else:
            out += [(asset["id"], w) for w in asset.get("words", [])] + [(asset["id"], asset.get("description", ""))]
    return out


def score(things, best, threshold):
    """Right if the nearest entry is one it could be built from, over the threshold; or, for
    things the kit hasn't got, if nothing reaches the threshold (or what does is allowed)."""
    right = {}
    for group, items in things.items():
        for thing, allowed in items.items():
            asset, near = best[thing]
            if group == "nothing":
                right[thing] = near < threshold or asset in allowed
            else:
                right[thing] = near >= threshold and asset in allowed
    return right


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--gpu", action="store_true", help="run the model on the graphics card")
    ap.add_argument("--out", default=str(ROOT / "reports" / "meaning_try"))
    args = ap.parse_args()
    catalogue = json.loads((ROOT / "assets" / "catalogue.json").read_text(encoding="utf-8"))
    things = {k: v for k, v in json.loads((ROOT / "tests" / "data" / "meaning_words.json").read_text(encoding="utf-8")).items()
              if k != "about"}
    was_loaded = any(name.startswith(MODEL) for name in loaded())
    # Ours alone: let it go a minute after the last use. Someone else's: leave it as it is.
    keep = "5m" if was_loaded else "1m"
    started = time.time()
    all_things = [t for items in things.values() for t in items]
    variants = []
    for how in ("description", "words", "both", "each word"):
        for prompts_name, prompts in (("search", SEARCH), ("similar", SIMILAR)):
            docs = entries(catalogue, how)
            ids = [i for i, _ in docs]
            doc_vectors = embed([prompts[1] + text for _, text in docs], args.gpu, keep)
            thing_vectors = embed([prompts[0] + t for t in all_things], args.gpu, keep)
            best = {}
            for thing, vector in zip(all_things, thing_vectors):
                nearest = {}
                for d, i in zip(doc_vectors, ids):
                    nearest[i] = max(nearest.get(i, -1.0), cosine(vector, d))
                near = sorted(((c, i) for i, c in nearest.items()), reverse=True)
                best[thing] = (near[0][1], round(near[0][0], 3), near[1][1], round(near[1][0], 3))
            top = {t: best[t][:2] for t in best}
            sweep = []
            for step in range(20, 81):
                threshold = step / 100
                right = score(things, top, threshold)
                sweep.append((sum(right.values()), threshold))
            most, threshold = max(sweep)
            right = score(things, top, threshold)
            per_group = {g: f"{sum(right[t] for t in items)}/{len(items)}" for g, items in things.items()}
            nearest_right = {g: f"{sum(top[t][0] in a for t, a in items.items())}/{len(items)}" for g, items in things.items() if g != "nothing"}
            variants.append({"entries": how, "prompts": prompts_name, "threshold": threshold, "right": most, "of": len(all_things),
                             "per_group": per_group, "nearest_right": nearest_right,
                             "wrong": {t: {"nearest": best[t][0], "cosine": best[t][1], "next": best[t][2], "next_cosine": best[t][3],
                                           "allowed": [a for items in things.values() for x, a in items.items() if x == t][0]}
                                       for t in all_things if not right[t]},
                             "all": {t: list(best[t]) for t in all_things}})
            print(f"{how:11} {prompts_name:8} best threshold {threshold:.2f}: {most}/{len(all_things)} right  "
                  f"{per_group}  nearest right regardless: {nearest_right}")
    seconds = round(time.time() - started, 1)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    variants.sort(key=lambda v: -v["right"])
    summary = {"model": MODEL, "gpu": args.gpu, "seconds": seconds, "best": {k: variants[0][k] for k in ("entries", "prompts", "threshold", "right", "of")},
               "variants": variants}
    (out / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    with (out / "history.jsonl").open("a", encoding="utf-8") as history:
        history.write(json.dumps({"when": time.strftime("%Y-%m-%d %H:%M"), "seconds": seconds,
                                  "variants": [{k: v[k] for k in ("entries", "prompts", "threshold", "right", "of")} for v in variants]}) + "\n")
    print(f"\n{seconds} s. Best: entries as {variants[0]['entries']}, {variants[0]['prompts']} prompts, threshold "
          f"{variants[0]['threshold']}: {variants[0]['right']}/{variants[0]['of']}. Wrong there:")
    for thing, why in variants[0]["wrong"].items():
        print(f"  {thing:24} -> {why['nearest']} ({why['cosine']}), then {why['next']} ({why['next_cosine']}); fair: {why['allowed'] or 'nothing'}")


if __name__ == "__main__":
    main()
