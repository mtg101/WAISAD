# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- What's left is [the three stages](#after-the-poc-three-stages), and the issues as they matter.

## Next: the game improving itself

The AI should do what the "play, see what's missing, code more" loop does now (the word book is the start: devlog, 6 Dec). Recommended, in this order (each measured by the bench, all in data you can read and undo, none needs a window):
1. **The word book, grown:** look at what autoplay teaches it (`user://word_book.json`), and move the hand lists' words into it once it agrees with them, so the lists shrink to a seed. Describing words ("green eyes") aren't in it yet.
2. **Lessons from retries, grown:** they help the first try (bench: 12 retries, not 19) but keep what a wrong check made the model say (devlog, 7 Dec). Recommended next: a night's report of what was learned (new words by kind, lessons by the problem they fixed), so it's read and undone in minutes; when a check changes, lessons it made are checked again (each keeps its problems, so this is code); and another night, to see whether retries fall now the staying check is fixed. Then a first try's own fault could be told with each ("last time this went wrong: ...").
3. **An eye that looks.** A small vision model (about 5 GB, taking turns with the storyteller within the 10 GB) looks at what was built and says whether it shows what was said; a "no" goes back to the designer with its reason, as the code checks' problems do. *Later:* it needs pictures, so a window, and the VRAM turn-taking.
4. **Families as data the AI writes:** a kind that keeps failing gets a recipe (parts with numbers) the AI writes and the world keeps, instead of shape code.

Autoplay overnight would then be the teacher: it plays, the game learns, and the report says what it learned and what it couldn't, which is all that's left for us. Guards: only keep what passed every check (or two askings agree), and the bench before and after.

## Next: M11, tell any story

The storyteller designs whatever the kit hasn't got, and code builds it (the golden rules below). What's left:

**1. Look at it in play** in the game window, with the live model: places and journeys with things the kit lacks. What's built has only been checked headless so far. Also look at the wait: each new design takes the 8B model about 4 to 15 s.

**2. Things passed on the way: what's left** (designed, grouped, sized and moving: `sightings.gd`, `moving.gd`)
- **Look at it in play:** a graveyard, a flock and deer passed on a journey, in the window and with the live model. Their live run waits for a quiet card (KTBT's autoplay had it).
- **Group designs:** the graveyard's headstones came out as stone crags, the dead yew green, and a wall round it isn't laid out as a wall. Better member designs, and a wall or fence as an edge, if play shows it matters.
- **Which part:** things sometimes go in the wrong part of the journey (crows over the bridge, not the woods). Look at it in play before changing anything.

**What the game playing itself found** (`python tools/autoplay.py --turns 30`; the reports are in `reports/autoplay/`): three 30-turn runs, and what they found is fixed in code. Next:
- **A quest to towns and castles never got there:** the third run (a letter from a harbour town to a castle, by way of a market city) spent its 30 turns between a hamlet, a clearing and the woods. Likely the staying check holding the traveller at each place (fixed 7 Dec): the next night's reports will say.
- **A torch on a hill** was designed as "not a thing", and a figure in a clearing as a creature (the kit's crate stood in): small, but watch for things the designer turns away.
- **Visiting a person** now designs them (a still figure, an upright creature): look at one in play. People who talk and move are Stage 3.
- **Saying what's at a place only by seeing it light up** ("a faint glow appears ... a lantern hung from a tree") is an arrival every time; it's fair, but a long run makes a new clearing every few turns. Watch for it.

**3. Any kind of place: what's left** (a castle is a fortress now, towns and cities get houses, water a place names is water; `tools/play_try.gd` has five such places)
- **Look at them in play,** in the window: the castle, the harbour town, the monastery, the city square and the stilt village.
- **Water you can see across:** a harbour is a jetty by a river, not the sea; a swamp's water is ponds on the ground. A place on a coast or a lake (the sea to one side, the shore along it) when play shows it matters.
- **A place's own walls** (a walled town, a castle you arrive inside): the layout puts things round the road, not inside a wall.
- **Many things a place names at once:** up to 5 stand-ins a narration are designed now. Watch the wait in play; if it drags, design the first few before the place is laid out and the rest while you ride in.

**4. Better designs**
- **Parts of a whole designed as wholes:** the balloon's basket and sandbags were designed as vessels, the basket 10 m aloft on its own. Things the scene lists that hang on another (a basket under a balloon) could go on it, as a thing's parts do.
- **Look at round 7 in pictures** (`python tools/compose_try.py --round r7 --shots-only`, a window off screen): the three-headed dog, the windmill, the airship, the gallows and the graveyard, by eye. Also watch how often the new proportions check asks again (each retry costs a few seconds).
- **Designs found by meaning** (`KitMeaning`): "a pavilion" should find the tent already designed. This needs a closeness threshold for word against word, measured on the live embedder, as `SURE` was for the kit. A guessed one would merge things that aren't alike.
- **Checks made from the rig's verdicts** (`tests/data/made/`), scored against the eye, once there are verdicts (none yet).
- **Sails that turn, and other moving parts:** the builder would need to nest moving parts, which the group and size code don't expect yet.
- More families where the rig shows a kind keeps failing.
- Things on the water at a place (a floating island on a lake).

**5. A mood: what's left** (eerie, cheerful and bleak colour the light and the mist, and an eerie or bleak wood has dead trees): look at them in the window.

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

**Going round a place (M10)**: tune when play says.
- The walking pace (3.4 m/s), where you stand (3 m out from the thing, on the side you came from), and how close a new thing is before it rises (24 m).
- Walking round things is rough: each thing's a circle, and up to five detours are tried. If walks clip corners or go the long way round, a grid path over the place's footprints.
- A place laid out again (going back) keeps a new thing where it was put, but its trees and bushes can shift a little round it.
- Interiors: "into the inn" stands you at its door.
- Tense: "we went to the inn" is read as happening now.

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
