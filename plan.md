# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **What to do next is the first section.** Then the specialised AIs to try, opening the engine, what needs a playtest, the later work, the golden rules, the issues as they matter, and [the three stages](#after-the-poc-three-stages).

## Do next, in order

Each step is one sitting of work, none needs a window, and each ends with the tests and, where the AI is involved, the bench.

1. **One way to describe anything.** Not a fix per area (ground, movement, the road, weather each opened on its own would be a set list of areas, the same problem a level up), but one small language the storyteller writes everything in, and one builder that builds whatever's written in it. Its words are primitives only: a shape and its parts, a surface (colour, roughness, a pattern and its scale), scattering (what, how thick, over where), a path through space (and what follows it, how fast, how high), particles (rain, snow, smoke, sparks), light, and the traveller's own path. The ground is a surface with things scattered on it; a helicopter that follows us is a shape on a path that keeps pace; a hairpin is the traveller's path; snow is particles and a white surface. Nothing in the builder knows what concrete, a helicopter or a hairpin is. The model reads the whole narration at once, as language models do, and writes what it makes happen: the traveller's movement, what's there and where ("on the hill"), all in the language. Whatever is narrated happens.

   Try it first on paper and headless, with `qwen3.5:9b`: narrations the engine can't do today, written fresh (concrete ground, a helicopter that follows us, a hairpin bend, snow, a walled city). What it writes for each, beside what the blind Claude reader writes, and could one builder build all of it? With and without its own-words reading first, weighing the time.
2. **The audit: what goes.** Every menu, word list and rule (about 80 lists and a dozen enums), against the language: which are primitives it needs, and which are content the model now writes. The content ones are what the move to the language takes out.
3. **Your playtest** (the list below), once the engine is open enough to be worth looking at.

After that, the bigger steps towards the game improving itself (each measured by the bench, all in data you can read and undo):
- **Families as data the AI writes:** a kind that keeps failing gets a recipe (parts with numbers) the AI writes and the world keeps, instead of shape code.
- **A lesson told with its fault:** lessons are kept but not shown since the third night (they didn't help). Shown again only told with what the first try got wrong ("last time this was read as arriving, but it was only a stop"), and only if the bench (`--lessons`) says that helps.

The aim: autoplay overnight is the teacher. It plays, the game learns, and the morning report says what it learned and what it couldn't, which is all that's left for us. No more nights until the engine is open: four nights' fixes were mostly new words in lists, which is the problem, not the cure. Guards: only keep what passed every check (or two askings agree), and the bench before and after.

## Specialised AIs to try

Each measured against what we have, as `tools/understanding_try.py` measured the storyteller.
- **Our own storyteller, trained:** the blind Claude reader labels thousands of narrations (the nights' 5,000 and fresh ones: what each makes happen, what's here, what's only mentioned), and `qwen3.5:9b` is fine-tuned on them (LoRA, on this PC). The gap to close: 89% against 96% on where the traveller ends up. Same size and speed, nothing in code. Not yet. Later, retrained overnight: a bigger local model, given the whole card (or the RAM, slowly), labels the day's narrations, `qwen3.5:9b` is retrained on them, and kept only if it does better on a fixed exam labelled by Claude and never trained on.
- **The storyteller as the eye:** `qwen3.5:9b` reads images, so the eye needs no second model. It looks at what was built and says whether it shows what was said; a "no" goes back to the designer with its reason. Needs pictures, so a window (or one off screen, with your OK).
- **Shapes from pictures:** image-to-3D is far ahead of text-to-3D (LLaMA-Mesh: about 2 good in 17). TripoSR (small, fast, rough, which suits the look) and TRELLIS.2 (better; whether it fits in the 10 GB needs checking); Hunyuan3D's licence excludes the UK. Five steps:
  1. The storyteller writes the picture's prompt from the narration and the scene ("a weathered stone windmill with four canvas sails, side view, plain background, painterly").
  2. A local image model paints it (through ComfyUI, as KTBT's faces are made).
  3. The storyteller looks at the picture: does it show what was said, whole, from a usable angle? If not, it says why and it's painted again. Cheap here; the 3D step is the costly one.
  4. Image-to-3D makes the mesh.
  5. The storyteller looks at it built, in the scene, as the eye: does it read as what was said, its size and place right? A "no" goes back with its reason.

  The image and 3D models take turns with the storyteller in quiet moments, as the shape-maker does now. Nobody waits: the stand-in or the designer's shape appears at once, and the made shape takes its place when it's ready.
- **The world built in front of you:** when a made shape takes a stand-in's place, the change is shown, not hidden: the rough version becomes the real one as you watch, so the world the player describes is visibly being made. How it looks (rising, filling in like paint, drawn in strokes) to be tried in pictures.
- **Surfaces from an image model:** a surface in the language can be a tile painted once ("concrete slabs, cracked") by a local image model, as KTBT's faces are made, and repeated.

## Opening the engine: the model decides, code only builds

The golden rules say the player can narrate anything. The engine mostly doesn't let them: the designer is open (any thing, as families and parts with the model's numbers), but the rest is menus and readers.
- **Menus:** the model picks from fixed lists (eight sceneries, twelve road pieces, four ways of travelling, the place types, five weathers, two ways of moving). Anything off the menu becomes the nearest item, quietly: concrete becomes a moor, a hairpin a gentle bend, a helicopter following us a helicopter parked by the road.
- **Readers:** word lists where code reads the narration itself (what's a stop, a leaving, a place, a thing that flies, a part of the way), each added when the 8B model got something wrong. Each night adds more, and each only knows the words it was given.

**The rule from now on:** code owns primitives, the model owns content. Primitives are what any world needs and no narration names: shapes and parts, a surface (colour, roughness, a pattern and its scale), scattering (what, how thick, where), a path through space (still, circling, along a line, keeping pace, spinning; height and speed), how sharply the road turns and climbs, light and sky. Content is everything else, and the model gives it as numbers and words for those primitives: what concrete looks like, how tall a wall is, which things fly, whether "we stop at the lighthouse" arrives. Code keeps only safety limits (it fits, it can be built, it doesn't loop the road onto itself), never taste. A menu stays only as examples in the prompt.

**Moving onto the language** (each step benched before and after, nothing worse): the journey and the places are rewritten as things written in it, so today's road pieces, sceneries, place types, weathers and families become examples the prompt shows, not code. Readers go the same way: whether a narration stops, leaves or arrives is the model's answer about the sentence (small focused questions, two askings agreeing where it matters), and the word lists become bench expectations, not game code.

*Costs, accepted under the golden rules:* more asks a narration (hidden by the journey, as now), and a while where the bench may dip before the questions are tuned. Tests stay repeatable: the fake AI answers the new questions as it answers the old.

## Your playtest: what to look at in the window

Everything below has only been checked headless. It needs you (or a window, with your OK), with the live model. Anything that looks wrong becomes a step above.
- **Things the kit lacks, designed and built,** at places and on journeys; and the wait for each new design (4 to 15 s on llama3.1:8b; again on qwen3.5:9b).
- **Things passed on the way:** a graveyard, a flock and deer. Do they go in the right part of the journey (crows were over the bridge, not the woods)? Do the graveyard's headstones read as headstones (they came out as stone crags, and the dead yew green)? Their live run waits for a quiet card (KTBT's autoplay had it).
- **New kinds of place:** the castle, the harbour town, the monastery, the city square and the stilt village (`tools/play_try.gd` has all five).
- **Many things named at once:** up to 5 stand-ins a narration are designed now. If the wait drags, design the first few before the place is laid out and the rest while you ride in.
- **A visit that brings things:** "we sit on a bench by the stables, beside a small fire" adds the bench and the fire by the stables. Do they stand sensibly, and rise as you come?
- **Visiting a person:** they're designed now (a still figure, an upright creature). People who talk and move are Stage 3.
- **Moods:** eerie, cheerful and bleak light and mist, and an eerie or bleak wood's dead trees.
- **Round 7 of the designs in pictures** (`python tools/compose_try.py --round r7 --shots-only`, a window off screen): the three-headed dog, the windmill, the airship, the gallows and the graveyard. Also how often the proportions check asks again (each retry costs a few seconds).

## Later: M11, tell any story

The storyteller designs whatever the kit hasn't got, and code builds it (the golden rules below). Left, when play or the reports show it matters:

**Watch for** (in play, and in autoplay once the engine is open)
- **Things the designer turns away:** a torch on a hill was "not a thing", and a figure in a clearing was designed as a creature (the kit's crate stood in).
- **Seeing a place light up** ("a faint glow appears ... a lantern hung from a tree") is an arrival every time. That's fair, but a long run makes a new clearing every few turns.

**Places**
- **Water you can see across:** a harbour is a jetty by a river, not the sea, and a swamp's water is ponds on the ground. A place on a coast or a lake (the sea to one side, the shore along it).
- **A place's own walls, fences and paths** (a walled town, a castle you arrive inside): places are small and open, and the layout puts things round the road, not inside a wall.
- Things on the water at a place (a floating island on a lake).

**Better designs**
- **Group designs:** better member designs, and a wall or fence as an edge (round a graveyard).
- **Parts of a whole designed as wholes:** the balloon's basket and sandbags were designed as vessels, the basket 10 m aloft on its own. Things the scene lists that hang on another (a basket under a balloon) could go on it, as a thing's parts do.
- **Designs found by meaning** (`KitMeaning`): "a pavilion" should find the tent already designed. This needs a closeness threshold for word against word, measured on the live embedder, as `SURE` was for the kit. A guessed one would merge things that aren't alike.
- **Sails that turn, and other moving parts:** the builder would need to nest moving parts, which the group and size code don't expect yet.

## Golden rules
- We want the player to be able to describe anything, and it happens.
  - AI-generated, low-res, what was asked for is always better than just doing a generic thing.
  - We are much better off building ways to build whatever the player asks for, rather than having a set list of things we know how to do.
  - We can use tricks to give AIs time to do their thing while the game covers for it: waiting for trains, not until the next corner, etc.
  - And Claude AI can help us do it all based on AI... suggest your ideas towards this goal!


## Issues

**Kit gaps** (stand-ins for now; more packs if they matter):
- **Rowing boat:** a plank box stands in. Quaternius's LowPoly Ship Pack may have one.
- **Train:** only seen from inside (plain boxes). Quaternius's train pack may have one.
- **Carriage and horses:** the farm wagon stands in. Quaternius's animal packs have horses.
- **Waterwheel, chapel bell:** not in the kits; the designer makes them.

**From the bench** (details in [llm-tuning.md](llm-tuning.md#open))
- "...a stone bridge crossed beside a mill" reads as a journey. Leave it.
- "As night approached" sometimes stays at dusk.
- The hovercraft is sometimes a journey, failing the live places test. Give that test a narration that plainly arrives.
- Matching by meaning looks up some words that aren't things ("ahead", "crossed", "take": the end of a phrase after "a"). Harmless (none comes near), but each costs a lookup. Leave it unless it shows.

**Places (M4)**
- Places vary a lot between runs; the layout copes. Leave it unless it shows in play.

**Journeys (M5, M7)**
- Leaving a place with no bridge carries you over the water, with no ferry. Leave it for now.
- The road doesn't draw itself out as the place builds. Leave it.
- About 22 s from the model's answer to arriving. Leave it unless it feels slow.
- Arriving by water or rail, you glide in from the jetty or platform at a carriage's pace. Leave it unless it shows in play.
- An arrival's way of travelling is a guess when the narration doesn't say. Leave it.
- No wind you can hear: when sound comes.
- From up high, the far country is flat and hazy. Leave it until play; then low hills in the distance.
- Things passed stand halfway along, whatever side was said. Next, if play wants it: a side for each.
- A viaduct's valley is hidden from far off. Leave it.

**Canon (M6)**
- Only places and the narrated road are canon; the road between is made afresh going back. Leave it.
- A new session starts on the road from the last place. Leave it.
- One world: a new one replaces the old. Leave it.

**Going round a place (M10)**: tune when play says.
- The walking pace (3.4 m/s), where you stand (3 m out from the thing, on the side you came from), and how close a new thing is before it rises (24 m).
- Walking round things is rough: each thing's a circle, and up to five detours are tried. If walks clip corners or go the long way round, a grid path over the place's footprints.
- A place laid out again (going back) keeps a new thing where it was put, but its trees and bushes can shift a little round it.
- Interiors: "into the inn" stands you at its door (Stage 2).

## Risks

| Risk | Mitigation |
|---|---|
| LLM too slow to hide behind a corner | The journey goes on until the place is built; keyword fallback. |
| The model misreads or makes weak twists | Small focused questions, two askings agreeing where it matters, one retry, a bigger model if the bench says so; the bench measures every change. |
| Kit looks cheap or mismatched | One kit family, one shader pass. |
| What's narrated comes out wrong | The storyteller designs it from primitives; code checks only that it can be built; the eye looks at the result. |
| Layout looks random or cramped | Constraint scoring; places kept small. |

## After the PoC: three stages

Roughly in this order. Stage 2 starts alongside Stage 1's last part.

### Stage 1: Voice narration
- **Always on** (greyed out for now): narration taken whenever you speak, ended by a pause. Hard parts: narration pauses mid-thought, and the microphone will hear the game's sound. Build it once push to talk has been used a while, with the pause's length as a setting.

### Stage 2: Improving the uninhabited world
- **Interiors:** going inside a building when it's narrated ("into the inn").
- **Variations of the kit's own pieces:** ruined, overgrown, burnt, abandoned; size, age, colour. Buildings become generators whose settings the model chooses.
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
