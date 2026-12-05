"""The graphics card, for the tools that time the live models (bench.py, mesh_try.py): is anything
else on it that would make their timings wrong, or crowd their models into ordinary memory? The
game's own check is scripts/llm/models.gd.

    import card
    why = card.busy(own=["llama3.1:8b", "embeddinggemma"])   # None if it's quiet enough
"""
import json
import subprocess
import urllib.request

SERVER = "http://127.0.0.1:11434"
# Other programs' share of the card that still counts as quiet (MB): Windows, a browser, Steam and
# an editor use about 2.7 to 3.7 GB here with no model loaded.
QUIET_MB = 4500


def memory():
    """(used MB, total MB) of the first card, or None if nvidia-smi can't say."""
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=memory.used,memory.total", "--format=csv,noheader,nounits"],
                             capture_output=True, text=True, timeout=10).stdout
        used, total = out.strip().splitlines()[0].split(",")
        return int(used), int(total)
    except (OSError, ValueError, IndexError, subprocess.SubprocessError):
        return None


def loaded():
    """What Ollama has loaded: [(name, MB, MB on the card)]; [] if it can't be asked."""
    try:
        with urllib.request.urlopen(SERVER + "/api/ps", timeout=10) as reply:
            models = json.loads(reply.read().decode()).get("models", [])
    except (OSError, ValueError):
        return []
    return [(m["name"], m.get("size", 0) // 2**20, m.get("size_vram", 0) // 2**20) for m in models]


def _ours(name, own):
    return any(name == o or name == o + ":latest" for o in own)


def busy(own=()):
    """Why the card isn't quiet enough to time on, or None: another program's model in Ollama
    (KTBT's, say), one of ours partly in ordinary memory, or other programs using more than
    QUIET_MB."""
    models = loaded()
    others = [name for name, _, _ in models if not _ours(name, own)]
    if others:
        return f"Ollama has other models loaded ({', '.join(others)}): something else (the game, the bench, KTBT) is using it"
    spilled = [name for name, mb, card_mb in models if card_mb < mb]
    if spilled:
        return f"{', '.join(spilled)} is partly in ordinary memory"
    found = memory()
    if found is None:
        return None
    ours_mb = sum(card_mb for _, _, card_mb in models)
    if found[0] - ours_mb > QUIET_MB:
        return f"other programs are using {(found[0] - ours_mb) / 1024:.1f} GB of the graphics card"
    return None
