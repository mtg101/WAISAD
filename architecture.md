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
      ▼
 ┌──────────────┐   seeded RNG   ┌──────────────┐   ┌──────────────┐
 │    Layout    │ ─────────────▶ │   Builder    │ ─▶│   Journey    │  the road, built as you ride;
 │ terrain, plan│   placements   │ kit assembly │   │  and reveal  │  places hidden, then rising
 └──────────────┘                └──────────────┘   └──────────────┘
   built in M4                     built in M2, M4    built in M5 │
      │                                                   ▼
      ▼                                            ┌──────────────┐
 ┌──────────────┐                                  │ Weather/Time │  built in M3: atmosphere.gd
 │  WorldStore  │  canon: places, the road between └──────────────┘
 └──────────────┘  them, seeds; Recall goes back (M6)
```

## Turning narration into a spec (built in M0 and M1)

`NarrationService.narrate(narration, state)` (`scripts/narration/narration_service.gd`) does the whole job and returns the spec, where it came from (`llm` or `fallback`), any problems, substitutions and timings:

1. **Prompt** (`scripts/narration/prompts.gd`): the rules, the catalogue (id and description of every asset), and two worked examples, an arrival and a journey. Examples must never paraphrase a test narration (see [llm-tuning.md](llm-tuning.md)).
2. **Schema** (`scripts/spec/spec_schema.gd`), built from the catalogue and sent to Ollama as `format`, so the reply can only use real asset ids and known values. Two shapes, one per kind (`anyOf`). Keys are sent in the order the model should think in: Godot's `JSON.stringify` sorts keys unless its third argument is `false`, so every call passes `false`.
3. **Judging** a reply (`judge()`):
   - **Schema check** (`schema_check.gd`): must fit, or it's not used.
   - **Repair** (`spec_repair.gd`): mends what's mechanical without spending a retry. Features that are people ("innkeeper") or parts of a building ("porch") are taken out, and an unmarked implied feature is marked. The time of day and the weather are put back as they were if they changed and the narration has no word about them (`TIME_SAID`, `WEATHER_SAID`). Things a journey passes that the narration doesn't name, and no declared substitution uses, are taken out. A journey goes the way the narration names (`FallbackSpec.mode_named()`: the last one named, the one you end up on), and a fog bank where it says nothing of fog is a plain stretch.
   - **Rules** (`spec_rules.gd`): an arrival has a place, a twist and exactly one implied feature; relations point at real features or landmarks. `narration_problems()` also reads the words: a journey whose narration stops somewhere ("stop at", "pulled into", "came to", "reached": `STOPS_AT`) is a problem, so the retry is asked to make it an arrival.
   - **Coverage** (`coverage.gd`): does the world match the words? It uses each catalogue asset's `words` (what players call it) to find things named but not built (*missing*), features built from the wrong asset (*mismatched*), and features named for something the kit hasn't got (*detected substitutions*, logged as if the model had declared them).
   - **The kit by meaning** (`kit_meaning.gd`, M9): before a reply is checked, the words for things that the lists don't know (`Coverage.unknown()`: the last word of each thing named with "a" or "an", feature names, what the model says it substituted) are matched to the nearest catalogue entry by `embeddinggemma`, each entry embedded once as its words, each word asked as "a hovel" and looked up once a session. A match at 0.52 or closer (`KitMeaning.SURE`) counts as the entry's own word in coverage (a missing hovel is sent back as "the kit's building_hut"); a further one is logged as a substitution with its `nearest` entry. With no embeddings, only the lists count. The fake AI's embeddings are hashed words, so a word only comes near an entry sharing it, or by the odd hash collision (deterministic, so tests stay repeatable). Each lookup is in the run log (`meaning`) and the F1 trail.
4. **Retry once** with every problem sent back, keeping the better reply. If neither fits the schema, **`fallback_spec.gd`** builds a plainer spec from keywords, so the world never stalls.
5. **Logs:** every narration, each try (`ask`) and answer (`reply`, with its problems and repairs), the raw reply, the spec and what the game did with it go to the run log (`scripts/util/run_log.gd`, JSON lines in `logs/`); the game's F1 trail is the same log in plain words, as it's written (`RunLog.watchers`). Every substitution also goes to `logs/substitutions.jsonl` (`substitution_log.gd`), which `tools/file_asset_requests.py` turns into `asset-wanted` issues.

`NarrationService.state_after()` moves the world on (time of day, weather, how you're travelling).

**Backends** (`scripts/llm/`): `LLMBackend` is the interface (`ask_json`, `embed`, `warm_up`). `OllamaBackend` talks to local Ollama (`llama3.1:8b` for specs, `embeddinggemma` for embeddings). `FakeBackend` answers from the fixtures in `data/canned/` (the closest narration by word overlap) with hash-based embeddings, for tests and offline play.

**The models on the graphics card** (`scripts/llm/models.gd`, M9): the game shares the card, and Ollama, with whatever else is running (KTBT uses some of the same models), and a model that doesn't fit spills into ordinary memory and grinds the whole PC. So the storyteller (at the start and before each narration) and whisper (when the game starts it) are loaded through `Models.ready_for(role, warm)`: already loaded, all on the card (by anyone), and it goes straight on; otherwise it reads the card (`card.gd`: `nvidia-smi` for memory, Ollama's `/api/ps` for what's loaded and how much is on the card), and loads only if the model fits with 0.5 GB to spare. If not, it waits, says so on the status line ("Waiting for the graphics card: other programs are using 6.2 GB of 12, and the storyteller needs 5.7 GB. Close something to go on.") and in F1, and looks again every 5 s; narrations wait their turn meanwhile. After loading it checks the model is all on the card; if part spilled and the game loaded it, it's let go and the wait starts again, now with its real size. It only ever lets go of models the game loaded itself (`ours`). With the fake AI there's no card, and if `nvidia-smi` can't be read it loads as before. The tools that time the live models (`tools/bench.py`, `tools/mesh_try.py`) check the same way first (`tools/card.py`) and stop unless told `--anyway` (so does `run_tests.py --llm`). The embedder (embeddinggemma) is made ready the same way, after the storyteller.

**Shapes made while it's quiet** (`scripts/mesh/workshop.gd`, M9): after each narration, `Workshop.want_from(substitutions)` queues what was built as nothing, or stood in for by a building, structure or prop, if `worth()` passes it (1 to 3 words, none of them generic, a colour, a person, a part of a building or the scene's; at most 3 a narration; not one already made, queued, or failed this session). When the game has been quiet for `QUIET_SECONDS` (15 s: nothing busy, heard, queued or held), `game.gd` calls `work()`: it lets go of the storyteller and embedder (`Models.release`, only if the game loaded them) and, through `before_shaping`, of whisper if the game started it (`SpeechBackend.started_here()`, `let_go()`: the shape-maker's 6.2 GB didn't fit beside it on a 12 GB card with the desktop's share; `speech_state` is `resting`), loads the shape-maker through `ready_for("shape_maker")`, and asks `shape_maker.gd` (LLaMA-Mesh, raw Llama 3.1 prompt, the paper's wording, temperature 0.6) up to 3 times; each reply is cut down to its `v` and `f` lines and measured (`mesh_check.gd`), and the first with no problems is saved in the world (`WorldStore` data `"shapes"[words] = {obj, tries, faces, made}`), then the shape-maker is let go and `after_shaping` starts whisper again, however it ended. Alt while whisper's resting stops the shape (still queued) and starts whisper instead of listening. The next narration reloads the storyteller as usual. `narrate()` calls `workshop.stop()` first: the request is abandoned and the word stays queued. It asks `ready_for(..., wait = false)`: background work never waits for the card or puts "close something" on the status line; with no room it's logged (`shape_waits`) and the workshop rests for `REST_SECONDS` (120 s), the thing still queued. If the shape-maker won't load, `out_of_order` is set and nothing more is shaped that session. With the fake AI, `fake_shape_maker.gd` answers from `tests/data/shapes` (or a box of 24 triangles). Kept shapes are used by `made_shapes.gd`: the game hands it the world's shapes (`MadeShapes.use`, at the start and after each one's made), and `PlaceBuilder.build_placement` asks `for_id(feature id)` for each feature placement (the id's words, as `Workshop.worth` reads them, or else its last word: "market_tent" finds "tent"). A match is built as the shape, scaled as big as it goes inside the stand-in's footprint (`Footprint.of`: width, depth, height) and stood at its centre, so the plan doesn't change; logged as `shape_used`. Only at build time: a place already built keeps its stand-ins. A shape fills its stand-in's width or depth and may be up to 3 times its height (`TALLER`), so a tower stood in for by a hut is a tower.

**Stand-ins for things the kit has nothing for** (`scripts/spec/stand_ins.gd`, M9): after a narration's judged, `NarrationService` calls `StandIns.add(spec, substitutions)`. In a place's spec, each substitution built as "nothing" that `Workshop.worth` passes (at most 3) becomes a feature with no relations: the hut for a building-sized thing (`BUILDING_WORDS`, or ending "house" or "hall"), the well for a structure (`STRUCTURE_WORDS`), a crate for anything else. The substitution's `used` becomes that piece, with `stand_in: true`, so the workshop still queues it, and the layout places it like any feature. The nearest piece in meaning is never the stand-in (decided 5 Dec). Journeys get none yet.

**Letting go on quit:** `game.gd`'s `_exit_tree` calls `Models.let_go_all()`, which unloads every model in `ours` with `Card.unload_now` (a blocking `HTTPClient` request, at most 2 s each: there are no more frames to wait on). Another program's models are left alone.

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
  {"feature": "fork", "side": "left", "scenery": ["woods"], "passing": []},
  {"feature": "hill_crest", "side": "either", "scenery": ["hills"], "passing": ["shrine"]}
]}
```

- **`meant`** comes first (M8): the narration as the player meant it, misheard or mistyped words put right ("a small time": "a small village"). The checks and repairs read it instead of the narration (`NarrationService.meant()`), unless fewer than half the narration's words are still in it (a rewrite, not a correction); the list above the box shows it when it differs.
- **`ends`** comes next: where the narration leaves the traveller. Saying that before choosing `kind` gets arrivals right much more often. It's also kept as the world's `where` (`NarrationService.state_after()`), and the next narration's message says it ("The traveller is: just over a stone bridge."), so a narration that starts with what's just happened ("after we crossed the bridge, ...") can be told from one that's still to happen. Prompt rule 13 says so: already there, don't build it again; otherwise it's the first thing on the way. The coverage check agrees: a thing named in `where` isn't missing (`judge(narration, raw, where)`). Going back sets it to "on the way back to" the place.
- **A segment's `side`** (M8): `left`, `right` or `either`, for a bend, a fork or a turn. The model gives it, and `SpecRepair` puts it right from the words (`FallbackSpec.ways_named()`: "forked left", "we turned right at the crossroads", "the right-hand fork", "the road forked, and we took the left"; "on the left" is where something stands, not a way to go).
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

`scripts/build/house.gd` builds a **house** recipe: its size in walls (2 m each), storeys (3 m each), wall styles (plaster, timber-framed, brick; the upper floors can differ), which front wall has the door, windows, the roof model, gable ends and a chimney. It places the kit's walls, corner posts, door, windows and roof, with the front facing +z and the origin in the middle of the footprint. The sketch scenes use these: `inn.tscn` shows the inn narration's place, built by hand (`scripts/sketch/inn_place.gd`, which the console shows too), and `catalogue_grid.tscn` builds every catalogue entry in a grid (`--view=big` or `small`).

## The look (M3)

Everything is drawn in one soft painterly look, and the time of day and weather change it.

- **Painterly materials** (`scripts/look/painterly.gd`, `shaders/`): `Painterly.paint(root)` swaps every kit material in a scene for one of three shared shaders, keeping its texture, colour and normal map (softened). The kit shares about 30 materials between 338 models, so each is converted once.
  - `painterly.gdshader`, for buildings, props and ground: light wraps round into the shadow side and falls off in a few softly blended bands; no shine and no outlines; and a faint mottling in world space (fine, and broad for wide things like the ground) like unevenly laid paint.
  - `painterly_foliage.gdshader`, for plants (by the kit's material names: Leaves, Bark, Grass, Flowers): leaves cut out and two-sided, light wrapping further round, and swaying in the wind. A tree sways as a whole, more at the top than the bottom, so the trunk stays put; its leaves flutter. The plants' vertex colours aren't paint (Quaternius uses them for something else), so they're ignored.
  - `painterly_glass.gdshader`, for windows: dark glass by day, glowing warm from inside at dusk and night.
  - The shared part is `painterly.gdshaderinc`. The weather reaches every material through global shader uniforms (`project.godot`): `wind_strength`, `wind_direction`, `wetness` (darker, with a soft sheen) and `window_glow`.
- **The atmosphere** (`scripts/look/atmosphere.gd`), a node in each scene, sets up and drives:
  - the sun (or the moon);
  - the painted sky (`shaders/painted_sky.gdshader`: gradient, broad clouds lit on the sun's side, stars);
  - the ambient light, fog and low mist;
  - the colour grade (exposure, contrast, saturation, and a lift and gain tint) and bloom;
  - rain (particles that follow the camera and fade out close up);
  - the global uniforms;
  - and the lights in the `lamps` group (lanterns, lit windows), each scaled from its own `energy` meta.
- **A look** is a flat dictionary of numbers and colours: `Atmosphere.settings(time, weather)`.
  - The time of day sets the light (`TIME_LOOKS`). The weather (`WEATHER_LOOKS`: clear, cloudy, rain, storm, fog) then greys it, darkens it, dims the sun, thickens the fog, and brings rain, wetness, wind and lightning. Clear is a blue sky with a few small clouds (`cloud_cover` 0.1, which the sky draws as none: low cover shrinks the clouds' lift, and it was still a quarter cloud at 0.14; it was 0.35, a third clouded, until M8); cloudy is grey and dry, the sun dimmed so shadows soften; a storm is darker than rain, with lightning: every 4 to 12 s the ambient light and the sky flash bright for a moment, twice (`_lightning()`).
  - `blend()` mixes any two looks, and `set_state(time, weather, seconds)` moves smoothly from the look on screen to a new one.
  - Unknown names keep the current look.
- **Two settings avoid known problems.** The ambient light is a flat colour, not taken from the sky. Fog has no aerial perspective: it would take its colour from the sky's lighting, which lags behind a quick change and left pale fog at night.
- **The console's view** (`scripts/console/console.gd`) holds the place on show (the hand-built inn until the first arrival) and an atmosphere in a SubViewport beside the console. After each narration, the view moves to the world's new time and weather over 4 seconds.
- **Sketch scenes** extend `scripts/sketch/sketch.gd`, which adds the atmosphere and paints whatever the scene builds.
  - T and W cycle the time and weather.
  - After `--` on Godot's command line: `--time=`, `--weather=`, `--shot=<png>`, or `--looks=<folder>`. The last saves all 15 looks and a sheet of them, with time of day down the rows and weather across.
  - `tools/shot.py` runs them (`--looks`, `--time=night`, `--view=small`). It opens a window for a moment, since rendering doesn't work headless, and prints Godot's errors, such as a shader that won't compile.

## Places (M4)

An arrival's `place` becomes a **plan** (plain data: where everything goes), and the plan becomes a scene. Everything random comes from `SeededRng.make(seed, "place/...")`, so the same place and seed give the same plan, byte for byte (the golden tests check it).

- **The ground** (`scripts/layout/terrain.gd`): a 140 m square patch, centred a little past the middle of the place (`CENTRE`).
  - The road runs along x, the traveller arriving from -x; it wanders a little but is level where things stand. Things in the place face +z or -z, towards the road.
  - A river crosses the road if anything in the place is a river thing or relates to the river. With a bridge, the river is narrow with steep banks at the road; without one it's wider, and the road stops at the bank.
  - Low hills rise in a ring and fall back to level at the patch's edge, where a frame of quads (`Beyond`) carries on to the horizon.
  - The camera stands on the road 24 m before the place, at eye height (1.9 m).
- **Footprints** (`scripts/layout/footprint.gd`): each catalogue entry (and variant) is built once and measured: its size, where its middle is, its height, and for houses the wall size and whether it has a chimney. Saved in `assets/footprints.json` (from M5), so laying out doesn't load models; anything missing from it is measured then; `DEFAULTS` by kind if nothing can be measured.
- **The layout** (`scripts/layout/layout.gd`), `Layout.plan(place, catalogue, seed)`:
  - Features go in dependency order (a thing after whatever it relates to). For each, 72 candidate spots are tried, from its relations (`faces`, `beside`, `near`, `on`, `behind`, `across`, `along`) or at random, snapped to 0.25 m and 5°. A building "on" a ground item (a chapel "on the green") is read as facing it.
  - A spot must fit: no overlap with what's placed (rotated rectangles, with a margin), clear of the road and the river. The best scores most: 10 for each relation met, 2 if it's seen from the camera, minus a little for distance from the middle, and minus 6 if it hides something already placed from the camera.
  - River things go by the river, whether the spec lists them as features or props: one bridge where the road crosses, a jetty at the bank, boats moored along the jetty.
  - Props follow their `near`. Lanterns near a house hang on its front wall.
  - Scatter fills in by place type (trees, bushes, flowers and rocks in numbers set by the place type: a clearing is ringed with trees, mostly pines), keeping the view to every feature clear.
  - The plan: `{type, seed, terrain, camera, placements: [{id, asset, variant, at, turn, from, mount?, chimney?}], problems}`. A feature that can't be placed is a problem with a reason, not a crash.
- **Building it** (`scripts/build/place_builder.gd`): `PlaceBuilder.lay_out_and_build(place, catalogue, seed)` lays out, builds and paints, and logs the plan and timings to the run log (a `place` event). `build(plan)` makes the ground (grass in mottled shades, muddy towards the river), the frame beyond, the road, the water (`shaders/water.gdshader`) and every placement: lanterns lit and in the `lamps` group, chimney smoke on houses that have one.
- **Variety:** catalogue entries can list several recipes (the inn, the stable, cottages, the hut, the mill), and the seed picks one, as it picks trees' variants. House recipes can have round or flat-topped windows, shutters and a choice of door.
- **The camera** (`scripts/look/camera_rig.gd`): stands where the plan says and turns slowly from side to side on the spot, once every 48 s.
- **Where it's seen:** the console builds each arrival in its view, which takes most of the window (Tab hides the console; the Seed box lays the place on show out again; the spec's JSON shows only when ticked; `--narrate="..."` narrates at start, for screenshots), and `scenes/sketch/place.tscn` shows one place: `--fixture=<name>`, `--seed=`, `--narrate="..."` (live), N for the next fixture, S for a new seed.

## Journeys and the reveal (M5, M7)

The game (`scenes/game.tscn`, `scripts/game/game.gd`) is the main scene: the traveller rides a carriage along a road (or a boat, or a train), and types what happens next.

**What happens to a narration**, end to end (each step is in the run log and the F1 trail):
1. Said (heard by whisper, shown in the box for 1.5 s) or typed. It goes in the list above the box at once. If the storyteller's busy with another, it waits its turn: one at a time, in order.
2. The storyteller (the local LLM) is asked for a spec; the code checks the reply (schema, rules, does the world match the words), mends what's mechanical, and asks once more if there are problems; if the model fails, the spec is built from the narration's keywords.
3. The world's time, weather and where the traveller is follow the spec. If it names somewhere been before, it's a way back there.
4. Then, by what's going on: **road** is queued after what's already built, and ridden in order (before a place that isn't in the road yet; after one that is, once it's been looked round). **A place** is laid out and built out of sight, then put in the road behind something that hides it, and rises as it comes into view; the traveller hurries along unnarrated road to it. **A second place**, said before the first is reached, is held with everything said after it (and their time and weather) until the first has been looked round, then done in order.

- **The road ahead** (`scripts/journey/route.gd`) is data, a chain of pieces. Each is one of the spec's segments, or filler when nothing's been said: a straight (70 m), a bend (80 m, 32 to 50°), a fork (110 m, 24 to 32°), a turn (110 m, 50 to 60°), a hill crest (110 m, rising 5 to 7 m), uphill or downhill (110 m, 8 to 12 m), a valley (140 m, dipping 8 to 11 m), a tunnel, a crossroads, a bridge over a stream (whenever a bridge is passed), or a fog bank. By road open water is ridden as a straight; by water and rail a fork or a turn is a bend that way; by rail a valley is a viaduct and a climb is gentler (4 to 6 m); on the water there's no up or down.
  - **The level** (M8): the way's height above the land, carried from piece to piece (`levels`, `end_level`). Uphill and downhill change it and it stays (at most 16 m either way by road, 8 m by rail); a valley dips and comes back up; filler halves it each piece, back to 0. Hill crests and the like rise on top of it. Away from the way the ground slopes back to the land's level (`Route.level_away()`): up high the way runs along a ridge, down low between a valley's sides, and the ground's edges meet the distance at the land's level. Streams and rivers beside the way are at the way's level, less the usual drop (`Scenery._water_level()`). Anything that must be at the land's level starts there: the journey adds a levelling piece (`Route.needs_level()`, `Route.levelling()`) before going onto the water or changing the way of travelling, and the piece that hides a place ends at 0, so places, landings and halts are always on the land.
  - Each piece carries on from the last one's end and heading. Bends never take the road more than 50° from the way it set out, so it can't loop back; one the narration gives a side goes that way, up to 85° (`SAID_HEADING`), or the other way if that's as far as it can go.
  - **Forks and turns** (M8) are junctions, 24 m along (`JUNCTION`): the way runs straight to there, then curves evenly to the end. The ways not taken are straight roads from the junction (`branches`: points as `[s, lat, x, z]`, to the ground's edge or the piece's end): at a fork, 40° off to the other side; at a turn, straight on; turning at a crossroads (a crossroads with a side), straight on and the lane to the other side. A turn can't be tight: the ground is a strip 70 m either side of the way, and curving tighter than that folds it, so a turn's radius is about 80 m. With the road it left running on straight ahead, it still reads as turning off.
  - Along a piece, `s` is the distance from its start and `lat` the distance to the side. `Route.spot()` and `Route.height()` turn them into the ground: the road's own height, the scenery's hills and bumps away from it (level again at each end, so pieces meet), a stream's channel, and a river alongside ("river_bank" scenery). The river carries on from piece to piece, coming in on its first and running out on the one after its last.
- **The scenery** (`scripts/journey/scenery.gd`): `plan(piece)` lists what stands along it, as data, by scenery: woods, meadow, fields (with hedges along the road), hills, moor, river bank, a village's edge (a cottage or two). Things passed stand by the road halfway along, facing it, and a bridge carries the road over its stream. The ways not taken at a fork or turn are lanes like a crossing's (`_branch_road()`), and nothing stands on them (`_on_branch()`). A hiding bend has woods thick on its inside. Nothing stands on the road or in the water; trees keep 4 m apart (checked against neighbours in an 8 m grid). `build_ground()` makes the ground, road and water meshes; `build_item()` makes one thing.
  - **The painted ground** (`shaders/painterly_ground.gdshader`, `PlaceBuilder.ground_material()`, used by places too): the mesh's colour is the base; CUSTOM0 says how much of each kind of ground each vertex is (moor, fields, woods, sand; the rest is grass: `Scenery.ground_kinds()`, `PlaceBuilder.GROUND_KINDS`), and CUSTOM1 how far it is from the road's middle and whether there's a road. The patterns are worked out from world position, with fine detail fading by distance (helper functions can't read `CAMERA_POSITION_WORLD`, so `fragment()` passes the distance in). Beside a road, the grass is worn into a patchy verge for a few metres. Mud only where the ground's dug below the land round it (`Route.level_away`), not just low.
  - **The road** (`shaders/painterly_road.gdshader`, `PlaceBuilder.road_material()`): UV.x runs across, -1 to 1; ruts (shiny with `wetness`), a grassy middle strip, round stones, and ragged edges discarded by noise. Road meshes are drawn 1.2 times their width (`Scenery.ROAD_RAGGED`) so the ragged edge averages out near the real one. No shadows.
  - **The carpet** (`scripts/journey/ground_cover.gd`): tufts, wisps, clover, flowers, pebbles, ferns and mushrooms within 24 m of the way, per scenery (`CARPET`, per 100 m²), clumped by noise, seeded by the piece. One MultiMesh per model, no shadows, faded out by 80 m. `prepare()` loads and paints the models on the main thread (`Journey.begin()`); `build()` runs in the worker thread.
- **The journey** (`scripts/journey/journey.gd`), a node with the camera:
  - Builds road at least 100 m ahead of the traveller (`AHEAD`; a piece is added whole once there's less) and frees it 80 m behind. The building is queued and done a few things a frame (6 ms a frame at most).
  - Moves the camera along the road's middle at 10 m/s, at eye height on the seat (2.4 m), with a slight bob, looking 16 m ahead. Once a place is built and waiting, the traveller hurries (`HURRY`, 1.7 times as fast) along road nobody narrated, easing back to 10 m/s 45 m before it comes into view (`hurrying()`); narrated road is never hurried. Stopping there brakes at 2 m/s² (`BRAKE`). From the model's answer to arriving went from 31 s to 22 s (M8).
  - `travel(segments)` queues narrated road. `arrive(place)` lays the place out and builds its ground on a worker thread, then builds each thing hidden, a few a frame. When it's ready, and any road already narrated has been ridden, the road gets a hiding piece (`Route.concealing()`: a bend in woods or a hill crest, or a fog bank in fog), then the place, turned to face the way the road comes in, then road beyond it.
  - Just after the place comes into view, it rises: features nearest the traveller first, 0.3 s apart, each over 1.8 s; scatter alongside; chimneys smoke when their house is up. The carriage slows to stop where the plan says the traveller stands, and the camera looks slowly round. `depart()` (or the next journey) carries on past it.
  - A ring of level grass just below the ground, round the traveller out to the horizon, fills the gaps beyond the road's ground (a ring, so it doesn't cover river channels nearby).
  - The run log gets every piece of road (and whether it was narrated), the place laid out, built (and whether it waits for narrated road), put in the road (how far until it's in view), the reveal and the arrival.
- **Speed:** footprints are saved in `assets/footprints.json`, so laying out a place doesn't load models (`Footprint.of` measures only what's missing; a golden test keeps the file up to date). `scripts/journey/kit_loader.gd` starts loading every kit model in the background when the game starts.
- **The game's screen:** the view fills the window; at the foot, a status line and the narration box (Enter to narrate), and the place's twist once you've arrived. F1 shows the trail: every step and decision, in plain words (below). If Ollama doesn't answer, the game says so and uses the fake AI. After `--` on the command line: `--fake`, `--seed=`, `--say="first||second"` (narrations in turn), `--shots=<folder> --every= --until=` (`tools/shot.py res://scenes/game.tscn --shots` runs it).
- **Undeclared substitutions** (`coverage.gd`): besides features named for things the kit hasn't got, a thing named with "a" or "an" in the narration, none of whose words the catalogue knows (or are scenery, a place, the time, the weather, a person or part of a building), is logged as built from nothing ("a ruined tower", "a hovercraft"). That catches them on journeys, which have no feature names.

## Canon and going back (M6)

- **The world file** (`scripts/world/world_store.gd`), `user://world.json` by default, plain JSON: the world's seed; the time of day, weather and way of travelling; `places`, each `{id, type, narration, spec (its place, as built), twist, seed, embedding}`; `visits`, each arrival in order with the road narrated on the way (`route`, as the spec's segments); and `road`, what's been narrated since the last arrival. It's saved at every change. A place is rebuilt from its spec and seed: layout is seeded, so it's the same plan, tested after a save and load. `next_seed()` gives each new place a seed of its own (`SeededRng.seed_for(world seed, "place/<n>")`). `route_back(id)` is the road since the traveller was last there, reversed, at most eight segments (the four nearest each end).
- **Going back** (`scripts/world/recall.gd`): `find(narration, store, backend, catalogue, here)` returns the place a narration goes back to, or nothing. It must say it's a return (`RETURN_WORDS`, `RETURN_PHRASES`), and name something the place has: a word of its type, its features' ids or their assets' catalogue words, not "road" or "path". Of the places that pass (never the one the traveller's at), the nearest by cosine between the narration's embedding (as a query) and the place's description's (as a document: its type, its features, the narration that made it) wins. A place with no embedding yet, or one from another model (the fake AI's are 256 long), is embedded then.
- **In the game** (`game.gd`): the world opens at start (`--new` starts a new one, `--world=<file>` picks the file; `--say` and `--shots` runs keep theirs in memory unless given one), and the time and weather carry on. A narration is checked for a return before anything else; if it is one, the road narrated now (if it's more than a plain stretch) and the way back are queued, and the place is arrived at with its own spec and seed, whatever the model made of the narration. Otherwise an arrival gets `next_seed()`. On arriving, a new place is saved and embedded, and either way the visit's recorded.

### Ways of travelling (M7)

- **Every piece has a mode** (`route.gd`): `road`, `river`, `rail` or `sea`, from the spec's `travel.mode` (each segment carries it; filler carries on the last piece's). `AS[mode]` maps the spec's features onto the mode's own (`FEATURES[mode]`): by rail a hill crest is a cutting (a bend between steep sides, so it hides), a bridge a viaduct, a tunnel a tunnel; by river a hill crest or tunnel is a bend and a bridge is passed under; at sea everything is a straight, a gentle bend or a fog bank. Bends turn by mode (`BENDS`: a train 12 to 22°).
- **The eye** above the middle is per mode (`EYE`: 2.4 m on the carriage, 0.95 in a river boat, 1.2 at sea, 2.3 in the train) and each piece carries it at every point (`eyes`), which the journey's path follows. `HALF[mode]` is how far either side of the middle is the way itself (a river's banks are 6.5 m out).
- **The ground by mode** (`Route.height`): the river's channel along the middle; the sea bed (4.5 m down) with islands (`islands`: wooded mounds, and an islet for each thing passed); a cutting's sides; a tunnel's hill, with the ground cut down to the track along its middle; a viaduct's valley (rising again at the ground's edges). `water_at(piece, s)` says how much of the way is water at s.
- **Changes of mode** happen at the start of the new mode's first piece: land to water (`change: "embark"`: the water opens over 4 to 16 m, a jetty at the edge), water to land (`"ashore"`: it closes), and to or from the railway (`platform`: a platform beside the track). The eye eases from the old mode's to the new.
- **What's built** (`scenery.gd`): by mode, a dirt road, or the track (ballast, sleepers, rails); the river's channel water or the sea's out to the edges; a tunnel's bore (a half-cylinder of dark stone), the hill's top over it and stone portals; a viaduct's deck, parapets and piers; platforms; jetties. The ground's columns are 1 m apart within 14 m of the middle (banks, cuttings) and 4 m beyond. Nothing stands in the water, on the way, on the tunnel's hill above its bore or in a viaduct's way.
- **Hiding a place** (`Route.concealing(last, weather, seed, index, mode)`): by road a bend in woods or a hill crest, by river a bend (woods thick on its inside), by rail a tunnel or a cutting, at sea or in fog a fog bank. A fog bank brings its own fog (`Journey.fog_amount()`, thickest in its middle, which the game adds to the atmosphere's: `Atmosphere.extra_fog`). The place rises when it comes into view: over the crest, round the bend, 6 m before the tunnel's far mouth, or 25 m into a fog bank (still thick, so it shows as a silhouette).
- **Arriving by water or rail**, `Route.arrival()` adds a landing (the water ends at the place's edge, by a jetty) or a halt (a platform, where the track ends) after the hiding piece. The traveller goes on into the place along its road, on foot, to stop where they would by road. An arrival's mode is the narration's ("the train pulled in": `FallbackSpec.mode_named()`), or the way's as it is.
- **The vehicle** (`scripts/journey/vehicles.gd`) follows the mode under the traveller: nothing by road, the rowing boat by water (only while it's on the water), and by rail a carriage's inside made of boxes, round a seat by the right-hand window, with wide windows down both sides and across the front. On the train the camera looks 28° out of the window, until there's a place to look at. At sea the distant ground is sea: a second horizon ring, at the water's level.
- **Building off the main thread:** each piece's ground and the plan of what stands on it are made on a worker thread (a tunnel's or viaduct's stonework takes about 100 ms), then its things are built a few a frame. The journey waits for its threads before it's freed.

## Voice narration (M8)

- **Push to talk** (`scripts/voice/push_to_talk.gd`): `handle(event, now)` turns input into `"start"`, `"send"`, `"drop"` or nothing. Alt (either) or `JOY_BUTTON_Y` (Y, or Triangle) held starts; letting go sends, unless it was held under `SHORTEST_MS` (300) or another key went down meanwhile (Alt+Tab, Alt+F4). Alt pressed with Ctrl, Shift or Meta (AltGr is Ctrl+Alt on Windows) isn't talking. The game calls `reset()` when the window loses focus.
- **The microphone** (`scripts/voice/recorder.gd`): read directly, with `AudioServer.get_input_frames()` (Godot 4.5 on), emptied every frame while listening; the input device is active only between `start()` and `stop()`. Not `AudioStreamMicrophone` into a bus with an `AudioEffectCapture`: that came out chopped, padded with blocks of silence wherever the stream ran dry, about three times too long, and whisper heard nothing in it. Each recording's loudest moment (`peak()`) is logged; one with nothing in it isn't sent, and the last recording's kept in `user://last_heard.wav`. `stop()` returns a WAV file's bytes, 16 kHz mono 16-bit (`to_mono()` averages the frames each sample covers; `wav()` writes the header). Needs `audio/driver/enable_input` (on in `project.godot`). At most 60 s.
- **Speech to text** (`scripts/voice/`): `SpeechBackend` (`transcribe(wav)` → `{ok, text, error, ms}`, `warm_up()`, `clean()` drops whisper's marks for sounds that aren't words: `[BLANK_AUDIO]`, `(wind blowing)`); `WhisperBackend` POSTs the WAV to whisper.cpp's server (`/inference`, multipart, `response_format=json`, temperature 0, and a `prompt` of the setting's words, so "an inn" isn't heard as "them in"; on silence and hiss it makes no difference) at 127.0.0.1:8178. Its `warm_up()` checks `/health`; if nothing answers, it starts `whisper-server` (from `%LOCALAPPDATA%/Programs/whisper.cpp/`, with `models/ggml-large-v3-turbo-q5_0.bin`, or wherever the settings say; English only, `-l en`) with no console window, waits up to 30 s for it, and kills it when it leaves the tree. A server already running is used and left alone. `FakeSpeech` hears whatever's queued in `FakeSpeech.heard` (tests, and `--say`/`--shots` runs).
- **In the game** (`game.gd`): the speech backend warms up alongside Ollama, unless voice is off. On "start", the recorder listens, even while the storyteller's busy (not while the last recording's still being heard, or if speech isn't ready: the status says why). On "send", the recording's transcribed and put in the narration box, and narrated after `heard_seconds` (1.5) unless the box was changed meanwhile; if the storyteller's busy, it waits its turn. Every hearing is logged (`heard`: recording length, text, ms; or `dropped`).
- **Looking round** (M8): the game sets `Journey.look_input` from the first controller's right stick each frame (`look_stick()`: a dead zone of 0.2, scaled back to 0..1 beyond it). On rails, looking is the only freedom, so it's free: the stick turns the head at up to `LOOK_TURN` (140°/s) and `LOOK_TILT` (90°/s), slower nearer the middle (the rate goes as the stick's push squared), all the way round and up or down to `LOOK_MOST_PITCH` (80°), and the head stays where it's left, relative to the vehicle (so a bend in the road turns the view with it). Clicking the stick (`JOY_BUTTON_RIGHT_STICK`) calls `recentre()`, which eases it back to the way ahead. The journey's own aim is smoothed separately (`_base`), so it works the same riding, at the train's window and looking round a place. Not on the keyboard yet: its keys are the narration box's.
- **The place's slow sweep** (looking round it on arrival) stops for good at that place once the stick's been used, since it felt like the stick drifting.
- **What's happening** (`game.gd`, M8): above the box, the last four narrations (`story`, `STORY_LINES`), each with what was made of it (`StoryWords.made_of()`: "by train: a bend, a tunnel; rain", "arriving at a hamlet", "not understood", "not yet: you haven't reached the last place", and "from keywords" when the model failed) and where it's got to, refreshed four times a second. A journey's segments carry the number `Journey.travel()` returned, and each piece built from them keeps it, so `Journey.progress(n)` can say "queued" (after the road already built), "ahead" (metres to its start), "here" or "passed"; an arrival's comes from `Journey.arrival_progress()` (being built, ready, in view in so many metres, coming into view, arrived). F1's details (open at the start while the game's being tried out) list what the code mended in the model's spec as well as its problems.
  - A narration shows in the list as soon as it's sent ("with the storyteller, 3 s"), and the line above the box says what the storyteller's doing and for how long: `NarrationService` emits `stage(what, detail)` as it asks, checks, asks again (with why: "it left out the well") or falls back to keywords; the game adds looking for somewhere gone back to (`STAGES`).
  - The storyteller takes narrations one at a time, in order: one said (typed, or heard) while it's busy waits its turn (`_queue`, "waiting its turn") and is sent when the one before is done. The box stays open while it works.
  - Road narrated while a place is on its way goes before it if the place isn't in the road yet (it waits, and says so: "before the hamlet: it waits"), or after it if it is ("after the hamlet"); then, once arrived, the traveller looks round for `STAY_SECONDS` (8 s) and goes on. Another place said before the first is reached is held (`_held`), and so is everything said after it, with the time and weather each brings: after the look round they're done in order, up to and including the next place ("after the hamlet, once you've looked round"). So everything happens in the order it was said.
  - **The testing dashboard** (`scripts/dash/`, F1): a window of its own (`dashboard.gd`, a `Window` with the root's `gui_embed_subwindows` off, so it's a real OS window), open when the game starts unless the tests are running (remembered in the settings). Played, there are two ordinary windows (`window_places.gd`): the game 1920×1080 landscape, the dashboard 1080×1920 portrait on another screen if there is one, else beside the game; each placed with its title bar on screen (a window's position is its inside's top-left: at 0,0 the bar was off the top and it couldn't be moved), cut down to fit its screen, and remembered (the settings' `windows` section) when the dashboard's hidden or the game closes. Under the numbers, testing buttons (`test_controls.gd`, answered by `test_actions.gd`): a narration box and the bench's test narrations in one click, shape now (`Workshop.work_now()`, skipping the quiet and any rest), let go of the game's models, 1×/2×/4× speed (`Engine.time_scale`), copy the picked narration's whole chain as plain text (`Dashboard.picked_chain()`), a screenshot of the game (`reports/shots/play/`), open the logs. `session.gd` builds the session from every run log line (`RunLog.watchers`, through `game._on_logged`): each narration's chain (heard, sent with what state, each ask with its time, problems, repairs and why it was asked again, what it meant, what it made, the meaning lookups, the stand-ins, the substitutions and what's missing, what went on to the shape-maker, what the game did) and its milestones, timed by each line's `at_ms` (`Time.get_ticks_msec()`, added to every line for this); `Session.stages()` turns the milestones into stages (hearing, waiting, asking, checking, building, riding to it, revealing). Every 2 s it samples the frame rate (and the worst frame) and the card (`card.memory()` on a worker thread, as `nvidia-smi` takes a moment; the game's share is `Dashboard.game_share()`: its models in Ollama (`Models.game_mb()`), whisper if the game started it (1.2 GB) and Godot's own drawing (`RENDERING_INFO_VIDEO_MEM_USED`), each shown in Now). Everything is on one page (in a scroll box for short screens), top to bottom: tiles, four to a row (narrations, asked again, fell back; understanding, the storyteller's answer and said-to-arrived, median and worst; shapes made and tries passed; the card; the frame rate; whisper's hearing time and misses); **Now** (`now.gd`, read from the game four times a second, not from the log: whisper off, starting, ready, resting for a shape, LISTENING with seconds and loudness, or hearing; the storyteller idle or at which stage for how long, with what's waiting and held; the embedder's lookups; the shape-maker idle, queued and how much more quiet it needs, shaping, resting after a full card, or out of order; the journey riding, laying out, building so many of so many, in view in so many metres, revealing, arrived; the card, with a bar of the game's share, everything else and the 10 GB mark, `card_bar.gd`; the speed); the testing buttons; the narrations, newest first, each with its kind, time and flags (asked again, fell back, missing); the picked one's waterfall and its chain in words (with each shape it sent on, try by try, and the storyteller's raw reply); six small charts, three to a row (understanding and arriving per narration, the storyteller's answer per ask, every shape try, the card's memory and the frame rate over time); and the trail. Charts (`bar_chart.gd`, `line_chart.gd`, `waterfall.gd`) are drawn in `_draw`, one axis each, with a tooltip on every bar and a crosshair on lines; colours in `dash_style.gd` (the dataviz reference palette's dark steps, the stages' order checked by its validator). `tools/dash_shot.gd` renders it from a run log and saves a picture (it needs a window).
  - **The F1 trail** (`scripts/game/trail.gd`, now at the foot of the dashboard, and Shift+F1 over the game): every step and decision, in plain words, with its time, newest at the foot, scrolling (the last 400 lines). It's read from the run log as it's written (`RunLog.watchers`, called on the main thread), so the trail and the log never disagree: heard; sent; asking the storyteller, and again with why; each answer's problems and what the code mended; the spec (kind, time and weather changes, what was meant, the place's features or the journey's stretches, the twist, where it ends, what stands in for what, what's named but not built); what it was made into; queued, held, going on; road built ahead (greyed when nobody narrated it); a place laid out, built, put in the road, rising, arrived. The steps between were added to the log for it (`sent`, `queued`, `ask`, `reply`, `keywords`, `recalling`, `held`, `going_on`, `place_laid_out`, `place_built`, and the storyteller's `warm_up`).
  - An arrival's progress: being laid out; being built out of sight, so many of so many things; built, and either hurrying on to it or waiting for the road narrated before it; hidden ahead, in view in so many metres; rising into view; arrived.
- **Options** (`scripts/game/settings.gd`, `user://settings.cfg`): `[voice] narration` is `off`, `push` (the default) or `always` (offered but disabled); `[voice] server` and `model` override where whisper is. The options panel (Esc or Start) shows the choice, how to use it and whether speech is working.

## Where things are

```
project.godot
addons/gdUnit4/          # third-party: the test framework (plain git, not LFS)
assets/
  catalogue.json         # what the model can build from
  footprints.json        # every catalogue thing's size, measured from the kit (so layout needn't load models)
  kit/quaternius/        # the 3D kit (Git LFS)
  recipes/               # how to build things the kit hasn't got whole: houses and parts
scenes/game.tscn         # the game: ride, narrate, arrive (the main scene)
scenes/console.tscn      # the narration console and its 3D view, for seeing what the AI makes of a narration
scenes/sketch/           # scenes for looking at things: a place, the inn, the catalogue grid
shaders/                 # the painterly look: buildings and props, plants, glass, the sky, water
scripts/
  game/                  # the game: the screen, narrating, the world's state, the options (settings.gd), the F1 trail (trail.gd), the story list's words (story_words.gd)
  dash/                  # the testing dashboard (F1): window_places.gd (the two windows), test_controls.gd and test_actions.gd (the testing buttons), now.gd (the Now panel), card_bar.gd, session.gd (the run log made into narrations, stages, shapes, samples), dashboard.gd (the window), bar_chart.gd, line_chart.gd, waterfall.gd, dash_style.gd
  journey/               # route.gd (the way ahead, by mode), scenery.gd (what's along it), journey.gd (riding and the reveal), vehicles.gd (the boat, the train's inside), kit_loader.gd
  world/                 # world_store.gd (canon, saved), recall.gd (going back somewhere)
  voice/                 # push_to_talk.gd, recorder.gd (the microphone), speech_backend.gd, whisper_backend.gd, fake_speech.gd
  console/               # the console UI
  narration/             # NarrationService, prompts, keyword fallback
  llm/                   # LLMBackend, OllamaBackend, FakeBackend
  spec/                  # schema, schema check, rules, repair, coverage, catalogue, substitution log, kit_meaning.gd, stand_ins.gd
  bench/                 # the prompt bench (run by tools/bench.py)
  mesh/                  # obj_mesh.gd (a shape written as text into a mesh), mesh_check.gd (measures a shape, turns down broken ones), shape_maker.gd and fake_shape_maker.gd (LLaMA-Mesh, and its stand-in), workshop.gd (shapes made while it's quiet), made_shapes.gd (kept shapes in place of stand-ins): M9
  build/                 # builder.gd (a catalogue entry's 3D thing), house.gd (houses from recipes), place_builder.gd (a place from its plan)
  layout/                # terrain.gd (ground, road, river), footprint.gd (sizes), layout.gd (where everything goes)
  look/                  # painterly.gd (materials into the look), atmosphere.gd (time of day, weather), camera_rig.gd
  sketch/                # the sketch scenes' scripts, sketch.gd (what they share), inn_place.gd
  util/                  # seeded RNG, run log, vectors
data/
  canned/                # fixtures: narration → spec, replayed by FakeBackend
  test_narrations.json   # the bench's narrations and what each should contain
tests/                   # unit/, data/ (data/voice/: a recording for the live speech test; data/shapes/: LLaMA-Mesh shapes judged by eye; data/meaning_words.json: words and what they should match), golden/ (saved plans), llm/ (opt-in): see tests.md
tools/                   # run_tests.py, bench.py, bench_history.py, mesh_try.py, score_shapes.gd, meaning_try.py, shot.py, lfs_size.py, file_asset_requests.py, import.bat, play.bat
docs/                    # the devlog, published by GitHub Pages; media/ for its pictures
.github/                 # tests workflow, Dependabot
logs/, reports/          # run logs, test and bench reports (not in git)
```

## Decisions made

| Decision | Choice | Why |
|---|---|---|
| Setting (5 Dec) | Rustic pastoral with a light early-railway edge | Fits the painterly look, keeps carriage, river, train and boat all plausible, and steers players away from asking for hovercraft. |
| Asset kit (5 Dec) | Quaternius, free tiers to start | Made to be seen at eye level (you could walk through it and look up at the clocktower), which suits the reveal, later walking and interiors, and sitting inside a train. Modular walls and roofs suit building things from parts. Kenney reads as top-down/isometric. It must be CC0 (or similar) because the repo is public: Synty and most paid marketplace packs can't be redistributed. Pro ($9.99, also CC0) only if pieces we need are missing. |
| LLM | `llama3.1:8b` through Ollama | Already installed; fast enough (median about 2.7 s a narration). NobodyWho (llama.cpp inside Godot) later. |
| Spec format | JSON, enforced by Ollama's `format` (a JSON schema) | Constrains the model to real asset ids and known values; easy to check and log. |
| Embeddings | `embeddinggemma` through Ollama (KTBT found `nomic-embed-text` didn't work well) | Matching by meaning: finding places you've been (M6) and NPC memory later. Substitutions turned out not to need them: catalogue words catch those. |
| Save format | JSON world file (places, journeys, seeds) | Human-readable, diffable, matches "log everything". |
| Ways of travelling (5 Dec) | One chain of pieces for every mode, each piece carrying its mode; changes of mode at the water's edge or a platform; built from the kit and plain boxes | The journey, the reveal and canon work the same whatever the way, so river, rail and sea needed only pieces of their own. No new packs (the kit-gaps decision): the boat and the train's inside are stand-ins until the Gate says they matter. No prompt change: the spec already had modes. |
| Canon (5 Dec) | Save each place's spec and seed, and only the narrated road; recognise a return in code (return words, a thing the place has, then embeddings) | The layout is seeded, so spec and seed rebuild a place exactly at a few kilobytes. Code before the model: no prompt or schema change, so the bench is untouched, and a return is found the same way whatever kind the model makes the narration. |
| Big files | Git LFS, watched by `tools/lfs_size.py` | Models and textures stay out of git's history; 10 GB free per account. |
| Layout (5 Dec) | Score candidate spots against the relations, seeded | Simple and repeatable; the model's relations are few and loose, so trying 72 spots and keeping the best is enough for small places. Sightlines from the camera are scored, so nothing important hides behind the inn. |
| The reveal (5 Dec) | Build the place first, then put a hiding piece of road in front of it; things rise out of the ground | Nothing can pop in while it's being built, and a slow model only lengthens the ride. Rising nearest first makes the reveal something to watch, not a cut. |
| The look (5 Dec) | Shared shaders swapped in at runtime, and Godot's own environment for haze, grade and bloom | No outlines and no screen-space paint filter: soft banded light, mottled colour and coloured fog are enough to make the kit look painted, and cost little. A filter can still be added if the Gate says it looks too plain. |
