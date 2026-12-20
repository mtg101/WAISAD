"""The folder of free sounds (plan: basic sound and music): fetched, cut to short loops, and listed.

data/sound_sources.json says, for each sound, what it sounds like (`about`, the words the game finds
it by meaning with), the page it's from and its licence as that page states it (only CC0 is
taken), the file to fetch (a sound, or a .zip and the file inside it: `member`), and where to cut
(`start` seconds in, `seconds` long). This fetches each into a cache (downloads/, not in git), cuts
it with ffmpeg to a mono Ogg Vorbis loop faded at its ends, and writes assets/sounds/<name>.ogg and
assets/sounds/sounds.json (what scripts/scene/scene_sound.gd reads), with each one's page and
licence kept beside it, so where every sound came from stays on record.

    python tools/gather_sounds.py            # fetch what's missing, cut, list
    python tools/gather_sounds.py --again    # cut every one again (after changing start or seconds)
"""

import argparse
import json
import pathlib
import shutil
import time
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = ROOT / "data" / "sound_sources.json"
CACHE = ROOT / "downloads" / "sounds"
OUT = ROOT / "assets" / "sounds"
FADE = 1.5
QUALITY = "3"  # Ogg Vorbis quality (about 110 kb/s mono): small, and fine for a background


def fetch(url: str) -> pathlib.Path:
    CACHE.mkdir(parents=True, exist_ok=True)
    name = url.rstrip("/").split("/")[-1].split("?")[0]
    path = CACHE / urllib.request.unquote(name)
    if not path.exists():
        req = urllib.request.Request(url, headers={"User-Agent": "sound-gatherer/1.0 (a game's CC0 sound folder)"})
        for tries in range(4):  # a site saying too many requests (Wikimedia's 429): waited out as it asks, and asked again
            try:
                with urllib.request.urlopen(req, timeout=300) as r, open(path, "wb") as f:
                    shutil.copyfileobj(r, f)
                break
            except urllib.error.HTTPError as e:
                path.unlink(missing_ok=True)
                if e.code not in (429, 503) or tries == 3:
                    raise
                after = e.headers.get("Retry-After", "")
                time.sleep(min(300, int(after)) if after.isdigit() else 30 * (tries + 1))
        time.sleep(5)  # gently: one file every few seconds
    return path


def source_file(s: dict) -> pathlib.Path:
    got = fetch(s["url"])
    if not s.get("member"):
        return got
    inside = CACHE / (got.stem + "_" + pathlib.Path(s["member"]).name)
    if not inside.exists():
        with zipfile.ZipFile(got) as z:
            with z.open(s["member"]) as src, open(inside, "wb") as dst:
                shutil.copyfileobj(src, dst)
    return inside


def length(src: pathlib.Path) -> float:
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(src)], capture_output=True, text=True)
    try:
        return float(out.stdout.strip())
    except ValueError:
        return 0.0


def cut(src: pathlib.Path, dst: pathlib.Path, start: float, seconds: float) -> None:
    """A piece, faded at its ends; a source shorter than the piece is a loop already (hooves, an
    engine), kept whole and unfaded so it doesn't dip each time round."""
    whole = length(src)
    fades = []
    if whole <= 0.0 or whole - start > seconds:
        fades = ["-af", "afade=t=in:d=%s,afade=t=out:st=%s:d=%s" % (FADE, max(0.0, seconds - FADE), FADE)]
    else:
        start = 0.0
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", str(start), "-t", str(seconds), "-i", str(src), "-ac", "1", "-ar", "44100"]
                   + fades + ["-c:a", "libvorbis", "-q:a", QUALITY, str(dst)], check=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--again", action="store_true")
    ap.add_argument("--not-from", default="", help="leave sounds from this site unfetched for now (wikimedia: it refuses a run of downloads)")
    args = ap.parse_args()
    sources = json.loads(SOURCES.read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    listed = []
    missing = []
    refused = set()
    for s in sources:
        if "cc0" not in s["licence"].lower().replace(" ", ""):  # CC0 only (Russell, 20 Dec): not even a "public domain" mark
            print("skipped (not CC0): %s, %s" % (s["name"], s["licence"]))
            continue
        dst = OUT / (s["name"] + ".ogg")
        host = urllib.parse.urlparse(s["url"]).netloc
        if not dst.exists() and (host in refused or (args.not_from and args.not_from in s["url"])):
            missing.append(s["name"])
            continue
        if args.again or not dst.exists():
            try:
                cut(source_file(s), dst, float(s.get("start", 0)), float(s.get("seconds", 45)))
            except (OSError, subprocess.CalledProcessError) as e:  # broken, or refused after a few fair tries: left for later
                print("not yet: %s (%s)" % (s["name"], str(e)[:80]))
                if isinstance(e, urllib.error.HTTPError) and e.code in (429, 503):
                    refused.add(host)  # it said back off: nothing more asked of it this run
                    print("STOPPED asking %s: it refused after a few backed-off tries (%s)" % (host, str(e)[:120]))
                missing.append(s["name"])
                continue
        listed.append({"file": "res://assets/sounds/%s.ogg" % s["name"], "about": s["about"], "loop": s.get("loop", True),
                       "layer": s.get("layer", ""), "page": s["page"], "licence": s["licence"]})
        print("%-24s %6.0f KB  %s" % (s["name"], dst.stat().st_size / 1024, s["about"]))
    (OUT / "sounds.json").write_text(json.dumps(listed, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    if missing:
        print("%d not fetched yet (run again later): %s" % (len(missing), ", ".join(missing)))
    print("%d sounds, %.1f MB" % (len(listed), sum((OUT / (s["file"].split("/")[-1])).stat().st_size for s in listed) / 1e6))


if __name__ == "__main__":
    main()
