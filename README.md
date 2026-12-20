# When All Is Said and Done (WAISAD)

> You tell the story of a journey, and the world builds itself around the next corner.

WAISAD is a narrative world-building game. You are both the traveller and the storyteller: you describe where you are and where you go next ("the road winds down to a river", "as night falls the carriage pulls into an inn, just as the rain starts"), and a painterly 3D world appears to match. Whatever is made stays canon: it remains on the map and you can go back to it.

Your words decide **what** is there. The world decides **what's going on** there, so it can still surprise you.

## Status

The first goal was a **proof of concept** that shows the world only (no people) and answers one question: does going round the corner into a place you just described feel good? It does (5 Dec 2026).

**Where it's got to** (15 Dec 2026): the game is the new one, and the old one has gone. The old one (to 6 Dec, the proof of concept) built places from a list of kit pieces, with rules in code for journeys, arrivals, going back and walking round a place; it showed the idea felt good, but it was all rules, so it went (15 Dec). Now the storyteller writes each narration in a language of its own (the way, the ground, the things, the light), with no list of what may be built, and the scene is drawn from it where the road has got to. Things come as plain blocks at once, take a designed shape, then are made from a picture (painted by FLUX.2 Klein, shaped by TripoSR) and kept. The storyteller's reading is **spoken aloud** by Kokoro. Built and parked: **fast then right** (`-- --right --fast=qwen3.5:4b` on the command line), a quick model drawing each scene at once and a bigger one putting it right in view (the bigger one tried, Qwen3.5-35B-A3B, was no better than the 9B).

**To see it:** F5 in VS Code ("Play WAISAD") starts the game: hold Alt (Y on a controller) and say what happens next, type it and press Enter, or pick a suggestion with 1 to 4, a click or the d-pad; the right stick (or the mouse, right button held) looks round, its click looking ahead again; the left stick (or the mouse wheel) moves the view in and out, its click putting it back; X (or F3) shows each thing's name above it; F1 the testing dashboard (it opens on what it's doing, what's next and when; "Show all the stats" for the rest); Esc the options (voice, the storyteller speaking, things made from pictures, starting a new journey). Stopped at a place, 5 to 8 (or LB and the d-pad) go to its things; the world's kept, so the next play sets off again from the last place, and you can go back to places you've been. The story so far sits above the box. `python tools/autoplay.py --turns 20` lets the game play itself (the storyteller plays a traveller on a quest) and writes a report of how it coped. "Make anything (the test rig)" in Run and Debug is for testing what the storyteller designs: type or pick something to make, watch each step, turn the result round and give it a verdict (1, 2 and 3; on a controller, Y, X and B). "Console" in Run and Debug shows the spec for a narration beside a 3D view; "Look: a place" shows the fixtures' places (N for the next, S for another layout, T for the time of day, W for the weather). Screenshots are in the [devlog](https://mtg101.github.io/WAISAD/).


**Next:** our own reader, trained on this PC on Claude's labels, says what happens 98% right (the storyteller 75%); the game asks it every narration (`--pair`). Everything in the game runs locally: playing never calls Claude. What's left: [plan.md](plan.md).

## How it works

1. **Narrate.** Say or type what happens next, or pick a suggestion.
2. **Read.** The storyteller (a local LLM) writes it in the game's language: the way, the ground, the things and where they are, the light. Our own small reader checks what happens.
3. **Draw.** Code lays the scene out from that, where the road has got to; every thing named comes at once as a block.
4. **Make.** Each block is designed into a shape, then made from a picture, and kept.
5. **Ride on.** The way goes on when nothing's said; a stop stops; a place is kept and can be gone back to.

## Tech

| Area | Choice |
|---|---|
| Golden rules | [golden-rules.md](golden-rules.md): whatever is narrated happens; the model decides, code only builds |
| Setting | Rustic pastoral with a light early-railway edge: villages, inns, rivers, carriages, the odd steam train |
| Engine | Godot 4.7, GDScript |
| LLM | Local via [Ollama](https://ollama.com): our own storyteller (`waisad-storyteller`, Qwen 3.5 4B trained on Claude's answers); `qwen3.5:9b` for tools and the AI eye; llama.cpp's `llama-server` for try-outs (Qwen3.5-35B-A3B, a mixture of experts) |
| Embeddings | `embeddinggemma` via Ollama, for NPC memory later |
| Assets | [Quaternius](https://quaternius.com) (CC0): the free Medieval Village, Fantasy Props and Stylized Nature MegaKits, plus recipes that build houses and other things from their parts |
| Look | Painterly: three shared shaders (buildings and props, plants, glass) with soft banded light, plus Godot's fog, colour grade and bloom |
| Things made from pictures | FLUX.2 Klein 4B through ComfyUI paints a thing; TripoSR shapes it |
| Voice | [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (`small.en` on the processor, leaving the graphics card to making things) for speech to text, push to talk; Kokoro 82M on the processor speaks the storyteller's reading, in a voice picked in the options (British or American, a man or a woman) |

Everything runs locally. A **fake AI mode** with canned specs and seeded randomness lets the whole pipeline run and be tested without a GPU.

## Getting started

1. Install [Godot 4.7](https://godotengine.org) (standard build, not .NET) and put the full path of its `.exe` in `tools/godot_path.txt` (one line; not in git).
2. Install [Ollama](https://ollama.com) and pull the models:
   ```sh
   ollama pull qwen3.5:9b
   ollama pull embeddinggemma
   ```
   The game's storyteller is our own trained model, `waisad-storyteller`, made as in [toolchain.md](toolchain.md#setting-up) ("Training our own reader").
3. For narrating out loud: install whisper.cpp and its `small.en` model (see [toolchain.md](toolchain.md#setting-up)); the game starts it when it needs it. Without it, you type.
4. For linting: `python -m venv .venv`, then `.venv\Scripts\pip install -r tools/requirements.txt`.
5. In VS Code with the Godot Tools extension, set `godotTools.editorPath.godot4` in `.vscode/settings.json` (this PC's own), then press **F5**. That starts the game: you're on the road; say or type what happens next.
6. No GPU or Ollama? The game uses the **fake AI** (answers from the fixtures in `data/canned/`) when Ollama doesn't answer, and says so; the console has a choice of the two.

## Development

A solo project: work is committed to `main` and synced from VS Code. Tests run locally before committing, and on GitHub after every push.

- **Run the tests locally:** `python tools/run_tests.py` (or VS Code's Run Test Task). It lints, imports the assets, and runs every test headless with the fake AI, so no GPU is needed.
- **Include the real LLM:** add `--llm` to also run the live tests against local Ollama (a schema-valid spec in time, embeddings, each of the four place types built from live narration) and whisper.cpp (a recording heard word for word, in time).
- **Play:** F5 in VS Code (Godot Tools extension) or the "Play WAISAD (no debugger)" task starts the game. The world is saved as you go (`scene_world.json` in Godot's user folder, `%APPDATA%/Godot/app_userdata/WAISAD/` on Windows) and carried on next time; Esc, "Start a new journey" starts again. "Console" in Run and Debug opens the narration console instead (the spec beside a 3D view; Tab hides the console). For the sketch scenes, pick "Look: a place", "Look: the inn" or "Look: the catalogue" (in "a place", N shows the next fixture and S another seed; T changes the time of day, W the weather). Assets are imported first automatically, for tests and play alike.
- **Bench the prompt:** `python tools/bench.py` runs every narration in `data/test_narrations.json` through the live model (seeds 1, 2, 3) and scores each against what it should contain. The summary goes in `reports/bench/`. `--only id,id`, `--seeds 1` and `--label name` narrow it down.
- **Fixtures:** in the console, **Save as fixture** keeps the model's last reply in `data/canned/`, so the fake AI replays what the real model said.
- **Git LFS:** models, textures and other large files go through Git LFS (see `.gitattributes`). `python tools/lfs_size.py` (also run after the tests) shows how much is stored of the account's free 10 GB and how much the next push would add, and warns before a big one.
- **Asset requests:** things players ask for that the kit hasn't got are logged in `logs/substitutions.jsonl`. `python tools/file_asset_requests.py` shows the `asset-wanted` issues it would open; `--apply` opens or updates them.
- **GitHub Actions** runs the same script on every push to `main`.
- **Dependabot** opens a weekly grouped pull request when GitHub Actions or Python tools have updates; these are the only pull requests. When their tests pass they're merged and their branches deleted: update and move on, trusting the tests.
- **Docs change with code:** the docs below are updated in the same commit as the code they describe. More on testing in [tests.md](tests.md), and on setup, the repo and GitHub in [toolchain.md](toolchain.md).

## Documents

- [concept.md](concept.md): the idea, core loop, art direction and open questions.
- [plan.md](plan.md): what's left to build: the two stages after the proof of concept and the open questions; each part's detail and the risks in [plan-details.md](plan-details.md).
- [Devlog](https://mtg101.github.io/WAISAD/) ([source](docs/index.md)): what's been built and learned, newest first, with screenshots and clips.
- [architecture.md](architecture.md): how it works and where things are: the narration pipeline, the spec, the catalogue and kit, the look, laying out and building places, decisions made.
- [llm-tuning.md](llm-tuning.md): what we've learned about the model's replies, open and fixed.
- [tests.md](tests.md): how it's tested, the bench and fixtures.
- [toolchain.md](toolchain.md): the tools, setting up, the repo and GitHub.

## Roadmap

- **Proof of concept (done, 5 Dec 2026):** typed narration → world, four place types (inn, river crossing, hamlet, forest clearing), road journeys then river, train and boat, weather and time of day, hidden generation, canon and revisiting.
- **Then, in two stages:** (1) a richer world with no people yet: what you name gets made without a list for everything (matched by meaning, variations, recipes of parts, generated shapes), going inside buildings, wilderness and events, a hand-drawn map and a storybook; (2) people as LLM agents with memory and voices, and a director that stirs things up.

## Licence

WAISAD is free and open source, under share-alike licences:

- **Code** (GDScript, scenes, project files, tools): [GNU General Public License v3.0](LICENSE). You can use, modify and share it, including commercially, but any distributed version must also be released under the GPL with its source.
- **Docs and original creative work** (documentation, prompts, catalogue descriptions, test narrations, later art): [CC BY-SA 4.0](LICENSE-ASSETS.md).
- **Third-party code, models and assets** keep their own licences, listed in [LICENSE-ASSETS.md](LICENSE-ASSETS.md).
