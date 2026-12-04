# When All Is Said and Done (WAISAD)

> You tell the story of a journey, and the world builds itself around the next corner.

WAISAD is a narrative world-building game. You are both the traveller and the storyteller: you describe where you are and where you go next ("the road winds down to a river", "as night falls the carriage pulls into an inn, just as the rain starts"), and a painterly 3D world appears to match. Whatever is made stays canon: it remains on the map and you can go back to it.

Your words decide **what** is there. The world decides **what's going on** there, so it can still surprise you.

## Status

Early stage: concept and plan only. The first goal is a **proof of concept** that shows the world only (no people) and answers one question: does going round the corner into a place you just described feel good?

## How it works

1. **Narrate.** Type what happens: arriving, travelling, or the weather and time changing.
2. **Spec.** A local LLM turns the narration into a structured spec: place type, buildings, props, how they relate, weather, time of day, plus one implied detail and one twist. It never gives coordinates.
3. **Validate.** The spec is checked against a JSON schema built from the asset catalogue. Anything that doesn't exist is swapped for the nearest real asset, and the swap is logged.
4. **Lay out and build.** Ordinary code places terrain, paths, buildings and props, then assembles them from a single asset kit.
5. **Reveal.** The place is built out of sight and shown as the camera comes round a bend, over a hill crest or out of the fog.

## Tech

| Area | Choice |
|---|---|
| Engine | Godot 4.7, GDScript |
| LLM | Local via [Ollama](https://ollama.com) (`llama3.1:8b` to start); NobodyWho (llama.cpp in Godot) later |
| Embeddings | `embeddinggemma` via Ollama, for finding the nearest asset, matching places you've already made, and NPC memory |
| Assets | One CC0 kit family; Blender for fixes |
| Look | Painterly, soft light, one shared shader and post-process pass |
| Voice (later) | whisper.cpp for speech to text, Piper for NPC voices |

Everything runs locally. A **fake AI mode** with canned specs and seeded randomness lets the whole pipeline run and be tested without a GPU.

## Getting started

> The project isn't scaffolded yet; these steps describe the intended setup.

1. Install [Godot 4.7](https://godotengine.org).
2. Install [Ollama](https://ollama.com) and pull the model:
   ```sh
   ollama pull llama3.1:8b
   ollama pull embeddinggemma
   ```
3. Open `project.godot` in Godot and run the main scene.
4. No GPU or Ollama? Switch to fake AI mode to play from canned fixtures.

## Development

A solo project: work is committed to `main` and synced from VS Code. Tests run locally before committing, and on GitHub after every push.

- **Run the tests locally:** `tools/test.ps1` (Windows) or `tools/test.sh`. These run lint and the unit, golden and data tests headless, using the fake AI, so no GPU is needed.
- **Include the real LLM:** add `--llm` to also run the integration tests against local Ollama (schema-valid output, echo check, latency).
- **GitHub Actions** runs the same script on every push to `main`.
- **Dependabot** opens a weekly grouped pull request when GitHub Actions or Python tools have updates; these are the only pull requests. Merge on GitHub once CI passes, then sync.
- **Docs change with code:** this README, [plan.md](plan.md) and [concept.md](concept.md) are updated in the same commit as the code they describe.

## Documents

- [concept.md](concept.md): the idea, core loop, art direction and open questions.
- [plan.md](plan.md): proof-of-concept scope, architecture, spec format, milestones and risks.
- [Devlog](https://mtg101.github.io/WAISAD/) ([source](docs/index.md)): progress notes, screenshots and clips.

## Roadmap

- **Proof of concept:** typed narration → world, four place types (inn, river crossing, hamlet, forest clearing), road journeys then river, train and boat, weather and time of day, hidden generation, canon and revisiting.
- **Then:** people as LLM agents with memory, a director that stirs things up, walking and interiors, voice, a hand-drawn map and a storybook of your journey.
