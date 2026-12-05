# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md). **Only what's left goes here:** when something's built, it moves to the [devlog](docs/index.md) (and how it works, to [architecture.md](architecture.md)), and a part-built item keeps only what's still to do. The model's quirks are in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md).

The first goal is a **proof of concept**, and it asks one question:

> Does going round the corner into a place you just described give you a little thrill?

Everything in the PoC serves that question. If the answer is no, stop and find out why before building more (see the [Gate](#gate-is-the-reveal-any-good)).

**Done so far:** M0 (a narration console with the live model, 4 Dec), M1 (checking specs against the player's words, retries, keyword fallback, the bench, 5 Dec) and M2 (the Quaternius kit, the setting, a catalogue where everything can be built, from a model or a recipe of parts, 5 Dec).

**What you can see now:** F5 ("Play WAISAD") opens the narration console: type narration, get the spec back as text. No 3D in the game yet. The 3D so far is in two sketch scenes, built by hand from a fixed camera: pick **"Look: the inn at dusk"** or **"Look: the catalogue"** in VS Code's Run and Debug list, then F5. Their screenshots are in the [devlog](docs/index.md).

## What you'll see at each stage

| After | You'll see |
|---|---|
| **M3** | The sketch scenes in the game's own painted look, under rain, fog or clear sky, by day, dusk or night. Typing "dusk, and the rain starts" in the console changes the light and the weather. Still from a fixed camera; the places are still built by hand. |
| **M4** | **The first place built from your words.** Type an inn, a river crossing, a hamlet or a clearing, and the console builds it in 3D: ground, road or river, buildings where the words put them, props and trees. The camera turns slowly on the spot. Lit windows at night, chimney smoke. |
| **M5** | **The game itself, first version.** Narrate setting off, and you're riding a carriage along a road (seen from it, on rails), with scenery passing. Narrate an arrival, and the place builds out of sight and is revealed round a bend or over a hill. |
| **M6** | Places you've been stay put: quit, come back, travel back to the inn by the river, and it's the same inn. |
| **M7** | More ways to travel: along a river, by train (a seat by the window, the world going past), by boat through fog. |
| **Gate** | Nothing new to see: other people play it, and we watch whether the corner gives them a little thrill. |

## Scope of the proof of concept

**In**
- Typed narration → LLM → spec → checks → layout → kit assembly → reveal.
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

## Next: M3, painterly look

Each milestone ends with something you can run and a "done when" check.

- One shared material/shader (soft lighting, gentle ramp, no outlines) and one post-process pass (haze, slight colour grade, soft bloom).
- Painted skybox; wind sway on foliage.
- Weather (clear/rain/fog) and time of day (day/dusk/night) as parameters with smooth transitions.
- The console can drive weather and time from narration ("dusk, and the rain starts"), so the LLM controls the first thing you see change.
- **You'll see:** the sketch scenes painted, in any weather and time of day, changed by typing in the console.
- **Done when:** the M2 grid scene (`scenes/sketch/catalogue_grid.tscn`) and the inn at dusk look of a piece in all 9 weather × time combinations (screenshots saved for comparison, with `tools/shot.py`).

## Then

### M4: Layout and build (places)
- Terrain patch per place; road or river path through it.
- Plot generation; place buildings by scoring relation constraints (`faces`, `beside`, `near`, `on`, `behind`, `across`, `along`).
- Rule-based scatter for props and foliage.
- Each catalogue thing's footprint and front, worked out from its built bounds (houses face +z), for placing.
- Kit assembly: houses from their recipes, doors face the road, lanterns on walls, window glow at night, chimney smoke.
- Variety, so places don't look copy-pasted: several recipes per building (sizes, overhangs, balconies, shutters, dormers), picked by seed like the trees' variants.
- Slow-turn camera rig.
- Built from live narration in the console as well as from fixtures.
- **You'll see:** a place built in 3D from narration you type, turning slowly on the spot.
- **Done when:** each of the four place types builds from narration typed live, and from its fixture with the same seed → identical result (checked by comparing logged placements).

### M5: Journeys and the reveal
- On-rails camera along a generated road (bends, hills, woods, crossroads).
- Scenery streams ahead; mid-journey narration adds features without stopping ("we pass a shrine").
- Concealment points (bend, hill crest, fog bank): the next place is built behind one, and the camera reaches it only when building is done. If the LLM is slow, the journey lengthens naturally (another bend) rather than pausing.
- Build-up reveal: road draws out, buildings rise, smoke starts.
- Catch undeclared substitutions on journeys (see Issues).
- **You'll see:** the game: a carriage ride along a road you narrate, and the place you described revealed round a corner.
- **Done when:** narrate a departure, ride, narrate an arrival, and see the place revealed round a corner with no visible pop-in.

### M6: Canon and revisiting
- `WorldStore`: places and journeys saved with their specs and seeds; rebuilt identically on load.
- Choose a known route to go back along.
- Store an embedding of each place's description, so narration like "back to that inn by the river" finds the right place in canon instead of building a new one.
- **You'll see:** the same places when you go back, even after quitting.
- **Done when:** quit, relaunch, travel back to an earlier place, and it's the same.

### M7: More ways of travelling
- River (meanders, banks, locks; hide behind bends and overhanging trees).
- Train (cuttings, viaducts; hide in tunnels). Seen from a seat by the window: a small carriage interior, built from parts or modelled once, with the world going past outside. The next place appears in the window as the train slows.
- Boat (open water, islands; hide in fog, show a distant silhouette first).
- Trains, boats and animals for carriages from Quaternius's older packs, if they look right under the shader.
- **You'll see:** river, train and boat journeys as well as the road.
- **Done when:** each mode can link two places and reveal the second one.

### Gate: is the reveal any good?
Play it with a few people. Watch for: did they smile at the corner, did they notice the implied detail and the twist, did any detail they wrote go missing? If it feels flat, look at timing, the build animation, how much of their words came back, and the art before adding anything else.

## Issues

**Kit gaps** (things parts can't make well). **Decided (5 Dec):** the three free packs are enough for the proof of concept, and stand-ins do for these. More packs only after the PoC, if they matter.
- **A rowing boat:** a plank box stands in. Quaternius's older LowPoly Ship Pack may have one.
- **A carriage and horses:** the farm wagon stands in for the carriage. Quaternius's animal packs have horses.
- **A waterwheel for the mill, a bell for the chapel:** not in the free kits; could be made from parts.

From the bench (details and recommendations in [llm-tuning.md](llm-tuning.md#open)):
- Substitutions on journeys go undeclared (a ruined tower passed; a hovercraft). For M5.
- "The road ran down to the river, where a stone bridge crossed beside a mill" reads as a journey. Recommendation: leave it.
- "As night approached" sometimes stays at dusk.

## Risks

| Risk | Mitigation |
|---|---|
| LLM too slow to hide behind a corner | Median 2.7 s, worst 8.1 s with a retry (M1). Stream journey scenery indefinitely; build only after the spec arrives; keyword fallback spec. |
| 8B model ignores rules or makes weak twists | Schema constraint, examples, code repairs and checks, one retry; the bench measures every change. Try larger models if hardware allows. |
| Kit looks cheap or mismatched | One kit family, one shader pass, judge under the shader before layout work. |
| Assembling houses from parts is hard | Recipes start hand-written and few (inn, cottage, stable); one place type at a time. |
| Layout looks random or cramped | Simple constraint scoring first, tune against the four place types; keep places small. |
| Reveal feels flat | It's the whole point: the Gate exists to catch this before people and agents are built. |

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
10. **Releases** with exported builds, once there's a way to ship or point at the model.

## Open questions (from the concept)

- How much should the world push back before it stops feeling like the player's story?
- Is there a goal: creative toy, storytelling game, or a journey with a destination?
- What latency feels instant? (M1: median 2.7 s, worst 8.1 s; the reveal in M5 will show whether that hides behind a corner.)
- How will narrating and speaking to someone be told apart once people exist?
