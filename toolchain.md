# WAISAD: Toolchain

The tools WAISAD needs on a Windows PC, how they're set up, and how the repo and GitHub are configured. Testing is in [tests.md](tests.md).

| Tool | What it's for | Version |
|---|---|---|
| Godot | Engine and editor (GDScript) | 4.7.2, **standard** build (not .NET) |
| Ollama | Runs the local models over HTTP (127.0.0.1:11434) | Latest |
| `llama3.1:8b` | Turns narration into a spec | through Ollama |
| LLaMA-Mesh (`hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M`) | M9's try-out only, so far: writes low-poly 3D shapes as text (`tools/mesh_try.py`). About 6 GB on the card alone, so it takes turns with the storyteller. Ollama takes its template for Llama Guard's, so it's sent raw (Llama 3.1's chat format written out) | through Ollama; optional |
| `embeddinggemma` | Embeddings (matching by meaning) | through Ollama |
| whisper.cpp | Speech to text: `whisper-server` (127.0.0.1:8178), started by the game when it's needed | release b5907, CUDA 12.4 build |
| `ggml-large-v3-turbo-q5_0.bin` | The speech model: large-v3-turbo, compressed (q5_0). About 1.1 GB of graphics memory while the game runs, about 0.15 s a sentence on a 12 GB graphics card. `ggml-small.en.bin` (1.0 GB, as fast, hears a little worse) is the fallback | from Hugging Face (ggerganov/whisper.cpp), 574 MB |
| Graphics memory | The local models share the card: qwen3.5:9b 6.5 GB, embeddinggemma 0.7 GB, whisper 1.1 GB while the game runs; with the game and the desktop (about 2.2 GB), about 11.7 GB of a 12 GB card. The rule is nothing spilling into the PC's memory, not a fixed budget. The game reads the card with `nvidia-smi` (it comes with NVIDIA's driver) and waits for room before loading a model (`scripts/llm/models.gd`) | |
| Python | Tools: tests, bench, LFS check, asset requests | 3.12+, with a `.venv` for gdtoolkit |
| gdtoolkit | `gdlint` | pinned in `tools/requirements.txt` (Dependabot keeps it current) |
| Git and Git LFS | Version control; LFS for models, textures and other big files | Git LFS 3.x |
| GitHub CLI (`gh`) | Dependabot merges, asset-wanted issues, reading runs | `C:\Program Files\GitHub CLI\gh.exe` |
| VS Code | Editing, tasks, F5 to play | with the Godot Tools extension |

## Setting up

1. **Godot:** install 4.7.2 (standard) and put the full path of its console `.exe` in `tools/godot_path.txt` (one line; this PC's own, not in git).
2. **Ollama:** install it, then `ollama pull qwen3.5:9b` (the storyteller, which also reads pictures as the AI eye) and `ollama pull embeddinggemma`; `gemma4:12b` is the yardstick drafts are also run on. For fast then right, `ollama pull qwen3.5:4b` (the quick reader; `qwen3.5:2b` and `qwen3.5:0.8b` for the size test).
3. **whisper.cpp** (for narrating out loud): from its [releases](https://github.com/ggml-org/whisper.cpp/releases), unzip `whisper-bin-win-cuda-12.4.0-x64.zip` (or `whisper-bin-x64.zip` with no NVIDIA card: slower) so `whisper-server.exe` is in `%LOCALAPPDATA%\Programs\whisper.cpp\`, and put [`ggml-large-v3-turbo-q5_0.bin`](https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin) in its `models\` folder. The game starts the server when it needs it and stops it when it quits; if the game's killed, a server may be left running, which the next run uses. Elsewhere: `[voice] server` and `model` in `settings.cfg` in Godot's user folder.
4. **Python tools:** `python -m venv .venv`, then `.venv\Scripts\pip install -r tools/requirements.txt`.
5. **Git LFS:** `git lfs install` once, before cloning (or `git lfs pull` after), so the models arrive as real files, not pointers.
6. **Things made from pictures** (the plan's "Things made from pictures"; the new game starts ComfyUI and `tools/made/shape_server.py` itself, with no window, and stops them when it ends): ComfyUI's portable build with FLUX.2 Klein 4B and its text encoder (as KTBT has them), its folder in `tools/comfyui_path.txt` (this PC's own, not in git). The 3D models have their own Python, `.venv-3d` (not in git): `py -3.14 -m venv .venv-3d`; torch from `https://download.pytorch.org/whl/cu130`; `omegaconf einops "transformers<5" trimesh "rembg[cpu]" PyMCubes huggingface-hub Pillow imageio`; and TripoSR's code cloned into `.venv-3d/TripoSR` (MIT; its weights come from Hugging Face on first use). Transformers 5 renamed the image encoder's weights, so it's kept below 5; PyMCubes stands in for torchmcubes, which needs CUDA's compiler.
7. **A mixture-of-experts model** (`tools/llama_server.py`; the new game's `--right`, which starts `llama-server` itself): llama.cpp's Windows CUDA build from its [releases](https://github.com/ggml-org/llama.cpp/releases) (`llama-<build>-bin-win-cuda-13.5-x64.zip` and `cudart-llama-bin-win-cuda-13.5-x64.zip`, both unzipped into `<folder>/bin`), and `Qwen3.5-35B-A3B-Q4_K_M.gguf` and `mmproj-F16.gguf` from [unsloth/Qwen3.5-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen3.5-35B-A3B-GGUF) in `<folder>/models`; the folder in `tools/llama_path.txt` (this PC's own, not in git). `python tools/llama_server.py serve` starts it with the experts in the PC's memory and the rest on the card (`--n-cpu-moe 32` was quickest on this PC; anything it doesn't know goes on to `llama-server`, e.g. `-- -ub 128`); the try-out tools use it when given `--model llama:<a label>`.
8. **The reading spoken** (optional: without it the game is silent): Kokoro 82M (Apache-2.0) on its own Python 3.13, set up as KTBT's toolchain has it: `py install -y --target=<folder>\python 3.13`, then `<folder>\python\python.exe -m pip install kokoro-onnx soundfile`, and `kokoro-v1.0.int8.onnx` and `voices-v1.0.bin` from github.com/thewh1teagle/kokoro-onnx's model-files-v1.0 release in `<folder>\models`; the folder in `tools/kokoro_path.txt` (this PC's own, not in git). The new game starts `tools/speak_server.py` with no window and it stops itself 2 minutes after the game's gone; `<folder>\python\python.exe tools/speak_server.py --try "words"` times one line into `reports/speak_try.wav`.
9. **VS Code:** set `godotTools.editorPath.godot4` in `.vscode/settings.json` (this PC's own). Then **F5** plays the game, carrying on the saved world ("Play WAISAD (a new world)" starts again; "Console" in Run and Debug opens the narration console, and the "Look:" entries the sketch scenes), Terminal → Run Test Task runs the tests, and Run Task has "Run tests with the live LLM", "Import assets" and "Play WAISAD (no debugger)". The new game is "Play: scenes from the language (new)", and "Play: fast then right (the 35B correcting the 4B)" adds the bigger storyteller (it needs the mixture-of-experts model set up, above).

Tools that need a picture open Godot's window through `tools/launch_quietly.py`: minimized and unfocused from the start (Windows' `SW_SHOWMINNOACTIVE`), with the focus handed back if Godot takes it as it opens, so nothing pops up over the screen. It still draws there, but only for its first several seconds: after that a minimized window's pictures stop changing (seen 13 Dec, from about a minute into a game run, and in a few seconds when a script holds the frame). Quick pictures (`scene_shots.gd`) are fine; a long ride's pictures need `--behind` (on a screen, but behind the user's window: ask first).

Assets are imported automatically before tests and play (`tools/import.bat`, run by `run_tests.py`, the VS Code tasks and F5): nobody opens the editor just to import.

## The repo

- **`.gitignore`:** `.godot/`, `logs/`, `reports/`, `cache/`, `build/`, `.venv/`, `tools/godot_path.txt`, gdUnit4's runner config, and `.vscode/` apart from the shared tasks, launch and extensions.
- **`.gitattributes`:** LF line endings for all text (Godot writes LF everywhere; `.bat` files keep CRLF). Git LFS for binaries: images, models (`.glb`, `.bin`, `.fbx`, `.obj`, `.blend`), audio, fonts, GGUF. Two exceptions stay in plain git: `addons/` (gdUnit4) and `docs/media/` (GitHub Pages can't serve LFS files).
- **`.editorconfig`:** tabs for GDScript and Godot files, 2 spaces for JSON and YAML, UTF-8 and LF.
- **Git LFS budget:** GitHub's free plan gives each account 10 GB of LFS storage and 10 GB of downloads a month, and every version pushed stays stored. `python tools/lfs_size.py` (also run after the tests) shows what's stored and what the next push would add. It warns over 250 MB in one push or 2 GB stored, and says stop over 1 GB or 5 GB. GitHub's tests fetch LFS files through a cache, so they only download them again when they change.
- **Licences:** code under GPL-3.0 ([LICENSE](LICENSE)); docs and original creative work under CC BY-SA 4.0, and every third-party piece with its own licence, in [LICENSE-ASSETS.md](LICENSE-ASSETS.md).

## GitHub

- **Solo, on `main`:** commits go straight on `main` and sync from VS Code. Planning stays in Markdown in the repo (the plan, the devlog), not Issues or Projects.
- **Tests** on every push to `main` (see [tests.md](tests.md)).
- **Security:** every free protection is on: Dependabot alerts and security updates, secret scanning and push protection (a push with a key or token is blocked), private vulnerability reporting, and CodeQL code scanning (default setup).
- **Dependabot** (`.github/dependabot.yml`): one grouped pull request a week each for GitHub Actions and the Python tools. These are the only pull requests. When one's lint and tests pass, it's squash-merged and its branch deleted; if they fail, it waits for a look.
- **Devlog** at `docs/index.md`, published by GitHub Pages (from `/docs` on `main`) at <https://mtg101.github.io/WAISAD/>. Newest entries at the top; pictures and short clips in `docs/media/`.
- **Asset requests as issues:** `python tools/file_asset_requests.py` groups the substitution log by what was asked for and shows the `asset-wanted` issues it would open or update (count, what was used instead, example narrations). `--apply` files them; `--log` reads another log (such as the bench's); `--min` sets how often a thing must be asked for (default 2). Things the kit already has, and landmarks, are skipped.
- **Later:** releases with exported builds, once there's a way to ship or point at the model.
