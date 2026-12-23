# When All Is Said and Done (WAISAD)

> You tell the story of a journey, and the world builds itself around the next corner.

WAISAD is a narrative world-building game. You are both the traveller and the storyteller: you say where you are and where you go next ("the road winds down to a river", "as night falls the carriage pulls into an inn, just as the rain starts"), and a painterly 3D world appears to match. What's made stays: it's on the map, and you can go back to it.

Your words decide **what** is there. The world decides **what's going on** there, so it can still surprise you.

Everything runs on your own PC: the AI models that read what you say, design what's in it and make it in 3D are all local, so playing costs nothing and needs no account.

## Where it's got to

A personal exploration, built with Claude Code; progress, with pictures, is in the [devlog](https://mtg101.github.io/WAISAD/).

- **The proof of concept** (5 Dec 2026) answered its one question: going round the corner into a place you've just described feels good. It built places from a list of kit pieces with rules in code, so it was rebuilt without lists (15 Dec).
- **Now** (22 Dec 2026), whatever you say is drawn, not just what a list has:
  - Our own **storyteller** (Qwen 3.5 4B, trained on this PC) writes each narration in the game's own language: the way, the ground, the things and where they are, their sizes, the light.
  - Each thing appears at once as a block, then as a like thing already made, then as its own: **painted** by FLUX.2 Klein and **shaped** by TripoSR, about 6 seconds a thing, then made whole from every side by **TRELLIS.2** when the card's free, and kept.
  - The ground and the road are painted from their own words; what you ride in is made and seen from behind; places have names, a map of where you've been, and you can go back.
  - Things have their own ground (a cottage's garden, an inn's yard); the weather falls round you; what's heard and any music play from a folder of free sounds; and each scene fills in with what anyone would expect there but wasn't said (a village's other houses, lanes leaving the road).
  - You can narrate aloud (whisper.cpp), and the storyteller's reading is **spoken** (Kokoro).
  - **Lived in** (22 Dec): things move, swing and react as they're said; a clock on the map moves the sun on, travelling or staying, and a narration still sets it; lanterns and lamps on buildings glow and come on at dusk; far hills and spires stand on the skyline; small far figures are painted cards; and the map has a north.
- **Retrained** (23 Dec): the storyteller trained again on everything it's now asked; F5 plays it, the one before kept to go back to.
- **Since** (23 Dec): land with shape (hills, valleys, rolling downs), music always playing, things done over from the dashboard, a busy place drawn even when the storyteller runs out, and a **storybook** of each journey: a page a place, your words as said, a photo of each place as you leave it (Esc, "The storybook").
- **Next:** a play of all that, then the next retrain: [plan.md](plan.md).

## How it works

1. **Narrate.** Say or type what happens next, or pick one of four suggestions.
2. **Read.** The storyteller writes it in the game's language. It decides everything that's there; code never adds or corrects content ([golden rules](golden-rules.md)).
3. **Draw.** Code lays the scene out from that answer where the road has got to, every thing named as a block at once.
4. **Make.** Each block is designed, painted and shaped into its own 3D thing while you watch, and kept.
5. **Ride on.** The way goes on until you say otherwise; a stop stops; a place is kept and can be gone back to.

## Playing

| To | Keyboard and mouse | Controller |
|---|---|---|
| Say what happens next | hold Alt and speak, or type and press Enter | hold Y and speak |
| Pick a suggestion | 1 to 4, or click | d-pad |
| Look round / look ahead again | right mouse button held / its click | right stick / its click |
| Move the view in and out, round what's ridden / put it back | mouse wheel | left stick / its click |
| Show each thing's name | F3 | X |
| At a place, go to one of its things | 5 to 8 | LB and the d-pad |
| The map of where you've been | Tab (click a place to go back there) | View |
| The testing dashboard | F1 | |
| Options (voice, speaking, making things, a new journey), the storybook | Esc | Start |

The world is kept between plays: the next one sets off again from the last place. Esc, "Start a new journey", forgets it.

## What you need

- **Windows** with an **NVIDIA card with 12 GB** (built on an RTX 3080 Ti). The storyteller, the painter and the shape-maker take turns on it.
- [Godot 4.7](https://godotengine.org) (standard build), [Ollama](https://ollama.com), Python, and VS Code with the Godot Tools extension.
- To make things from pictures: ComfyUI with FLUX.2 Klein and TRELLIS.2, and TripoSR (in [toolchain.md](toolchain.md#setting-up)). Without them, things stay as blocks and stand-ins.
- No card at all? The game falls back to a **fake AI** (canned answers from `data/canned/`) and says so; the tests use it too.

## Getting started

1. Install Godot and put the full path of its `.exe` in `tools/godot_path.txt` (one line; not in git).
2. `git lfs install`, then clone, so the 3D models arrive as real files.
3. Pull the models:
   ```sh
   ollama pull embeddinggemma
   ```
4. **The storyteller** is a model called `waisad-storyteller`. Ours is trained on this PC and isn't shared: neither the trained models nor the play logs and answers they're trained on. Start with the untrained 4B under that name:
   ```sh
   ollama pull qwen3.5:4b
   ollama cp qwen3.5:4b waisad-storyteller
   ```
   It answers in the game's language, only less often right. Then train your own from your own play ([toolchain.md](toolchain.md#setting-up), "Training our own reader"): your narrations are kept in `logs/`; `tools/language_data.py` picks them and writes them out to be answered (we had Claude answer them, on our own account; any model you trust will do); `tools/language_train.py` trains the 4B on the answers; `tools/reader_to_ollama.py` puts it into Ollama as `waisad-storyteller`.
5. Python tools: `python -m venv .venv`, then `.venv\Scripts\pip install -r tools/requirements.txt`.
6. Optional: whisper.cpp for narrating aloud, Kokoro for the spoken reading, ComfyUI (Klein, TRELLIS.2) and TripoSR for things made from pictures: all in [toolchain.md](toolchain.md#setting-up). The game starts each itself when it needs it.
7. In VS Code set `godotTools.editorPath.godot4` in `.vscode/settings.json`, then press **F5**. You're on the road: say what happens next.

Assets are imported automatically before play and tests; there's no need to open Godot's editor.

## Development

A solo project: work goes straight on `main`; tests run locally before each commit and on GitHub after each push.

- **Tests:** `python tools/run_tests.py` lints, imports the assets and runs every test headless with the fake AI, so no card is needed. `--llm` adds the live tests against Ollama and whisper.cpp. More in [tests.md](tests.md).
- **The bench:** every change to what the AI is asked is measured before and after, on narrations it's never trained on (`tools/bench.py`, and `tools/language_try.py` for the language); results in [llm-tuning.md](llm-tuning.md).
- **Self-play:** `python tools/autoplay.py --turns 20` lets the game play itself and reports how it coped; `tools/night_ride.py` rides whole journeys overnight for judging blind in the morning.
- **Other views** in VS Code's Run and Debug: "Make anything (the test rig)" to watch one thing designed and made, and "Console" for an answer beside a 3D view.
- **Git LFS:** models and textures go through LFS; `python tools/lfs_size.py` (also after the tests) shows what's stored of the free 10 GB and warns before a big push.
- **Dependabot** opens the only pull requests; they're merged when their tests pass.
- **The docs change with the code,** in the same commit.

## Documents

- [concept.md](concept.md): the idea, the core loop and the art direction.
- [golden-rules.md](golden-rules.md): what every change is checked against.
- [plan.md](plan.md): what's left to build, in order, and the two stages after; each part's detail and the risks in [plan-details.md](plan-details.md).
- [Devlog](https://mtg101.github.io/WAISAD/) ([source](docs/index.md)): what's been built and learned, newest first.
- [architecture.md](architecture.md): how it works and where things are.
- [llm-tuning.md](llm-tuning.md): what we've learned about the models' answers.
- [tests.md](tests.md): how it's tested, the bench and fixtures.
- [toolchain.md](toolchain.md): the tools, setting up, the repo and GitHub.

## After the proof of concept

1. **A fuller world with nobody in it:** places laid out (streets, walls, greens), going inside buildings, time passing, sound placed and made by AI, a storybook of the journey with a hand-drawn map.
2. **People:** the people a narration puts there, as AI characters with goals, secrets and memories; talking to them by voice; and a director that stirs things up.

## Licence

WAISAD is free and open source, under share-alike licences:

- **Code** (GDScript, scenes, project files, tools): [GNU General Public License v3.0](LICENSE). You can use, modify and share it, including commercially, but any distributed version must also be released under the GPL with its source.
- **Docs and original creative work** (documentation, prompts, test narrations, later art): [CC BY-SA 4.0](LICENSE-ASSETS.md).
- **Third-party code, models and assets** keep their own licences, listed in [LICENSE-ASSETS.md](LICENSE-ASSETS.md).
