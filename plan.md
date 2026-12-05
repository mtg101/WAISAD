# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- The proof of concept's question ("does going round the corner into a place you just described give you a little thrill?") was answered yes (5 Dec 2026). What's left is [the three stages](#after-the-poc-three-stages), and the issues as they matter.

## Next: M9, the kit matched by meaning, and shapes the model makes

Stage 2's rungs 1 and 4 (the [ladder](#stage-2-improving-the-uninhabited-world)), brought forward. In this order:

**1. The kit matched by meaning**
- The word lists stay first (exact and free); a word they don't know is matched by meaning (embeddinggemma, each entry embedded as its words).
- The matcher goes in `scripts/spec/` beside coverage, used by coverage and the substitution log.
- A confident match's word is logged as one to add to the entry's list.
- Saved shapes join the catalogue with their words, found the same way.
- Before it's used: the bench mustn't lose anything (`tools/bench_history.py`); `tests/data/meaning_words.json` grows with every miss from play.
- Why not meaning alone: the try-out got 72 of 88 (in the devlog); right and wrong matches are about as close as each other.

**2. Managing the models on the graphics card** (`scripts/llm/models.gd`, the only thing that loads or unloads)
- Knows each model (storyteller, embedder, whisper, shape-maker), its memory, and which is needed now.
- Only unloads its own: Ollama is shared with KTBT, which uses some of the same models.
- Never loads what won't fit: it waits, says so ("Waiting for the graphics card: something else is using 4.1 GB"), and checks again every few seconds. Narrations wait their turn meanwhile.
- After loading, checks nothing spilled into ordinary memory (`/api/ps`: `size_vram` < `size`); if it did, unloads and waits.
- Names memory in use that isn't the game's, on the status line and in F1.
- The tools (bench, try-outs, live tests) do the same: say so and stop on a busy card, unless told to go on.
- Tests on a fake card.

**3. Making shapes in the game**
- Made for each thing that would get a stand-in, queued, one at a time, a few tries each, the best by the checks kept.
- Only while the storyteller's idle; the models' manager swaps them over and back.
- The status line says the story's developing ("Shaping a windmill... 20 s"); if whisper has to make room, push to talk says "type it" until it's back.
- F1 shows each load, each ask, how long it took, what the checks said, where it went.
- Canon: saved in the world (`user://shapes/`, with its material and words), so the same thing gets the same shape everywhere.
- Swapped in before the reveal if the place is still hidden; otherwise there next time (a stand-in never changes in front of you).
- Each shape scaled to the stand-in's footprint, and given a painted material the storyteller picks (wood, stone, thatch, cloth, iron).

**4. A fake shape-maker** (canned OBJs), so all of it is tested without a graphics card; the live model gets an opt-in test, and `tools/mesh_try.py` is its bench.

**Facts to keep in mind**
- LLaMA-Mesh, the 4-bit copy (`hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M`, about 6 GB loaded); the 6-bit copy was no better and slower.
- The game and all its models stay under 10 GB of video memory: storyteller 5 to 6 GB, whisper and Godot about 1 GB each.
- The shape checks (`scripts/mesh/mesh_check.gd`) catch broken shapes, not wrong ones; new verdicts by eye go in `tests/data/shapes/verdicts.json`.

**Decided**
- **Shapes go in, close up too** (5 Dec): a rough shape of the thing beats the nearest piece of something else. A recipe of kit parts is better still, where one can make it.
- **When the card's busy, wait; never squeeze in** (5 Dec): spilling into shared memory grinds the whole PC.

**Questions** (recommendations)
- **A word in the grey band** (nearest entry about 0.38 to 0.5): treat it as nothing in the kit, so a stand-in then a made shape, and log its nearest entry. A wrong piece looks worse.
- **How many tries per shape?** Three, keeping the first that passes the checks (or the best), so usually under a minute.
- **A narration while a shape's being made?** Stop the shape: the story comes first.
- **Many things wanted at once** (a market's worth)? Only what the narration named, at most three a place.

## Issues

**Kit gaps.** Decided (5 Dec): stand-ins do for the proof of concept; more packs after, if they matter.
- **Rowing boat:** a plank box stands in. Quaternius's LowPoly Ship Pack may have one.
- **Train:** only seen from inside (plain boxes). Quaternius's train pack may have one.
- **Carriage and horses:** the farm wagon stands in. Quaternius's animal packs have horses.
- **Waterwheel, chapel bell:** not in the kits; could be recipes.

**From the bench** (details in [llm-tuning.md](llm-tuning.md#open))
- "...a stone bridge crossed beside a mill" reads as a journey. Leave it.
- "As night approached" sometimes stays at dusk.
- The hovercraft is sometimes a journey, failing the live places test. Give that test a narration that plainly arrives.
- "A woodcutter's clearing": things put "near the clearing" (the place itself) are turned down. Let a relation name the place.

**Places (M4)**
- Places vary a lot between runs; the layout copes. Leave it unless it shows in play.
- Places are small and open: no fences, walls or paths. Add paths and fences next.

**Journeys (M5, M7)**
- Leaving a place with no bridge carries you over the water, with no ferry. Leave it for now.
- The road doesn't draw itself out as the place builds. Leave it.
- About 22 s from the model's answer to arriving. Leave it unless it feels slow.
- Arriving by water or rail, you glide in from the jetty or platform at a carriage's pace. Leave it until walking.
- No river locks (no spec feature for one). Leave it.
- An arrival's way of travelling is a guess when the narration doesn't say. Leave it.
- Turns are gentle (about an 80 m radius). Leave it until play says they don't read.
- No snow, wind or rainbow. Snow with the seasons; wind and rainbows when sound comes.
- From up high, the far country is flat and hazy. Leave it until play; then low hills in the distance.
- Things passed stand halfway along, whatever side was said. Next, if play wants it: a side for each.
- A viaduct's valley is hidden from far off. Leave it.

**Canon (M6)**
- Only places and the narrated road are canon; the road between is made afresh going back. Leave it.
- Going back needs a word for it ("back", "again") and something the place has. Leave it until play shows misses.
- A new session starts on the road from the last place. Leave it.
- One world: a new one replaces the old. Leave it.

## Risks

| Risk | Mitigation |
|---|---|
| LLM too slow to hide behind a corner | Median 1.1 s, worst 6.8 s; the journey goes on until the place is built; keyword fallback. |
| 8B model ignores rules or makes weak twists | Schema, examples, code repairs and checks, one retry; the bench measures every change. |
| Kit looks cheap or mismatched | One kit family, one shader pass. |
| Assembling houses from parts is hard | Recipes start hand-written and few. |
| Layout looks random or cramped | Constraint scoring, tuned on the four place types; places kept small. |

## After the PoC: three stages

Roughly in this order. Stage 2 starts alongside Stage 1's last part.

### Stage 1: Voice narration
- **Always on** (greyed out for now): narration taken whenever you speak, ended by a pause. Hard parts: narration pauses mid-thought, and the microphone will hear the game's sound. Build it once push to talk has been used a while, with the pause's length as a setting.

### Stage 2: Improving the uninhabited world
- **Walking and interiors:** get out and walk round; go inside buildings.
- **What you name gets made** ("said and done"), a ladder, each rung tried in turn:
  1. **The kit's piece, matched by meaning** (M9).
  2. **A variation of it:** ruined, overgrown, burnt, abandoned; size, age, colour. Buildings become generators with settings.
  3. **A recipe of parts:** a tent is poles and cloth; a windmill a tower, a cone roof and sails. Hand-written first, later proposed by the model and checked. A part the kit lacks (the sails) can be a made shape.
  4. **A shape LLaMA-Mesh makes** (M9), close up too.
  5. **The nearest piece**, logged as wanted.
- **More kit** for the gaps, when the substitution log says they matter.
- **Wilderness, events, time passing, thresholds.**
- **Payoffs:** a hand-drawn map, a storybook.
- **Looking round from the keyboard:** sort out typing against controls first.
- **Sound:** the world's (wind, birds, rain, water), the journey's (hooves, oars, rails), and music you can narrate.
- **Other views** (first person stays the default): third person behind the carriage; second person, an onlooker at the place watching you arrive. Both need outside models (the kit gaps).

### Stage 3: Adding NPCs
- **People in places:** LLM agents from `people_hints`, with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices; narrating and speaking told apart.
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.

### Whenever it's needed
- **NobodyWho** (llama.cpp inside Godot) instead of Ollama.
- **Releases**, once there's a way to ship or point at the model.

## Open questions (from the concept)

- How much should the world push back before it stops feeling like the player's story?
- Is there a goal: creative toy, storytelling game, or a journey with a destination?
- What latency feels instant? (Now: a median of 1.1 s, hidden behind the corner.)
- How will narrating and speaking to someone be told apart once people exist?
