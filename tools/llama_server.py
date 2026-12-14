"""llama.cpp's llama-server for the try-out tools: a mixture-of-experts model split between the card and the PC's memory.

Ollama splits a model too big for the card by whole layers (slow). llama-server's --n-cpu-moe keeps only the experts
in the PC's memory and everything else (attention, shared layers, the context) on the card, so a 35B-A3B model reads
only the few experts each token uses. The try-out tools (language_try, understanding_try, scene_try) talk to it when
their model is named "llama:<anything>" (the name only labels the results; the server has one model loaded).

    python tools/llama_server.py serve        # start it, log card and PC memory every 5 s; Ctrl+C, or
                                              # taskkill /IM llama-server.exe, stops it (killing only this script
                                              # leaves llama-server running, holding the model in memory and part of the card)
    python tools/llama_server.py stats        # the last run's answers: seconds, prompt time, tokens a second

Setup (toolchain.md): the llama.cpp Windows CUDA build and the model's GGUF in one folder, named in
tools/llama_path.txt (this PC's own, not in git): <folder>/bin/llama-server.exe, <folder>/models/<MODEL>, <MMPROJ>.
"""
import argparse
import ctypes
import json
import os
import subprocess
import sys
import threading
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "reports" / "llama_server"
PORT = 8080
SERVER = "http://127.0.0.1:%d" % PORT
MODEL = "Qwen3.5-35B-A3B-Q4_K_M.gguf"
MMPROJ = "mmproj-F16.gguf"  # its eye: pictures go in as well as words
CORES = max(1, (os.cpu_count() or 2) // 2)  # the processor's physical cores, if it has two threads a core


def is_llama(model) -> bool:
    return str(model or "").startswith("llama:")


def chat(messages: list, schema: dict, temperature: float, seed: int, max_tokens: int) -> tuple:
    """Ollama-shaped messages (pictures as base64 in "images") to llama-server, thinking off, the answer held to schema.
    Returns (the answer's text, its timings), and logs the timings to reports/llama_server/answers.jsonl."""
    sent = []
    for m in messages:
        if m.get("images"):
            parts = [{"type": "text", "text": m["content"]}]
            parts += [{"type": "image_url", "image_url": {"url": "data:image/png;base64," + i}} for i in m["images"]]
            sent.append({"role": m["role"], "content": parts})
        else:
            sent.append({"role": m["role"], "content": m["content"]})
    body = {"messages": sent, "temperature": temperature, "seed": seed, "max_tokens": max_tokens,
            "response_format": {"type": "json_schema", "json_schema": {"name": "answer", "schema": schema}},
            "chat_template_kwargs": {"enable_thinking": False}}
    req = urllib.request.Request(SERVER + "/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
    started = time.time()
    with urllib.request.urlopen(req, timeout=900) as r:
        reply = json.loads(r.read())
    t = reply.get("timings", {})
    timing = {"when": time.strftime("%Y-%m-%d %H:%M:%S"), "seconds": round(time.time() - started, 2),
              "prompt_tokens": t.get("prompt_n"), "prompt_ms": t.get("prompt_ms"), "cached_tokens": t.get("cache_n"),
              "tokens": t.get("predicted_n"), "tokens_a_second": t.get("predicted_per_second")}
    OUT.mkdir(parents=True, exist_ok=True)
    with (OUT / "answers.jsonl").open("a", encoding="utf-8") as f:
        f.write(json.dumps(timing) + "\n")
    return reply["choices"][0]["message"]["content"], timing


class _Memory(ctypes.Structure):
    _fields_ = [("length", ctypes.c_ulong), ("load", ctypes.c_ulong), ("total", ctypes.c_ulonglong), ("free", ctypes.c_ulonglong),
                ("page_total", ctypes.c_ulonglong), ("page_free", ctypes.c_ulonglong), ("virtual_total", ctypes.c_ulonglong),
                ("virtual_free", ctypes.c_ulonglong), ("virtual_extended", ctypes.c_ulonglong)]


def pc_memory_gb() -> float:
    m = _Memory()
    m.length = ctypes.sizeof(_Memory)
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
    return round((m.total - m.free) / 2**30, 1)


def card_mib() -> int:
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=10)
        return int(out.stdout.split()[0])
    except (OSError, ValueError, IndexError, subprocess.TimeoutExpired):
        return -1


def serve(n_cpu_moe: int, context: int, threads: int, extra: list) -> None:
    folder = Path((ROOT / "tools" / "llama_path.txt").read_text(encoding="utf-8").strip())
    args = [str(folder / "bin" / "llama-server.exe"), "-m", str(folder / "models" / MODEL), "--mmproj", str(folder / "models" / MMPROJ),
            "-ngl", "99", "--n-cpu-moe", str(n_cpu_moe), "-c", str(context), "-np", "1", "-fa", "on", "-t", str(threads),
            "--port", str(PORT), "--jinja"] + [str(folder / "models" / a) if a.endswith(".gguf") else a for a in extra]
    OUT.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y-%m-%d_%H-%M")
    log = (OUT / ("server_%s.log" % stamp)).open("w", encoding="utf-8")
    before = {"card_mib": card_mib(), "pc_gb": pc_memory_gb()}
    server = subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS)
    peak = {"card_mib": 0, "pc_gb": 0.0}
    memory = (OUT / ("memory_%s.log" % stamp)).open("w", encoding="utf-8")
    print("llama-server starting (card %d MiB, PC %.1f GB in use before)" % (before["card_mib"], before["pc_gb"]), flush=True)
    try:
        ready = False
        while server.poll() is None:
            if not ready:
                try:
                    with urllib.request.urlopen(SERVER + "/health", timeout=5) as r:
                        ready = r.status == 200
                    if ready:
                        print("llama-server ready on %s" % SERVER, flush=True)
                except OSError:
                    pass
            card, pc = card_mib(), pc_memory_gb()
            peak = {"card_mib": max(peak["card_mib"], card), "pc_gb": max(peak["pc_gb"], pc)}
            memory.write("%s card %d MiB, PC %.1f GB\n" % (time.strftime("%H:%M:%S"), card, pc))
            memory.flush()
            time.sleep(5)
    except KeyboardInterrupt:
        pass
    finally:
        if server.poll() is None:
            server.terminate()
        code = server.wait()
        log.close()
        memory.close()
        if not ready:
            print("llama-server never got ready (exit code %s): see %s" % (code, log.name))
        row = {"when": stamp, "n_cpu_moe": n_cpu_moe, "context": context, "threads": threads, "extra": extra, "ready": ready, "exit_code": code,
               "before": before, "peak": peak}
        with (OUT / "runs.jsonl").open("a", encoding="utf-8") as f:
            f.write(json.dumps(row) + "\n")
        print("llama-server stopped: peak card %d MiB, PC %.1f GB (before: %d MiB, %.1f GB)" % (peak["card_mib"], peak["pc_gb"], before["card_mib"], before["pc_gb"]))


def stats(since: str) -> None:
    rows = [json.loads(line) for line in (OUT / "answers.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    rows = [r for r in rows if r["when"] >= since]
    if not rows:
        print("no answers since %s" % since)
        return

    def middle(key):
        values = sorted(r[key] for r in rows if r.get(key) is not None)
        return values[len(values) // 2] if values else 0

    print("%d answers since %s: middle %.1f s an answer, prompt %.0f ms (%s tokens), %.1f tokens a second" % (
        len(rows), since, middle("seconds"), middle("prompt_ms"), middle("prompt_tokens"), middle("tokens_a_second")))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("step", choices=["serve", "stats"])
    ap.add_argument("--n-cpu-moe", type=int, default=99, help="how many layers keep their experts in the PC's memory (99: all)")
    ap.add_argument("--context", type=int, default=8192)
    ap.add_argument("--threads", type=int, default=CORES)
    ap.add_argument("--since", default="", help="stats: answers from this time on (YYYY-MM-DD HH:MM)")
    args, extra = ap.parse_known_args()  # anything else goes to llama-server: -- --spec-type ngram-mod; -- -ub 64
    if args.step == "serve":
        serve(args.n_cpu_moe, args.context, args.threads, [a for a in extra if a != "--"])
    else:
        stats(args.since)


if __name__ == "__main__":
    sys.exit(main())
