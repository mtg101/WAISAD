# When All Is Said and Done (WAISAD)

> You tell the story of a journey, and the world builds itself around the next corner.

WAISAD is a narrative world-building game. You are both the traveller and the storyteller: you describe where you are and where you go next ("the road winds down to a river", "as night falls the carriage pulls into an inn, just as the rain starts"), and a painterly 3D world appears to match. Whatever is made stays canon: it remains on the map and you can go back to it.

Your words decide **what** is there. The world decides **what's going on** there, so it can still surprise you.

## Status

The first goal was a **proof of concept** that shows the world only (no people) and answers one question: does going round the corner into a place you just described feel good? It does (5 Dec 2026).

**Where it's got to** (6 Dec 2026, M10 done): the proof of concept is built. You ride a carriage along a road, seen from its seat, a boat on a river or the sea, or a train, and type what happens next. The local LLM turns your words into a world spec, checked against the schema, the rules and the words themselves. A journey ("through the woods and over a hill, past a shrine"; "by train through a tunnel"; "down the river under a bridge") is built ahead of you as you ride. An arrival at an inn, a river crossing, a hamlet or a forest clearing is laid out and built from the Quaternius kit out of sight, then revealed round a bend, over a hill, out of a tunnel or out of a fog bank, rising out of the ground as you come to it. It's all drawn in a soft painterly look, by day, dusk or night, under a clear blue sky, cloud, rain, a thunderstorm or fog, as the narration says, with a rainbow, the northern lights, shooting stars, a full moon or a red sky when you name one, and an eerie, cheerful or bleak light when you say a place is creepy, jolly or desolate. Name something the kit hasn't got in a place (a gryphon statue, a windmill, a teapot house) and the storyteller designs it, from a family of shapes it knows (a creature, a vessel, a tower, a castle...) or from parts, and it's built in its place, its own size; a town or a city gets its houses, and water a place names is water; things seen on the way (birds overhead, deer by the road) are designed and passed too. Everywhere you arrive is canon: saved, so the world carries on next time, and "we went back to the inn by the river" takes you back the way you came to the same inn, laid out the same. You can say it instead of typing: hold Alt (or Y on a controller), speak, and let go; whisper.cpp hears it on this PC. Say things as often as you like: the storyteller takes them one at a time, in order, and a place said before you've reached the last one waits until you've looked round it. Above the box, each narration shows what it became and where it's got to; beside it, four suggestions of what could happen next, from the storyteller, to pick instead of typing or speaking; F1 opens a testing dashboard beside it, with every step, timing and graph.

**To see it:** F5 in VS Code ("Play WAISAD") starts the new game: hold Alt (Y on a controller) and say what happens next, type it and press Enter, or pick one of the four suggestions with 1 to 4, a click or the d-pad; the right stick (or the mouse, right button held) looks round; F1 the testing dashboard (it opens on what it's doing, what's next and when; "Show all the stats" for the rest); top right, what's being made and when (F2 hides it); Esc the options (voice, the storyteller speaking, things made from pictures, starting a new journey). Stopped at a place, 5 to 8 (or LB and the d-pad) go to its things; the world's kept, so the next play sets off again from the last place, and you can go back to places you've been. The story so far sits above the box. "Old game (till the new one replaces it)" in Run and Debug is the old one, carrying on its saved world: type what happens next and press Enter, or hold Alt (Y on a controller) and say it; or, while it's being tried out, pick one of the four suggestions at the bottom right with a click, 1 to 4 (the box empty) or a controller's d-pad; once you've arrived, "go to the stables" walks you there, and asking for something the place hasn't got builds it where you can't see it, rising as you come to it (four more suggestions there, 5 to 8, or LB and the d-pad); a controller's right stick looks round, and clicking it looks ahead again (F1 shows or hides the testing dashboard, a portrait window of its own beside the game, with buttons for testing: every narration from what you said to what was built, with its timings, and graphs of the graphics card and frame rate; Shift+F1 the step-by-step trail over the game; Esc the options). `python tools/autoplay.py --turns 20` lets the new game play itself (`--old` the old one) (the storyteller plays a traveller on a quest) and writes a report of how it coped. "Make anything (the test rig)" in Run and Debug is for testing what the storyteller designs: type or pick something to make, watch each step, turn the result round and give it a verdict (1, 2 and 3; on a controller, Y, X and B). "Console" in Run and Debug shows the spec for a narration beside a 3D view; "Look: a place" shows the fixtures' places (N for the next, S for another layout, T for the time of day, W for the weather). Screenshots are in the [devlog](https://mtg101.github.io/WAISAD/).

**The new game** (since 12 Dec; F5, with our own trained reader checking each narration when it's in Ollama): the storyteller writes each narration in a language of its own (the way, the ground, the things, the light), with no list of what may be built, and the scene is drawn from it where the road has got to. Things come as plain blocks at once, take a designed shape, then are made from a picture (painted by FLUX.2 Klein, shaped by TripoSR) and kept. The storyteller's reading is **spoken aloud** by Kokoro. Built and parked: **fast then right** (`-- --right --fast=qwen3.5:4b` on the command line), a quick model drawing each scene at once and a bigger one putting it right in view (the bigger one tried, Qwen3.5-35B-A3B, was no better than the 9B). It replaces the old game once it can do what that does.

**Next:** our own reader, trained on this PC on Claude's labels, says what happens 98% right (the storyteller 75%); the new game asks it every narration (`--pair`). Everything in the game runs locally: playing never calls Claude. What's left: [plan.md](plan.md).

## How it works

1. **Narrate.** Type what happens: arriving, travelling, or the weather and time changing.
2. **Spec.** A local LLM turns the narration into a structured spec: place type, buildings, props, how they relate, weather, time of day, plus one implied detail and one twist. It never gives coordinates.
3. **Validate.** The spec is checked against a JSON schema built from the asset catalogue. Anything that doesn't exist is swapped for the nearest real asset, and the swap is logged.
4. **Lay out and build.** Ordinary code places terrain, paths, buildings and props, then assembles them from a single asset kit.
5. **Reveal.** The place is built out of sight and shown as the camera comes round a bend, over a hill crest or out of the fog.

## Tech

| Area | Choice |
|---|---|
| Golden rules | [golden-rules.md](golden-rules.md): whatever is narrated happens; the model decides, code only builds |
| Setting | Rustic pastoral with a light early-railway edge: villages, inns, rivers, carriages, the odd steam train |
| Engine | Godot 4.7, GDScript |
| LLM | Local via [Ollama](https://ollama.com) (`qwen3.5:9b`); llama.cpp's `llama-server` for try-outs (Qwen3.5-35B-A3B, a mixture of experts); NobodyWho (llama.cpp in Godot) later |
| Embeddings | `embeddinggemma` via Ollama, for matching places you've already made (M6) and NPC memory later |
| Assets | [Quaternius](https://quaternius.com) (CC0): the free Medieval Village, Fantasy Props and Stylized Nature MegaKits, plus recipes that build houses and other things from their parts |
| Look | Painterly: three shared shaders (buildings and props, plants, glass) with soft banded light, plus Godot's fog, colour grade and bloom |
| Things made from pictures | FLUX.2 Klein 4B through ComfyUI paints a thing; TripoSR shapes it (the new game) |
| Voice | [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (`large-v3-turbo`, compressed, on the GPU) for speech to text, push to talk; Kokoro 82M on the processor speaks the storyteller's reading (the new game) |

Everything runs locally. A **fake AI mode** with canned specs and seeded randomness lets the whole pipeline run and be tested without a GPU.

## Getting started

1. Install [Godot 4.7](https://godotengine.org) (standard build, not .NET) and put the full path of its `.exe` in `tools/godot_path.txt` (one line; not in git).
2. Install [Ollama](https://ollama.com) and pull the models:
   ```sh
   ollama pull qwen3.5:9b
   ollama pull embeddinggemma
   ```
3. For narrating out loud: install whisper.cpp and its `large-v3-turbo` model (see [toolchain.md](toolchain.md#setting-up)); the game starts it when it needs it. Without it, you type.
4. For linting: `python -m venv .venv`, then `.venv\Scripts\pip install -r tools/requirements.txt`.
5. In VS Code with the Godot Tools extension, set `godotTools.editorPath.godot4` in `.vscode/settings.json` (this PC's own), then press **F5**. That starts the game: you're on the road; type what happens next and press Enter.
6. No GPU or Ollama? The game uses the **fake AI** (answers from the fixtures in `data/canned/`) when Ollama doesn't answer, and says so; the console has a choice of the two.

## Development

A solo project: work is committed to `main` and synced from VS Code. Tests run locally before committing, and on GitHub after every push.

- **Run the tests locally:** `python tools/run_tests.py` (or VS Code's Run Test Task). It lints, imports the assets, and runs every test headless with the fake AI, so no GPU is needed.
- **Include the real LLM:** add `--llm` to also run the live tests against local Ollama (a schema-valid spec in time, embeddings, each of the four place types built from live narration, and going back to the right place) and whisper.cpp (a recording heard word for word, in time).
- **Play:** F5 in VS Code (Godot Tools extension) or the "Play WAISAD (no debugger)" task starts the new game. The old game ("Old game (till the new one replaces it)" in Run and Debug): type what happens next ("we took the road through the woods...", "at dusk we came to an inn by the river...", "we went back to the inn") and press Enter. The world is saved as you go (`world.json` in Godot's user folder, `%APPDATA%/Godot/app_userdata/WAISAD/` on Windows) and carried on next time; `-- --new` starts again. "Console" in Run and Debug opens the narration console instead (the spec beside a 3D view; Tab hides the console). For the sketch scenes, pick "Look: a place", "Look: the inn" or "Look: the catalogue" (in "a place", N shows the next fixture and S another seed; T changes the time of day, W the weather). Assets are imported first automatically, for tests and play alike.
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
