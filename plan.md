# Plan: When All Is Said and Done (WAISAD)

This plan turns [concept.md](concept.md) into work. It covers the **first proof of concept** in detail and sketches what comes after. The PoC asks one question:

> Does going round the corner into a place you just described give you a little thrill?

Everything in the PoC serves that question. If the answer is no, stop and find out why before building more (see [Gate](#gate-is-the-reveal-any-good)).

---

## Scope of the proof of concept

**In**
- Typed narration → LLM → structured spec → validation → layout → kit assembly → reveal.
- Places shown with a slow turn on the spot (no player controller).
- Journeys on rails, starting with **road by carriage**; then river, train, boat.
- Four kinds of place from one kit: **inn, river crossing, hamlet, forest clearing**.
- Weather: clear, rain, fog. Time of day: day, dusk, night.
- Generation hidden behind corners, hill crests and fog.
- Canon: places and journeys persist and can be revisited.
- Substitution log for assets that don't exist.
- Fake AI mode and seeded randomness, so everything runs and tests without a GPU.

**Out (for now)**
People and agents, walking, interiors, wilderness, events, time skips, voice, map/storybook, generated assets.

---

## Decisions to make early

Spec format and embeddings are needed for M0. The setting shapes the prompt, so settle it during M1. The asset kit is needed by M2.

| Decision | Recommendation | Why |
|---|---|---|
| Setting | **Decided (5 Dec):** rustic pastoral with a light early-railway edge | Fits the painterly look, keeps carriage/river/train/boat all plausible, and steers players away from asking for hovercraft. |
| Asset kit | **Decided (5 Dec): Quaternius**, starting with the free tier of the [Medieval Village MegaKit](https://quaternius.com/packs/medievalvillagemegakit.html) and their matching nature packs | Made to be seen at eye level (you could walk through it and look up at the clocktower), which suits the reveal, later walking and interiors, and sitting inside a train; modular walls and roofs suit build-from-parts. Kenney reads as top-down/isometric. Must be CC0 (or similar) because the repo is public: Synty and most paid marketplace packs can't be redistributed. Free tier is enough to learn on; Pro ($9.99, also CC0) only if the test shows key pieces missing. |
| Spec format | JSON, enforced by Ollama's `format` (JSON schema) | Constrains the LLM to real asset IDs and known enums; easy to validate and log. |
| Save format | JSON world file (places, journeys, seeds) | Human-readable, diffable, matches "log everything". |
| Embeddings | `embeddinggemma` via Ollama (`/api/embed`); KTBT tried `nomic-embed-text` first and it didn't work well. Model name is a setting, and cached vectors record which model made them behind the same `LLMBackend` interface; FakeBackend returns deterministic hash-based vectors | Used for matching by meaning: asset substitution and finding places in canon in the PoC, NPC memory later. |

Record the choices in the README once made.

---

## Architecture

```
 Narration (typed)
      │
      ▼
 ┌──────────────┐   catalogue + schema   ┌───────────────┐
 │ NarrationSvc │ ─────────────────────▶ │  LLM backend  │  Ollama | Fake (canned)
 └──────────────┘ ◀── raw JSON spec ──── └───────────────┘
      │
      ▼
 ┌──────────────┐  rejects / repairs / substitutes → SubstitutionLog
 │  Validator   │
 └──────────────┘
      │ valid Spec
      ▼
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

Key rule: **the LLM never gives coordinates.** It says what is there and how things relate; layout code decides where.

### Proposed project layout

```
project.godot
addons/                  # third-party: gdUnit4 (tests)
assets/
  kit/                   # the one CC0 kit, imported
  catalogue.json         # asset IDs, tags, footprint, snap points
  shaders/               # painterly material + post-process
scenes/
  main.tscn
  place_view.tscn        # slow-turn camera rig
  journey_view.tscn      # on-rails camera + streamed path
scripts/
  narration/             # NarrationService, prompt building
  llm/                   # LLMBackend (interface), OllamaBackend, FakeBackend
  spec/                  # Spec schema, Validator, SubstitutionLog
  layout/                # terrain, path, plots, constraint scoring, scatter
  build/                 # kit assembly, build-up animation
  journey/               # rail path, streaming, concealment points
  world/                 # WorldStore, save/load
  atmosphere/            # weather, time of day
  util/                  # seeded RNG, logging
data/
  canned/                # fake-AI narration → spec fixtures
tests/
  unit/
  golden/                # (from M4)
  data/
  llm/                   # opt-in, needs local Ollama
tools/                   # run_tests.py, import.bat, requirements.txt, file_asset_requests
.vscode/                 # tasks (import, tests, play) and F5 launch; settings.json is this PC's own
docs/                    # devlog, published by GitHub Pages
  media/                 # devlog screenshots and clips (not LFS)
.github/workflows/tests.yml
.github/dependabot.yml
logs/                    # run logs (gitignored)
```

---

## Spec (first draft)

Two spec types, matching "arrive, travel, let time pass". Time passing is out of the PoC except as weather/time-of-day changes.

```json
{
  "kind": "arrive",
  "time_of_day": { "from": "dusk", "to": "night" },
  "weather": { "from": "clear", "to": "rain" },
  "journey_end": { "mode": "road" },
  "place": {
    "type": "inn",
    "features": [
      { "id": "inn_main", "asset": "building_inn", "relations": [{ "rel": "faces", "target": "road" }] },
      { "id": "stables", "asset": "building_stable", "relations": [{ "rel": "beside", "target": "inn_main" }], "implied": true },
      { "id": "yard", "asset": "ground_yard", "relations": [{ "rel": "between", "targets": ["inn_main", "stables"] }], "implied": true }
    ],
    "props": [
      { "asset": "lantern", "count": 3, "near": "inn_main", "lit": true },
      { "asset": "window_glow", "on": "inn_main" }
    ],
    "people_hints": [
      { "role": "innkeeper", "traits": ["jolly", "old"] },
      { "role": "cook", "relation": "innkeeper's wife" },
      { "role": "traveller", "count": 3, "traits": ["keep to themselves"] }
    ]
  },
  "twist": "One traveller keeps glancing at the door, as if expecting someone.",
  "substitutions": [],
  "narration_echo": ["night approached", "carriage", "inn", "rain", "innkeeper", "wife cooked", "travellers"]
}
```

```json
{
  "kind": "travel",
  "mode": "road",
  "segments": [
    { "feature": "bend", "scenery": ["woods"] },
    { "feature": "hill_crest", "scenery": ["meadow"], "events": [{ "asset": "shrine" }] }
  ],
  "weather": { "to": "fog" }
}
```

Notes:
- `people_hints` are stored but not built in the PoC; they're canon for later.
- `narration_echo` lists the player's details so a check can confirm each one is visibly present ("reflect the player's words back").
- Exactly one `implied: true` feature and one `twist` per arrival, per "Making it land".
- `asset` values are enums generated from `catalogue.json`, so the LLM can't invent IDs.

---

## Milestones

Each milestone ends with something you can run and a "done when" check.

### M0 — Skeleton with a live LLM ✅ (4 Dec 2026)
- Godot 4.7 project, folder layout above, gdUnit4 test runner (as KTBT).
- Local test runner and GitHub Actions workflow (see [Development and testing](#development-and-testing)).
- Assets imported automatically before every test run and play (`tools/import.bat`, VS Code tasks, F5), as KTBT.
- gdtoolkit pinned in `tools/requirements.txt`, kept current by Dependabot.
- Seeded RNG utility; structured logger writing JSON lines to `logs/`.
- `LLMBackend` interface with two backends from day one:
  - `OllamaBackend`: HTTP to local Ollama, `llama3.1:8b` for specs, `embeddinggemma` for embeddings, schema-constrained `format`.
  - `FakeBackend`: canned specs from `data/canned/` and hash-based embeddings, for tests and offline play.
- **Stub catalogue** of ~15 made-up asset IDs (inn, stable, cottage, bridge, lantern, cart, shrine, well, trees…) so the LLM has something to choose from before the real kit exists.
- First prompt: role, stub catalogue, rules (one implied detail, one twist, no coordinates), the spec schema.
- **Narration console:** a bare Godot scene with a text box. Type narration, see the raw LLM output, the parsed spec and the time it took. No 3D yet.
- **Done when:** the inn narration from the concept, typed into the console, comes back as a schema-valid spec; latency is logged; tests pass locally with `FakeBackend`, and the same tests pass on GitHub after a push.
- **Result:** the inn narration gives a schema-valid arrival in about 3 s once the model's loaded (about 13 s for the first load). Embeddings pick the right asset for "tent", "tavern" and "lamp"; "hovercraft" comes out as the carriage.
- **Learned:**
  - The model writes a reply's keys in the order the schema gives them. (We first thought Ollama sorted them: in M1 it turned out Godot's `JSON.stringify` sorts keys unless told not to, so the schema and example we sent were alphabetical.) With one shape for both kinds, the inn came back as a *journey* with no place. The schema is now two shapes (`anyOf`), one per kind, so `kind` is chosen first and the rest must fit it.
  - The model filled `substitutions` with things that *were* in the catalogue, and with people, until the rule said they're usually empty.
  - An example in the rules ("a carriage at an inn means a stable and a yard") gave the inn test its answer. With it swapped out, the model forgot the implied detail and set out a sparse place. That's the first job for M1's prompt tuning.

### M1 — Spec, validation, substitution ✅ (5 Dec 2026)
- **Schema** generated from the catalogue: two shapes, one per kind (`anyOf`), with properties in the order the model should think in. Each starts with `ends` (where the narration leaves the traveller), then `kind`, time, weather, the echo, then the place or the journey, then substitutions. A journey's segments must say what they pass (`passing`, which can be empty).
- **Checks** after the schema: the rules (one implied feature, a twist, relations that point at real things) and **coverage** (`scripts/spec/coverage.gd`), which uses each catalogue asset's `words` (what players call it):
  - *missing*: a thing the player named that isn't built (a bridge segment counts as a bridge; the vehicle you travel in isn't expected on the way);
  - *mismatched*: a feature named for one asset but built from another, a person built as a feature (people go in `people_hints`), or a part of a building (porch, kitchen, stairs: the kit's buildings come whole);
  - *detected substitutions*: a feature named for something the kit hasn't got ("station" built from the stable), logged as if the model had declared it. Declared ones that aren't (asking for an inn and getting the inn) are dropped. Landmark words (river, road) are never substitutions.
- **Repairs** before the checks (`scripts/spec/spec_repair.gd`), so a retry isn't spent on them: features that are people or parts of a building are taken out, and if no feature is marked implied, the first one the narration doesn't name is.
- **Retry once** with every problem sent back to the model, keeping the better of the two replies; if neither fits the schema, a **keyword fallback spec** (`scripts/narration/fallback_spec.gd`), so the world never stalls.
- **Substitution log:** `logs/substitutions.jsonl`, every substitution with its narration. `tools/file_asset_requests.py` groups it into `asset-wanted` issues (dry run by default; `--apply` files them). It skips words the kit already has and landmarks, and only files things asked for at least twice (`--min`).
- **Bench** (`tools/bench.py`): 14 test narrations in `data/test_narrations.json` (the four place types, journeys by road and river, weather and time changes, a hovercraft, a station, a contradiction, almost nothing), each through the live model with seeds 1, 2, 3, scored against what it should contain. Reports in `reports/bench/`.
- **Fixtures:** the console's **Save as fixture**, and six real replies from the bench, in `data/canned/`.
- **Result** (bench `m1-repair`, `llama3.1:8b`, 42 runs): every reply schema-valid with no fallbacks; **90%** of expectations met (84% before tuning; 88 to 91% between runs); median **2.7 s**, worst **8.1 s** with retries (worst was 10.2 s); 15 of 42 retried (28 before). Implied detail 24/25, twist 25/25, weather 9/9, travel mode 9/9; the station is always caught, though it's now usually logged as "platform".
- **Learned:**
  - Godot's `JSON.stringify` sorts keys unless its third argument is `false`. The model writes keys in the order it's given them, so the sorted schema had it set out buildings before choosing the kind of place. Fixed: implied details went from 0 of 2 to nearly every time.
  - **A "where does it end" field before `kind`** helped more than any rule: the model answers "at a jetty", then picks `arrive`. Crossing a river and coming ashore at a jetty went from a journey to an arrival.
  - **A worked journey example** made the model fill in what a journey passes; a rule alone didn't.
  - **Examples leak answers.** Twice a prompt example paraphrased a test narration (a bridge beside a mill; a tent). The examples now use only things no test asks for (a chapel, a pond, a cider press). And a prompt example's own substitution gets copied: an "awning" in the hamlet example turned up as awnings at inns., so the bench measures the model, not the prompt.
  - Substitutions are found from catalogue words, not embeddings: the model picks the nearest asset itself, and the words catch it when it doesn't own up. Embeddings are kept for M6 (places you've been) and NPC memory.
- **Carried forward:**
  1. **Undeclared substitutions on journeys and in vehicles** ("asked", 5 of 12): a ruined tower passed on the river is echoed but never declared, and a hovercraft (rightly not built at a jetty) isn't logged. Coverage only sees feature ids. **Recommendation:** in M5 (journeys), check the echo too: an echoed phrase whose words the catalogue doesn't know becomes a detected substitution, if it doesn't make too much noise.
  2. **"The road ran down to the river, where a stone bridge crossed beside a mill"** still comes back as a journey past a bridge and a mill (0 of 3). It's a fair reading. **Recommendation:** leave it to the player: M5's reveal will show a journey, and the next line can stop there.
  3. **Time:** "as night approached" sometimes stays at dusk (1 of 3).
  4. People and parts of buildings in features are now mended without a retry; the inn's arrival is about 5 s when it still retries for something else.
  5. **Setting decided (5 Dec): rustic pastoral with a light early-railway edge.** The prompt still only says "a storybook game": first job of M2 is to say the setting in one line at the top of the prompt and bench it, then choose the kit to fit.

### M2 — Kit and catalogue
- Say the setting (rustic pastoral, light early-railway edge) in one line at the top of the prompt; bench it against `m1-repair`.
- List every pack chosen in `LICENSE-ASSETS.md` with its source and licence.
- Import the free tier of Quaternius's Medieval Village MegaKit (and a matching nature pack). **Done (5 Dec):** the free Medieval Village, Fantasy Props and Stylized Nature MegaKits, glTF only, in `assets/kit/quaternius/` (338 models, about 150 MB through Git LFS; GitHub's tests fetch them through a cache). A test loads every model. Not yet in the free tiers: a well, bridges, a jetty, a boat, a shrine, a campfire. First test: build the inn narration's place by hand from its pieces, render it at dusk from round the corner under a rough painterly shader, and list what's missing (carts, boats, trains, small props). Those gaps get filled from other Quaternius packs, then other CC0 models that look right under the shader, then parts.
- Houses are assembled from walls, roofs, doors and windows, so the catalogue needs **house recipes** (an inn, a cottage, a stable) as well as single pieces: the start of build-from-parts. Replace the stub with the real `catalogue.json`: ID, description, tags (`building`, `prop`, `foliage`…), footprint, door/front direction, snap points, which place types it suits.
- Map stub IDs to real ones; re-run the M1 test narrations against the real catalogue and refresh fixtures.
- Script that checks every catalogue entry resolves to a real scene/mesh.
- **Done when:** a debug scene spawns every catalogue item in a grid with no errors, and the console narrations still pass.

### M3 — Painterly look
- One shared material/shader (soft lighting, gentle ramp, no outlines) and one post-process pass (haze, slight colour grade, soft bloom).
- Painted skybox; wind sway on foliage.
- Weather (clear/rain/fog) and time of day (day/dusk/night) as parameters with smooth transitions.
- The console can drive weather and time from narration ("dusk, and the rain starts"), so the LLM controls the first thing you see change.
- **Done when:** the M2 grid scene looks of a piece in all 9 weather × time combinations (screenshots saved for comparison).

### M4 — Layout and build (places)
- Terrain patch per place; road or river path through it.
- Plot generation; place buildings by scoring relation constraints (`faces`, `beside`, `near`, `on`, `between`, `across`).
- Rule-based scatter for props and foliage.
- Kit assembly: doors face the road, lanterns, window glow at night, chimney smoke.
- Slow-turn camera rig.
- Built from live narration in the console as well as from fixtures.
- **Done when:** each of the four place types builds from narration typed live, and from its fixture with the same seed → identical result (checked by comparing logged placements).

### M5 — Journeys and the reveal
- On-rails camera along a generated road (bends, hills, woods, crossroads).
- Scenery streams ahead; mid-journey narration adds features without stopping ("we pass a shrine").
- Concealment points (bend, hill crest, fog bank): the next place is built behind one, and the camera reaches it only when building is done. If the LLM is slow, the journey lengthens naturally (another bend) rather than pausing.
- Build-up reveal: road draws out, buildings rise, smoke starts.
- **Done when:** narrate a departure, ride, narrate an arrival, and see the place revealed round a corner with no visible pop-in.

### M6 — Canon and revisiting
- `WorldStore`: places and journeys saved with their specs and seeds; rebuilt identically on load.
- Choose a known route to go back along.
- Store an embedding of each place's description, so narration like "back to that inn by the river" finds the right place in canon instead of building a new one.
- **Done when:** quit, relaunch, travel back to an earlier place, and it's the same.

### M7 — More ways of travelling
- River (meanders, banks, locks; hide behind bends and overhanging trees).
- Train (cuttings, viaducts; hide in tunnels).
- Boat (open water, islands; hide in fog, show a distant silhouette first).
- **Done when:** each mode can link two places and reveal the second one.

### Gate: is the reveal any good?
Play it with a few people. Watch for: did they smile at the corner, did they notice the implied detail and the twist, did any detail they wrote go missing? If it feels flat, look at timing, the build animation, how much of their words came back, and the art before adding anything else.

---

## Development and testing

Development is done properly from M0. It's a solo project: work is committed to `main` and synced from VS Code. Tests run locally before committing, and GitHub runs them again on every push.

### Test layers

| Layer | What it checks | Needs Ollama? | Runs locally | Runs on GitHub |
|---|---|---|---|---|
| **Unit** | Validator, substitution, layout scoring, seeded RNG, spec parsing, save/load | No | Yes | Yes |
| **Golden** | Fixture narration → expected spec → expected placement log, compared byte for byte | No (`FakeBackend`) | Yes | Yes |
| **Data** | `catalogue.json` and every fixture validate against the spec schema; every catalogue ID resolves to a real asset | No | Yes | Yes |
| **Lint** | GDScript style and static checks (gdtoolkit's `gdlint`, settings in `gdlintrc`) | No | Yes | Yes |
| **LLM integration** | Real `llama3.1:8b` / `embeddinggemma` against the test narrations: schema-valid output, echo check, latency budget | Yes | Yes, opt-in | No |
| **Visual** | Screenshots of the 9 weather × time combinations and the four place types, compared with saved references | No | Yes, opt-in | Later, if stable |

- **`FakeBackend` and seeds everywhere:** the whole pipeline runs with no GPU and gives identical output for the same input, which is what makes GitHub tests possible.
- **LLM integration tests** (`tests/llm/`) skip themselves unless `WAISAD_LLM=1` (`--llm` sets it), so they never run on GitHub. They write a report of latency and any outputs that broke the rules; good outputs can be promoted to fixtures.
- **Echo check:** every item in `narration_echo` maps to something built (or to a logged substitution).
- **Logs as evidence:** each run logs narration, raw LLM output, validated spec, substitutions, and every placement with position and asset ID, so a log alone shows what was built where. Failing tests attach the relevant log.
- **Offline canned mode:** a menu toggle to play entirely from fixtures for demos.

### Local

- `python tools/run_tests.py` runs the same checks as CI: lint (`gdlint`), Godot's asset import, then every gdUnit4 test headless. One PASSED or FAILED at the end with the failures, and a line in `reports/test_runs.log`.
  - `--llm` adds the live tests against local Ollama; file names run just those files.
  - Godot comes from `tools/godot_path.txt` (this PC's own, gitignored); gdlint from `.venv` (`pip install -r tools/requirements.txt`).
- **Assets are imported automatically** before tests and before playing, as the editor does when it opens: `run_tests.py` imports first, and VS Code's tasks and F5 run `tools/import.bat` first. Nobody imports by hand.
- VS Code: Terminal → Run Test Task (tests), Run Task → "Run tests with the live LLM", F5 plays.

### GitHub

- **Workflow** (`.github/workflows/tests.yml`) on every push to `main`, and on Dependabot's pull requests: a lint job (gdtoolkit) and a test job (the gdUnit4 action with Godot 4.7.2 and the project's own gdUnit4). The test report is kept with the run; it isn't posted back as a check run, which GitHub currently breaks (found in KTBT).
- A failing run shows on the commit in GitHub and in VS Code; fix it in the next commit before moving on.
- The Godot version (4.7.2) is pinned in the workflow and matches this PC's Godot; change both together.
- Later: export builds (Windows/Linux) as release artifacts once there's something to play.

### GitHub extras

- **Secret scanning and push protection** are on: a push containing a key or token is blocked.
- **Dependabot** keeps dependencies current (`.github/dependabot.yml`): one grouped pull request a week for GitHub Actions, and for Python tools once `tools/requirements.txt` exists. Security alerts and automatic security fixes are on too. Dependabot's pull requests are the only ones in this repo. Update and move on, trusting the tests: when a pull request's lint and tests pass, it's squash-merged, its branch is deleted, and `main` is synced; if they fail, it waits for a look.
- **Devlog** at `docs/index.md`, published by GitHub Pages (from `/docs` on `main`) at <https://mtg101.github.io/WAISAD/>. New entries at the top; screenshots and short clips in `docs/media/` (kept out of LFS, because Pages can't serve LFS files).
- **Asset requests as issues:** `tools/file_asset_requests` reads substitution logs from `logs/`, groups them by what was asked for, and uses `gh` to open or update one issue per missing thing with the `asset-wanted` label (count, example narrations, what was used instead). Run it by hand after play sessions.
- **Planning stays in Markdown** in the repo (this plan, the devlog), not GitHub Issues or Projects. Issues are only for asset requests.
- **Later:** Releases with exported builds, once there's a way to ship or point at the LLM.

### Repo hygiene

- `.gitignore`: `.godot/`, `logs/`, `cache/` (embeddings and other generated caches), `test-results/`, exported builds, local settings.
- `.gitattributes`: LF line endings for all text (Godot writes LF on every platform), and Git LFS for binary assets: images, models (`.glb`, `.blend`, `.fbx`), audio, fonts, GGUF model files.
- `.editorconfig`: tabs for GDScript and Godot files, 2 spaces for JSON/YAML, UTF-8 and LF everywhere.
- Docs kept up to date: README, this plan and the concept change in the same commit as the code they describe.

---

## Risks

| Risk | Mitigation |
|---|---|
| LLM too slow to hide behind a corner | Stream journey scenery indefinitely; build only after the spec arrives; rule-based fallback spec. Measured from M0 onwards. |
| 8B model ignores rules or makes weak twists | Schema constraint, few-shot examples, validator fills gaps; try larger models if hardware allows. |
| Kit looks cheap or mismatched | One kit family, one shader pass, judge under the shader in M3 before layout work. |
| Layout looks random or cramped | Simple constraint scoring first, tune against the four place types; keep places small. |
| Reveal feels flat | It's the whole point: the Gate exists to catch this before people/agents are built. |

---

## After the PoC (rough order)

1. **People in places:** LLM agents built from `people_hints`, with goals, secrets and memory of you. Memories are stored as short text entries with embeddings; when you talk to someone, the most relevant ones (by similarity, recency and importance) are pulled into their prompt, so the 8B model's small context window isn't a limit.
2. **A director** that stirs things up: arrivals, clashing goals, returning grudges and promises.
3. **Player controller and interiors.**
4. **Wilderness, events, time passing, thresholds.**
5. **Voice:** whisper.cpp in, Piper for NPC voices; separate narrate/speak modes.
6. **Payoffs:** hand-drawn map, storybook, returning home to changes.
7. **NobodyWho backend** (llama.cpp inside Godot) as an alternative to Ollama.
8. **Things built from parts** ("said and done": what you name gets made). When the kit hasn't got a whole piece, build it from a recipe of parts before falling back to the nearest piece: a tent is two poles, a ridge pole and cloth over them; a tower is walls stacked under a roof. The order becomes: whole piece, then a recipe, then the nearest piece (logged as wanted). Recipes are hand-written at first; later the LLM proposes them and code checks them, as with specs. The M4 builder places a recipe's parts the same way it places a place's buildings, so a recipe is a very small place. The substitution log says which recipes to write first.
9. **Background generation of missing assets** from the substitution log, for what parts can't make.

---

## Open questions (from the concept)

- ~~Setting~~: decided, rustic pastoral with a light early-railway edge.
- How much should the world push back before it stops feeling like the player's story?
- Is there a goal: creative toy, storytelling game, or a journey with a destination?
- What latency feels instant, and what's the fallback when it's slow? (M0 and M1 will give real numbers.)
- How will narrating and speaking to someone be told apart once people exist?
