# When All Is Said and Done (WAISAD)

> You tell the story of a journey, and the world builds itself around the next corner.

WAISAD is a narrative world-building game. You are both the traveller and the storyteller: you describe where you are and where you go next ("the road winds down to a river", "as night falls the carriage pulls into an inn, just as the rain starts"), and a painterly 3D world appears to match. Whatever is made stays canon: it remains on the map and you can go back to it.

Your words decide **what** is there. The world decides **what's going on** there, so it can still surprise you.

## Status

The first goal is a **proof of concept** that shows the world only (no people) and answers one question: does going round the corner into a place you just described feel good?

**Where it's got to** (5 Dec 2026, M4 done): type narration in the console, and the local LLM turns it into a world spec, checked against the schema, the rules and your own words. Narrate an arrival at an inn, a river crossing, a hamlet or a forest clearing, and the place is laid out and built in 3D from the Quaternius kit: the ground, the road or river, buildings where your words put them, props and trees. It's drawn in a soft painterly look, by day, dusk or night, in clear weather, rain or fog, as the narration says.

**To see it:** F5 in VS Code opens the console. Type an arrival, press Ctrl+Enter, and the place is built in the 3D view on the right (Tab hides the console, so it fills the window). Or pick "Look: a place" in Run and Debug first: N for the next place, S for another layout, T for the time of day, W for the weather. Screenshots are in the [devlog](https://mtg101.github.io/WAISAD/).

**Next** (M5): journeys, and the place revealed round a corner. The milestones, and what you'll see after each: [plan.md](plan.md).

## How it works

1. **Narrate.** Type what happens: arriving, travelling, or the weather and time changing.
2. **Spec.** A local LLM turns the narration into a structured spec: place type, buildings, props, how they relate, weather, time of day, plus one implied detail and one twist. It never gives coordinates.
3. **Validate.** The spec is checked against a JSON schema built from the asset catalogue. Anything that doesn't exist is swapped for the nearest real asset, and the swap is logged.
4. **Lay out and build.** Ordinary code places terrain, paths, buildings and props, then assembles them from a single asset kit.
5. **Reveal.** The place is built out of sight and shown as the camera comes round a bend, over a hill crest or out of the fog.

## Tech

| Area | Choice |
|---|---|
| Setting | Rustic pastoral with a light early-railway edge: villages, inns, rivers, carriages, the odd steam train |
| Engine | Godot 4.7, GDScript |
| LLM | Local via [Ollama](https://ollama.com) (`llama3.1:8b` to start); NobodyWho (llama.cpp in Godot) later |
| Embeddings | `embeddinggemma` via Ollama, for matching places you've already made (M6) and NPC memory later |
| Assets | [Quaternius](https://quaternius.com) (CC0): the free Medieval Village, Fantasy Props and Stylized Nature MegaKits, plus recipes that build houses and other things from their parts |
| Look | Painterly: three shared shaders (buildings and props, plants, glass) with soft banded light, plus Godot's fog, colour grade and bloom |
| Voice (later) | whisper.cpp for speech to text, Piper for NPC voices |

Everything runs locally. A **fake AI mode** with canned specs and seeded randomness lets the whole pipeline run and be tested without a GPU.

## Getting started

1. Install [Godot 4.7](https://godotengine.org) (standard build, not .NET) and put the full path of its `.exe` in `tools/godot_path.txt` (one line; not in git).
2. Install [Ollama](https://ollama.com) and pull the models:
   ```sh
   ollama pull llama3.1:8b
   ollama pull embeddinggemma
   ```
3. For linting: `python -m venv .venv`, then `.venv\Scripts\pip install -r tools/requirements.txt`.
4. In VS Code with the Godot Tools extension, set `godotTools.editorPath.godot4` in `.vscode/settings.json` (this PC's own), then press **F5**. That opens the **narration console**: type an arrival and press Ctrl+Enter, and the place is built in the 3D view, with what the AI made of your words beside it.
5. No GPU or Ollama? Pick **Fake AI (canned)** in the console to answer from fixtures in `data/canned/`.

## Development

A solo project: work is committed to `main` and synced from VS Code. Tests run locally before committing, and on GitHub after every push.

- **Run the tests locally:** `python tools/run_tests.py` (or VS Code's Run Test Task). It lints, imports the assets, and runs every test headless with the fake AI, so no GPU is needed.
- **Include the real LLM:** add `--llm` to also run the live tests against local Ollama (a schema-valid spec in time, embeddings, and each of the four place types built from live narration).
- **Play:** F5 in VS Code (Godot Tools extension) or the "Play WAISAD" task opens the console: type an arrival ("we came to an inn by the river at dusk...") and press Ctrl+Enter, and the place is built in the 3D view on the right (Tab hides the console). For the sketch scenes, pick "Look: a place", "Look: the inn" or "Look: the catalogue" in Run and Debug first (in "a place", N shows the next fixture and S another seed; T changes the time of day, W the weather). What there is to see at each stage: [plan.md](plan.md#what-youll-see-at-each-stage). Assets are imported first automatically, for tests and play alike.
- **Bench the prompt:** `python tools/bench.py` runs every narration in `data/test_narrations.json` through the live model (seeds 1, 2, 3) and scores each against what it should contain. The summary goes in `reports/bench/`. `--only id,id`, `--seeds 1` and `--label name` narrow it down.
- **Fixtures:** in the console, **Save as fixture** keeps the model's last reply in `data/canned/`, so the fake AI replays what the real model said.
- **Git LFS:** models, textures and other large files go through Git LFS (see `.gitattributes`). `python tools/lfs_size.py` (also run after the tests) shows how much is stored of the account's free 10 GB and how much the next push would add, and warns before a big one.
- **Asset requests:** things players ask for that the kit hasn't got are logged in `logs/substitutions.jsonl`. `python tools/file_asset_requests.py` shows the `asset-wanted` issues it would open; `--apply` opens or updates them.
- **GitHub Actions** runs the same script on every push to `main`.
- **Dependabot** opens a weekly grouped pull request when GitHub Actions or Python tools have updates; these are the only pull requests. When their tests pass they're merged and their branches deleted: update and move on, trusting the tests.
- **Docs change with code:** the docs below are updated in the same commit as the code they describe. More on testing in [tests.md](tests.md), and on setup, the repo and GitHub in [toolchain.md](toolchain.md).

## Documents

- [concept.md](concept.md): the idea, core loop, art direction and open questions.
- [plan.md](plan.md): what's left to build: the proof of concept's scope, the next milestone, the ones after, issues and risks.
- [Devlog](https://mtg101.github.io/WAISAD/) ([source](docs/index.md)): what's been built and learned, newest first, with screenshots and clips.
- [architecture.md](architecture.md): how it works and where things are: the narration pipeline, the spec, the catalogue and kit, the look, laying out and building places, decisions made.
- [llm-tuning.md](llm-tuning.md): what we've learned about the model's replies, open and fixed.
- [tests.md](tests.md): how it's tested, the bench and fixtures.
- [toolchain.md](toolchain.md): the tools, setting up, the repo and GitHub.

## Roadmap

- **Proof of concept:** typed narration → world, four place types (inn, river crossing, hamlet, forest clearing), road journeys then river, train and boat, weather and time of day, hidden generation, canon and revisiting.
- **Then:** people as LLM agents with memory, a director that stirs things up, walking and interiors, voice, a hand-drawn map and a storybook of your journey.

## Licence

WAISAD is free and open source, under share-alike licences:

- **Code** (GDScript, scenes, project files, tools): [GNU General Public License v3.0](LICENSE). You can use, modify and share it, including commercially, but any distributed version must also be released under the GPL with its source.
- **Docs and original creative work** (documentation, prompts, catalogue descriptions, test narrations, later art): [CC BY-SA 4.0](LICENSE-ASSETS.md).
- **Third-party code, models and assets** keep their own licences, listed in [LICENSE-ASSETS.md](LICENSE-ASSETS.md).
