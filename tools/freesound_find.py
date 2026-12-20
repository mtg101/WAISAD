"""Sounds for the library's gaps, found on Freesound (plan: a bigger CC0 sound library).

For each search in data/freesound_wanted.json (from the heard things no sound fits yet), asks
Freesound's search for CC0 recordings 15 s to 10 min long, most downloaded first, and adds the top
few to data/sound_sources.json: the sound's page, its licence as Freesound gives it, and its
high-quality preview (an Ogg, fetched by tools/gather_sounds.py like any other; previews need no
sign-in). The API key is this PC's own, in tools/freesound_key.txt (not in git).

Fair to Freesound (its limits: 60 requests a minute, 2,000 a day): one search at a time, a few
seconds apart; told to back off (429, 503), it waits as asked a few times, then stops and says so.

    python tools/freesound_find.py            # search each wanted, add what's new
    python tools/freesound_find.py --dry      # show what it would add
"""

import argparse
import json
import pathlib
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
WANTED = ROOT / "data" / "freesound_wanted.json"
SOURCES = ROOT / "data" / "sound_sources.json"
KEY = ROOT / "tools" / "freesound_key.txt"
CC0 = "creativecommons.org/publicdomain/zero"


def search(key: str, query: str) -> list:
    params = urllib.parse.urlencode({
        "query": query, "filter": 'license:"Creative Commons 0" duration:[15 TO 600]',
        "fields": "id,name,license,duration,previews,url,num_downloads", "sort": "downloads_desc", "page_size": 10})
    req = urllib.request.Request("https://freesound.org/apiv2/search/text/?" + params,
                                 headers={"Authorization": "Token " + key, "User-Agent": "sound-gatherer/1.0 (a game's CC0 sound folder)"})
    for tries in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.loads(r.read())["results"]
        except urllib.error.HTTPError as e:
            if e.code not in (429, 503) or tries == 3:
                raise
            after = e.headers.get("Retry-After", "")
            time.sleep(min(300, int(after)) if after.isdigit() else 30 * (tries + 1))
    return []


def name_of(query: str, sound_id: int) -> str:
    return "fs_%s_%d" % (re.sub(r"[^a-z0-9]+", "_", query.lower()).strip("_"), sound_id)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    args = ap.parse_args()
    key = KEY.read_text(encoding="utf-8").strip()
    wanted = json.loads(WANTED.read_text(encoding="utf-8"))["wanted"]
    sources = json.loads(SOURCES.read_text(encoding="utf-8"))
    have_ids = {s.get("freesound_id") for s in sources}
    added = []
    for w in wanted:
        try:
            found = search(key, w["query"])
        except urllib.error.HTTPError as e:
            print("STOPPED: Freesound said %s after a few backed-off tries; %d searches left undone" % (e, len(wanted) - wanted.index(w)))
            break
        took = 0
        for s in found:
            if took >= int(w.get("take", 1)):
                break
            if CC0 not in s["license"] or s["id"] in have_ids:
                continue
            seconds = 90.0 if w["layer"] == "music" else 45.0
            added.append({"name": name_of(w["query"], s["id"]), "layer": w["layer"], "about": w["about"], "page": s["url"],
                          "licence": "CC0", "url": s["previews"]["preview-hq-ogg"], "start": 0, "seconds": min(seconds, float(s["duration"])),
                          "freesound_id": s["id"], "freesound_name": s["name"]})
            have_ids.add(s["id"])
            took += 1
            print("%-28s %4.0fs  %s" % (w["query"][:28], s["duration"], s["name"][:70]))
        if took == 0:
            print("%-28s (no CC0 recording found)" % w["query"][:28])
        time.sleep(3)  # gently: a search every few seconds
    print("%d to add" % len(added))
    if not args.dry and added:
        SOURCES.write_text(json.dumps(sources + added, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    sys.exit(main())
