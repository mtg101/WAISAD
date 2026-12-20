"""The storyteller's reading spoken: Kokoro (a small local voice model, on the processor, never the
graphics card) behind a tiny web service the game asks for each line's sound.

Runs on Kokoro's own Python (its folder in tools/kokoro_path.txt, this PC's own; setup in
toolchain.md), started by the game (scripts/scene/scene_speaker.gd) with no window:

    <kokoro>/python/pythonw.exe tools/speak_server.py [--port 8198]

GET /health answers "ok" once the model's loaded. GET /voices lists Kokoro's English voices (JSON: American
"a..." and British "b..." ids; "f" a woman, "m" a man). POST /say {"text", "voice", "speed"} answers the
line as a WAV (16-bit, 24 kHz, one channel). Lines and their times go to logs/speak_server.log. It
stops itself if nobody's asked it anything (health included) for IDLE seconds: the game's gone.
"""

import argparse
import io
import json
import os
import threading
import time
import wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
VOICE = "bm_fable"
LANG = "en-gb"
THREADS = 2  # gentle on the processor: the game, Ollama and llama-server share it
IDLE = 120.0
MODEL = "kokoro-v1.0.int8.onnx"  # a quarter the size, about as clear

kokoro = None
last_asked = time.monotonic()
lock = threading.Lock()


def kokoro_folder() -> Path:
    return Path((HERE / "kokoro_path.txt").read_text(encoding="utf-8").strip())


def log(line: str) -> None:
    (ROOT / "logs").mkdir(exist_ok=True)
    with open(ROOT / "logs" / "speak_server.log", "a", encoding="utf-8") as f:
        f.write(time.strftime("%H:%M:%S ") + line + "\n")


def load() -> None:
    global kokoro
    os.environ.setdefault("OMP_NUM_THREADS", str(THREADS))
    import onnxruntime
    from kokoro_onnx import Kokoro

    folder = kokoro_folder() / "models"
    options = onnxruntime.SessionOptions()
    options.intra_op_num_threads = THREADS
    options.inter_op_num_threads = 1
    session = onnxruntime.InferenceSession(str(folder / MODEL), options, providers=["CPUExecutionProvider"])
    kokoro = Kokoro.from_session(session, str(folder / "voices-v1.0.bin"))
    log("ready")


def wav(samples, rate: int) -> bytes:
    import numpy

    pcm = (numpy.clip(samples, -1.0, 1.0) * 32767).astype("<i2").tobytes()
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm)
    return out.getvalue()


def say(text: str, voice: str = VOICE, speed: float = 1.0) -> bytes:
    started = time.monotonic()
    with lock:  # one line at a time
        samples, rate = kokoro.create(text, voice=voice, speed=speed, lang="en-us" if voice.startswith("a") else LANG)
    log("said %.1fs in %.2fs: %s" % (len(samples) / rate, time.monotonic() - started, text))
    return wav(samples, rate)


class Handler(BaseHTTPRequestHandler):
    def _answer(self, code: int, body: bytes, kind: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):  # noqa: N802 (http.server's name)
        global last_asked
        last_asked = time.monotonic()
        if self.path == "/health" and kokoro is not None:
            self._answer(200, b"ok", "text/plain")
        elif self.path == "/voices" and kokoro is not None:
            english = [v for v in kokoro.get_voices() if v[:1] in ("a", "b") and v[1:2] in ("f", "m")]
            self._answer(200, json.dumps(sorted(english)).encode("utf-8"), "application/json")
        else:
            self._answer(503, b"loading", "text/plain")

    def do_POST(self):  # noqa: N802
        global last_asked
        last_asked = time.monotonic()
        try:
            asked = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            body = say(str(asked["text"]), str(asked.get("voice", VOICE)), float(asked.get("speed", 1.0)))
            self._answer(200, body, "audio/wav")
        except Exception as e:  # the game's told, and goes on in silence
            log("failed: %r" % e)
            self._answer(500, str(e).encode("utf-8"), "text/plain")

    def log_message(self, *_):
        pass


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8198)
    ap.add_argument("--try", dest="try_text", help="say this once into reports/speak_try.wav, timed, and stop")
    args = ap.parse_args()
    load()
    if args.try_text:
        started = time.monotonic()
        body = say(args.try_text)
        (ROOT / "reports").mkdir(exist_ok=True)
        (ROOT / "reports" / "speak_try.wav").write_bytes(body)
        print("%.2fs to make %d bytes" % (time.monotonic() - started, len(body)))
        return
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    while time.monotonic() - last_asked < IDLE:
        time.sleep(2)
    log("nobody's asked for %ds: stopping" % IDLE)
    server.shutdown()


if __name__ == "__main__":
    main()
