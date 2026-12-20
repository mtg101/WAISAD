"""Which made thing would stand in for a new one: each probe's nearest kept shape by meaning.

For setting the stand-in's cut-off from judgement, not a guess (plan-details.md, "A like thing stands
in"). Embeds the kept shapes' words (user://made/kept.json) and each probe with embeddinggemma, as
the game does (OllamaBackend.embed, kind "document" for both), and prints each probe's nearest three
with their closeness, best first. Judge each: would the nearest do until its own is made?

    python tools/stand_in_try.py                 # the probes below
    python tools/stand_in_try.py "a broken well" "a birch"
"""

import json
import math
import os
import sys
import urllib.request

OLLAMA = "http://127.0.0.1:11434/api/embed"
MODEL = "embeddinggemma"
PREFIX = "title: none | text: "
KEPT = os.path.expandvars(r"%APPDATA%\Godot\app_userdata\WAISAD\made\kept.json")
PROBES = [
    "broken well", "church with tall windows", "birch tree", "oak tree", "old stone bridge",
    "fishing hut", "goat", "haystack", "lantern", "horse", "pine forest", "tavern", "abbey",
    "crumbling tower", "wooden fence", "boat", "rowing boat", "market cart", "barn", "temple",
    "cottage", "post office", "cat", "statue of a knight", "fountain", "scarecrow", "tent",
    "campfire", "watchtower", "dock",
]


def embed(texts):
    body = json.dumps({"model": MODEL, "input": [PREFIX + t for t in texts]}).encode()
    request = urllib.request.Request(OLLAMA, body, {"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(request, timeout=120).read())["embeddings"]


def cosine(a, b):
    dot = sum(x * y for x, y in zip(a, b))
    return dot / (math.sqrt(sum(x * x for x in a)) * math.sqrt(sum(y * y for y in b)))


def main():
    kept = list(json.load(open(KEPT, encoding="utf-8")).keys())
    probes = sys.argv[1:] or PROBES
    vectors = embed(kept + probes)
    kept_vectors, probe_vectors = vectors[:len(kept)], vectors[len(kept):]
    for words, vector in zip(probes, probe_vectors):
        near = sorted(((cosine(vector, k), w) for k, w in zip(kept_vectors, kept)), reverse=True)[:3]
        print("%-28s %s" % (words, "  ".join("%.2f %s" % pair for pair in near)))


if __name__ == "__main__":
    main()
