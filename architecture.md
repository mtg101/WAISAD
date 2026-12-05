# WAISAD: Architecture

How WAISAD works and where things are, so you can find your way and know where new things go. What's still to build is in [plan.md](plan.md); how each part got built is in the [devlog](docs/index.md).

The one big rule: **the LLM never gives coordinates.** It says what's there and how things relate; code decides where. And everything the LLM says is checked before it's used.

## The pipeline

```
 Narration (typed)
      │
      ▼
 ┌──────────────┐   prompt + schema      ┌───────────────┐
 │ NarrationSvc │ ─────────────────────▶ │  LLM backend  │  Ollama | Fake (fixtures)
 └──────────────┘ ◀── JSON spec ──────── └───────────────┘
      │
      ▼
 ┌──────────────────────────────────────┐
 │ judge: schema → repair → rules →     │  problems? retry once with them;
 │        coverage (the player's words) │  still no spec? keyword fallback
 └──────────────────────────────────────┘  → SubstitutionLog, RunLog
      │ valid Spec
      ▼                                                     (from here on: still to build)
 ┌──────────────┐   seeded RNG   ┌──────────────┐   ┌──────────────┐
 │    Layout    │ ─────────────▶ │   Builder    │ ─▶│   Reveal     │  corner / crest / fog
 │ terrain,path │   placements   │ kit assembly │   │ build anim   │
 └──────────────┘                └──────────────┘   └──────────────┘
      │                                                   │
      ▼                                                   ▼
 ┌──────────────┐                                  ┌──────────────┐
 │  WorldStore  │  canon: places, journeys, seeds  │ Weather/Time │  shaders, particles, light
 └──────────────┘                                  └──────────────┘
```

## Turning narration into a spec (built in M0 and M1)

`NarrationService.narrate(narration, state)` (`scripts/narration/narration_service.gd`) does the whole job and returns the spec, where it came from (`llm` or `fallback`), any problems, substitutions and timings:

1. **Prompt** (`scripts/narration/prompts.gd`): the rules, the catalogue (id and description of every asset), and two worked examples, an arrival and a journey. Examples must never paraphrase a test narration (see [llm-tuning.md](llm-tuning.md)).
2. **Schema** (`scripts/spec/spec_schema.gd`), built from the catalogue and sent to Ollama as `format`, so the reply can only use real asset ids and known values. Two shapes, one per kind (`anyOf`). Keys are sent in the order the model should think in: Godot's `JSON.stringify` sorts keys unless its third argument is `false`, so every call passes `false`.
3. **Judging** a reply (`judge()`):
   - **Schema check** (`schema_check.gd`): must fit, or it's not used.
   - **Repair** (`spec_repair.gd`): mends what's mechanical without spending a retry. Features that are people ("innkeeper") or parts of a building ("porch") are taken out, and an unmarked implied feature is marked.
   - **Rules** (`spec_rules.gd`): an arrival has a place, a twist and exactly one implied feature; relations point at real features or landmarks.
   - **Coverage** (`coverage.gd`): does the world match the words? It uses each catalogue asset's `words` (what players call it) to find things named but not built (*missing*), features built from the wrong asset (*mismatched*), and features named for something the kit hasn't got (*detected substitutions*, logged as if the model had declared them).
4. **Retry once** with every problem sent back, keeping the better reply. If neither fits the schema, **`fallback_spec.gd`** builds a plainer spec from keywords, so the world never stalls.
5. **Logs:** every narration, raw reply, spec, problem and repair goes to the run log (`scripts/util/run_log.gd`, JSON lines in `logs/`). Every substitution also goes to `logs/substitutions.jsonl` (`substitution_log.gd`), which `tools/file_asset_requests.py` turns into `asset-wanted` issues.

`NarrationService.state_after()` moves the world on (time of day, weather, how you're travelling).

**Backends** (`scripts/llm/`): `LLMBackend` is the interface (`ask_json`, `embed`, `warm_up`). `OllamaBackend` talks to local Ollama (`llama3.1:8b` for specs, `embeddinggemma` for embeddings). `FakeBackend` answers from the fixtures in `data/canned/` (the closest narration by word overlap) with hash-based embeddings, for tests and offline play.

## The spec

What the model returns, and what everything after it builds from. An arrival:

```json
{
  "ends": "at the inn, in the rain",
  "kind": "arrive",
  "time_of_day": {"from": "dusk", "to": "night"},
  "weather": {"from": "clear", "to": "rain"},
  "narration_echo": ["night approached", "carriage pulled into an inn", "rain started to fall"],
  "place": {
    "type": "inn",
    "features": [
      {"id": "inn", "asset": "building_inn", "implied": false, "relations": [{"rel": "faces", "target": "road"}]},
      {"id": "stables", "asset": "building_stable", "implied": true, "relations": [{"rel": "beside", "target": "inn"}]}
    ],
    "props": [{"asset": "lantern", "count": 2, "near": "inn"}],
    "people_hints": [{"role": "innkeeper", "count": 1, "traits": ["jolly", "old"]}]
  },
  "twist": "One traveller keeps glancing at the door, as if expecting someone.",
  "substitutions": []
}
```

A journey has `travel` instead of `place` and `twist`:

```json
"travel": {"mode": "road", "segments": [
  {"feature": "bend", "scenery": ["woods"], "passing": []},
  {"feature": "hill_crest", "scenery": ["hills"], "passing": ["shrine"]}
]}
```

- **`ends`** comes first: where the narration leaves the traveller. Saying that before choosing `kind` gets arrivals right much more often.
- **`narration_echo`** lists the player's details, so we can check each one made it into the world ("reflect the player's words back").
- **One implied feature and one twist** per arrival, from the concept's "Making it land".
- **`substitutions`:** `{"asked", "used"}` for anything named that the kit hasn't got (usually empty).
- **`people_hints`** are kept but not built in the PoC: they're canon for later.
- Allowed values (`TIME_OF_DAY`, `WEATHER`, `TRAVEL_MODE`, `SEGMENT_FEATURE`, `SCENERY`, `RELATION`, `LANDMARKS`) are constants in `spec_schema.gd`; asset ids and place types come from the catalogue.

## The catalogue and the kit

- **`assets/catalogue.json`**: the place types, and every thing the model may use (29): `id`, `kind` (building, ground, structure, prop, foliage), `description` (what the model reads), `words` (what players call it, for coverage), `suits` (which place types) and `build` (how to make it: below). The ids from M0's stub were kept, so fixtures and benches stay comparable.
- **`assets/kit/`**: the 3D models. Quaternius's free (CC0) Medieval Village, Fantasy Props and Stylized Nature MegaKits, glTF only, in `assets/kit/quaternius/<pack>/`, each with its `LICENSE.txt`. Models and textures are Git LFS files. Every pack is credited in [LICENSE-ASSETS.md](LICENSE-ASSETS.md).

## Building things (M2)

`scripts/build/builder.gd` makes the 3D thing for a catalogue entry from its `build`:
- `{"model": "village/Prop_Wagon"}`: one kit model, named by pack (`village/`, `props/`, `nature/`) and file;
- `{"model": [...]}`: one of several variants, picked by the seed (the trees, bushes, barrels);
- `{"recipe": "well"}`: a recipe in `assets/recipes/<name>.json`, either a **house** or **parts**;
- `"stand_in": "..."`: built from something close until a proper model exists (the carriage, the rowing boat).

A **parts** recipe places kit pieces, turned, tilted and scaled, plus lights: the well is four low stone walls, two posts, a small tiled roof and a bucket; the campfire is a ring of pebbles round three leaning logs, lit. `Builder.problems()` checks every entry can be built, and a test runs it.

`scripts/build/house.gd` builds a **house** recipe: its size in walls (2 m each), storeys (3 m each), wall styles (plaster, timber-framed, brick; the upper floors can differ), which front wall has the door, windows, the roof model, gable ends and a chimney. It places the kit's walls, corner posts, door, windows and roof, with the front facing +z and the origin in the middle of the footprint. The sketch scenes use these: `inn_at_dusk.tscn` builds the inn narration's place by hand, and `catalogue_grid.tscn` builds every catalogue entry in a grid (`--view=big` or `small`). `tools/shot.py` screenshots a scene (it opens a window for a moment: rendering doesn't work headless).

## Where things are

```
project.godot
addons/gdUnit4/          # third-party: the test framework (plain git, not LFS)
assets/
  catalogue.json         # what the model can build from
  kit/quaternius/        # the 3D kit (Git LFS)
  recipes/               # how to build things the kit hasn't got whole: houses and parts
scenes/console.tscn      # the narration console (the main scene for now)
scenes/sketch/           # scenes for looking at the kit: the inn at dusk, the catalogue grid
scripts/
  console/               # the console UI
  narration/             # NarrationService, prompts, keyword fallback
  llm/                   # LLMBackend, OllamaBackend, FakeBackend
  spec/                  # schema, schema check, rules, repair, coverage, catalogue, substitution log
  bench/                 # the prompt bench (run by tools/bench.py)
  build/                 # builder.gd (a catalogue entry's 3D thing), house.gd (houses from recipes)
  sketch/                # the sketch scenes' scripts
  util/                  # seeded RNG, run log, vectors
data/
  canned/                # fixtures: narration → spec, replayed by FakeBackend
  test_narrations.json   # the bench's narrations and what each should contain
tests/                   # unit/, data/, llm/ (opt-in): see tests.md
tools/                   # run_tests.py, bench.py, shot.py, lfs_size.py, file_asset_requests.py, import.bat, play.bat
docs/                    # the devlog, published by GitHub Pages; media/ for its pictures
.github/                 # tests workflow, Dependabot
logs/, reports/          # run logs, test and bench reports (not in git)
```

Still to come (see [plan.md](plan.md)): `assets/shaders/`, `scenes/place_view.tscn` and `journey_view.tscn`, and `scripts/layout/`, `journey/`, `world/` and `atmosphere/`.

## Decisions made

| Decision | Choice | Why |
|---|---|---|
| Setting (5 Dec) | Rustic pastoral with a light early-railway edge | Fits the painterly look, keeps carriage, river, train and boat all plausible, and steers players away from asking for hovercraft. |
| Asset kit (5 Dec) | Quaternius, free tiers to start | Made to be seen at eye level (you could walk through it and look up at the clocktower), which suits the reveal, later walking and interiors, and sitting inside a train. Modular walls and roofs suit building things from parts. Kenney reads as top-down/isometric. It must be CC0 (or similar) because the repo is public: Synty and most paid marketplace packs can't be redistributed. Pro ($9.99, also CC0) only if pieces we need are missing. |
| LLM | `llama3.1:8b` through Ollama | Already installed; fast enough (median about 2.7 s a narration). NobodyWho (llama.cpp inside Godot) later. |
| Spec format | JSON, enforced by Ollama's `format` (a JSON schema) | Constrains the model to real asset ids and known values; easy to check and log. |
| Embeddings | `embeddinggemma` through Ollama (KTBT found `nomic-embed-text` didn't work well) | Matching by meaning: finding places you've been (M6) and NPC memory later. Substitutions turned out not to need them: catalogue words catch those. |
| Save format | JSON world file (places, journeys, seeds) | Human-readable, diffable, matches "log everything". |
| Big files | Git LFS, watched by `tools/lfs_size.py` | Models and textures stay out of git's history; 10 GB free per account. |
