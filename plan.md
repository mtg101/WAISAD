# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- What's left is [the three stages](#after-the-poc-three-stages), and the issues as they matter.

## Next: M9, the kit matched by meaning, and shapes the model makes

Stage 2's rungs 1 and 4 (the [ladder](#stage-2-improving-the-uninhabited-world)), brought forward. In this order:

**1. Using the shapes: what's left** (in a place, a made shape replaces its stand-in, and things the kit has nothing for get a stand-in: `made_shapes.gd`, `stand_ins.gd`)
- A painted material the storyteller picks for each (wood, stone, thatch, cloth, iron): a prompt change, so a bench run.
- Found by meaning, as the kit's entries are (`KitMeaning`): "a pavilion" finds the tent already made. Kept by their words for now.

**2. The live shape test**: an opt-in test (`--llm`) that makes one shape through the game's workshop on the real model, the card checked first.

## M10, going to parts of a place: what's left

- **Bench the "doesn't leave the place" retry** (`python tools/bench.py --label m10-staying --only visit_the_stables,visit_in_other_words,visit_something_new,visit_a_kit_thing_not_there,leaving_a_place,hamlet_green,inn_for_the_night,mill_by_the_bridge`, then `--suggestions`).
- **Try it in play,** and tune what feels wrong: the walking pace (3.4 m/s), where you stand (3 m out from the thing, on the side you came from), how close a new thing is before it rises (24 m).
- **Walking round things is rough:** each thing's a circle, and up to five detours are tried. If walks clip corners or go the long way round, a grid path over the place's footprints.
- **A place laid out again** (going back) keeps a new thing where it was put, but its trees and bushes can shift a little round it.
- **Interiors:** "into the inn" stands you at its door.
- **Tense:** "we went to the inn" is read as happening now.

## M11, tell any story

The storyteller designs whatever the kit hasn't got, and code builds it (the golden rules below). What's left:

**1. Look at it in play** in the game window, with the live model: places and journeys with things the kit lacks. What's built has only been checked headless so far. Also look at the wait: each new design takes the 8B model about 4 to 15 s.

**2. Things passed on the way: what's left** (things named on a journey are designed and passed: `sightings.gd`)
- **Groups:** a graveyard is headstones in rows inside a wall, under a yew; an orchard is trees in rows. The designer's scene step gives the things, counts and arrangement: use it for a group passed on the way.
- **Moving:** birds hang still in the air, deer stand like statues. Birds circling, animals turning their heads or wandering a little.
- **Sizes:** the storyteller's sizes for living things are often too small (a deer 0.2 m). Check a size against the design's family (a creature's body length).
- **Which part:** things sometimes go in the wrong part of the journey (crows over the bridge, not the woods). Look at it in play before changing anything.

**3. Any kind of place** (a port, a city, a castle, a monastery): the designer's scene step says what a place the kit has no type for is made of, and the layout places it.

**4. Better designs**
- Proportions: parts the right size for each other (round 4's airship was a box with its balloon inside).
- Missed in play (6 Dec): a windmill built as the kit's mill and a gryphon statue as the shrine (the kit's words say they're the same); a teapot-shaped cottage built as a cottage, with its spout designed on its own.
- What round 6 got wrong: the windmill's ten sails (the tower family has no sails, so it came out a plain box); the airship drawn as a ship on the water, its envelope missing; three heads on a dog (a creature has one); a gallows as one big box.
- Checks made from the rig's verdicts (`tests/data/made/`), scored against the eye.
- More families where the rig shows a kind keeps failing.
- Things in the air or on the water (an airship, a floating island): a design can't say it flies yet.

**5. A mood** ("creepy", "eerie", "cheerful") shown in the look: mist, the light, bare trees. **Recommendation:** words in code, as the sky's sights are, with no prompt change: mood words are few and plain.

**Questions** (recommendations)
- **Which model designs?** Keep `llama3.1:8b` until the rig shows what it can't do, then try a bigger one in the rig: it must fit in the VRAM budget, taking turns with whisper.
- **Next after trying it in play?** Things passed on the way: every journey gains from it, and the graveyard was the first thing asked for.

## Golden rules
- we want the player to be able to describe anything and it happens
  - ai generated low res what was asked for is always better than just doing a generic thing
  - we are much better off building ways to build whatever the player ask for, rather than having a set list of things we know how to do
  - we can use tricks t give Ais time to do their thing while the gaame covers for it: witing for trains, not until the next corner, etc
  - and Claude Ai can help make us do it all based on AI... suggest your ideas towards this gaol!


## Issues

**Kit gaps** (stand-ins for now; more packs if they matter):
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
| LLM too slow to hide behind a corner | The journey goes on until the place is built; keyword fallback. |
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
- What latency feels instant?
- How will narrating and speaking to someone be told apart once people exist?
