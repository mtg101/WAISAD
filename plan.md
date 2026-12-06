# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- The proof of concept's question ("does going round the corner into a place you just described give you a little thrill?") was answered yes (5 Dec 2026). What's left is [the three stages](#after-the-poc-three-stages), and the issues as they matter.

## Next: M9, the kit matched by meaning, and shapes the model makes

Stage 2's rungs 1 and 4 (the [ladder](#stage-2-improving-the-uninhabited-world)), brought forward. In this order:

**1. Using the shapes: what's left** (in a place, a made shape replaces its stand-in, and things the kit has nothing for get a stand-in: `made_shapes.gd`, `stand_ins.gd`)
- Things passed on a journey too (`scenery.gd` builds them; only places use shapes so far).
- A painted material the storyteller picks for each (wood, stone, thatch, cloth, iron): a prompt change, so a bench run.
- Found by meaning, as the kit's entries are (`KitMeaning`): "a pavilion" finds the tent already made. Kept by their words for now.

**2. The live shape test**: an opt-in test (`--llm`) that makes one shape through the game's workshop on the real model, the card checked first.

**Facts to keep in mind**
- Matching by meaning: the word lists first; other words looked up as "a hovel" by embeddinggemma, and only 0.52 or closer counts (the lighthouse, 0.508 to the lantern, is the nearest miss). `tests/data/meaning_words.json` and the bench grow with every miss from play.
- LLaMA-Mesh, the 4-bit copy (`hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M`, about 6 GB loaded); the 6-bit copy was no better and slower.
- The game and all its models stay under 10 GB of video memory: storyteller 5 to 6 GB, whisper and Godot about 1 GB each.
- The shape checks (`scripts/mesh/mesh_check.gd`) catch broken shapes, not wrong ones; new verdicts by eye go in `tests/data/shapes/verdicts.json`.

**Decided**
- **Shapes go in, close up too** (5 Dec): a rough shape of the thing beats the nearest piece of something else. A recipe of kit parts is better still, where one can make it.
- **When the card's busy, wait; never squeeze in** (5 Dec): spilling into shared memory grinds the whole PC.
- **A word near a kit entry but not close (under 0.52) isn't that entry** (5 Dec): near ones are nearly always related, not the thing (a lighthouse and the lantern, a horse and the stable). They get a stand-in sized by what kind of thing they are, then a made shape of the right thing. The line can move if play shows near ones that were right.
- **The game lets go of its models when it closes** (5 Dec): not the card held for Ollama's half hour after you quit.

**Questions** (recommendations)
- **How many tries per shape?** Built as three, keeping the first that passes the checks: usually a minute or two, and a thing that fails all three isn't tried again that session.
- **A narration while a shape's being made?** Built as: the shape stops, and is tried again when it's quiet. The story comes first.
- **Many things wanted at once** (a market's worth)? Built as: at most three from one narration.

## M10, going to parts of a place: what's left

Built 6 Dec (devlog): "go to the chapel" walks there; something the place hasn't got is added out of sight and rises as you come to it; leaving walks back to the carriage; four more suggestions at a place (5 to 8, or LB and the d-pad).
- **Bench the "doesn't leave the place" retry** (`python tools/bench.py --label m10-staying --only visit_the_stables,visit_in_other_words,visit_something_new,visit_a_kit_thing_not_there,leaving_a_place,hamlet_green,inn_for_the_night,mill_by_the_bridge`, then `--suggestions`): it couldn't run while the game was being played. Visits were 6 of 12 before it.
- **Try it in play,** and tune what feels wrong: the walking pace (3.4 m/s), where you stand (3 m out from the thing, on the side you came from), how close a new thing is before it rises (24 m).
- **Walking round things is rough:** each thing's a circle, and up to five detours are tried. If walks clip corners or go the long way round, a grid path over the place's footprints.
- **A place laid out again** (going back) keeps a new thing where it was put, but its trees and bushes can shift a little round it.
- **Interiors:** not yet. "Into the inn" stands you at its door. How tense is read is left until later (6 Dec).

## M11, tell any story

"We need to be able to see rainbows in the sky, pass a creepy graveyard, or visit the port city" (6 Dec). Sights in the sky are built (devlog). The kit has 29 pieces and 4 place types (inn, river crossing, hamlet, clearing), so the rest is about making what it hasn't got. In this order:

**1. Things passed on the way that the kit hasn't got** (a graveyard, an orchard, ruins, a gallows): stand-ins and made shapes on journeys, as places have (M9's first item, brought here; `scenery.gd` builds journeys).
- **Groups as recipes**, hand-written first: a graveyard is gravestones in rows inside a low wall, a yew, perhaps the chapel; an orchard is fruit trees in rows; ruins are broken walls. A piece the kit lacks (a gravestone) is a simple shape (a slab, a cross) or a made one.
- **A mood** ("creepy", "eerie", "cheerful") shown in the look: mist, the light, bare trees. **Recommendation:** words in code, as the sky's sights are, no prompt change: mood words are few and plain.

**2. Any kind of place** (a port city, a town, a castle, a farm, a monastery): place types become recipes too (a ground, the main buildings, what goes round them, and an edge).
- **A port:** the sea on one side (the water from M7), jetties in a row, boats, crates and barrels, warehouses. **Recommendation:** buildings the kit hasn't got (a warehouse, a tavern) stand in as its buildings resized and recoloured, then come from more kit.
- **A city:** much bigger than a hamlet: streets of houses, and you go to parts of it (M10) rather than seeing it all at once.

**3. More kit** for what's named most: the substitution log says which (`tools/file_asset_requests`, the `asset-wanted` issues).

**Questions** (recommendations)
- **Graveyard or port city first?** The graveyard and things passed on the way: smaller, it builds on M9's stand-ins, and every journey gains from it. Then the place recipes.
- **Who writes the recipes?** Hand-written for the commonest; later the storyteller proposes them and code checks them.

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
- Matching by meaning looks up some words that aren't things ("ahead", "crossed", "take": the end of a phrase after "a"). Harmless (none comes near), but each costs a lookup. Leave it unless it shows.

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
