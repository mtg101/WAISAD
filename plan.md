# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **The order:** the golden rules, what to do next, the specialised AIs, what the language must manage, the playtest, the game teaching itself, the issues, the risks, and [the three stages](#after-the-poc-three-stages).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess.

## Do next, in order

Each step is one sitting of work, none needs a window, and each ends with the tests and, where the AI is involved, a measure of the model.

1. **One way to describe anything: on paper.** One small language the storyteller writes everything in, in primitives only (golden rule 3), and one builder that builds whatever's written in it. The ground is a surface with things scattered on it; a helicopter that follows us is a shape on a path that keeps pace; a hairpin is the traveller's path; snow is particles and a white surface. The storyteller reads the whole narration at once and writes what it makes happen: the traveller's movement, what's there and where. Tried headless with `qwen3.5:9b` on narrations the engine can't do today, written fresh (the list in [what the language must manage](#what-the-language-must-manage)): what it writes for each, beside what a blind Claude reader writes, and could one builder build all of it? With and without its own-words reading first, weighing the time.
2. **The audit: what goes.** Every menu, word list and rule in the code (about 80 lists and a dozen enums), against the language and the [golden rules](golden-rules.md): the primitives it needs, and the content the model now writes, which the move takes out. And a check that keeps it so: a test that fails on a new word list in game code (outside the prompts), today's lists on a register that may only shrink.
3. **Onto the language, a piece at a time:** a stretch of journey first, then a place. Today's road pieces, sceneries, place types, weathers and families become examples the prompt shows, not code; the readers (whether a narration stops, leaves or arrives) become the model's answer about the sentence, and their word lists bench expectations. Each piece measured before and after. Accepted, under the golden rules: more asks a narration (hidden by the journey), and a while where the scores may dip. Tests stay repeatable: the fake AI answers the new questions as it did the old.
4. **Your playtest** (the list below), once the engine is open enough to be worth looking at.

## Specialised AIs to try

Each measured against what we have, as `tools/understanding_try.py` measured the storyteller.
- **The storyteller as the eye:** `qwen3.5:9b` reads images, so the eye needs no second model. It looks at what was built and says whether it shows what was said; a "no" goes back with its reason. Needs pictures, so a window (or one off screen, with your OK).
- **Shapes from pictures:** image-to-3D is far ahead of text-to-3D (LLaMA-Mesh: about 2 good in 17). TripoSR (small, fast, rough, which suits the look) and TRELLIS.2 (better; whether it fits in the 10 GB needs checking); Hunyuan3D's licence excludes the UK. Five steps:
  1. The storyteller writes the picture's prompt from the narration and the scene ("a weathered stone windmill with four canvas sails, side view, plain background, painterly").
  2. A local image model paints it (through ComfyUI, as KTBT's faces are made).
  3. The storyteller looks at the picture: does it show what was said, whole, from a usable angle? If not, it says why and it's painted again. Cheap here; the 3D step is the costly one.
  4. Image-to-3D makes the mesh.
  5. The storyteller looks at it built, in the scene, as the eye: does it read as what was said, its size and place right?

  The image and 3D models take turns with the storyteller in quiet moments, as the shape-maker does now. Nobody waits: the stand-in or the designer's shape appears at once, and the made shape takes its place when it's ready. The kit's gaps (the rowing boat, the train, the carriage and horses) are made this way too.
- **The world built in front of you:** when a made shape takes a stand-in's place, the change is shown, not hidden: the rough version becomes the real one as you watch, so the world the player describes is visibly being made. How it looks (rising, filling in like paint, drawn in strokes) to be tried in pictures. Whole places still build out of sight, round the corner.
- **Surfaces from an image model:** a surface in the language can be a tile painted once ("concrete slabs, cracked") by the same image model, and repeated.
- **Our own storyteller, trained** (not yet): the blind Claude reader labels thousands of narrations (the nights' 5,000 and fresh ones: what each makes happen, what's here, what's only mentioned), and `qwen3.5:9b` is fine-tuned on them (LoRA, on this PC). The gap to close: 89% against 96% on where the traveller ends up. Later, retrained overnight: a bigger local model, given the whole card (or the RAM, slowly), labels the day's narrations, `qwen3.5:9b` is retrained on them, and kept only if it does better on a fixed exam labelled by Claude and never trained on.

## What the language must manage

Narrations for the paper try and, later, the bench, each written fresh. Each one is something the engine can't do today, and none should need code of its own.
- **Ground:** "the ground either side of the road is paved with concrete, not a sign of green in sight"; cobbled streets; a flagstone square; sand, mud, snow, ash.
- **Movement:** "a helicopter follows us for a while"; "we pass under a low flying helicopter"; geese crossing the sky; a hawk circling high above.
- **The road:** a hairpin bend up a hillside; a switchback; a long straight.
- **Sky and weather:** snow falling; a sandstorm; an ash-grey sky.
- **Places:** a harbour on the sea, the shore along one side; a town by a lake; a walled town, and a castle you arrive inside; a floating island on a lake; paths and fences.
- **Things:** a balloon with its basket hanging under it (not designed as two things, the basket aloft on its own); sails and rotors that turn; a graveyard with a wall round it; a river lock.

## Your playtest: what to look at in the window

It needs you (or a window, with your OK), with the live model. Anything that looks wrong becomes a step above.
- **Things the kit lacks, designed and built,** at places and on journeys, and the wait for each.
- **Things passed on the way:** a graveyard, a flock and deer. In the right part of the journey? Do headstones read as headstones?
- **Kinds of place:** a castle, a harbour town, a monastery, a city square, a stilt village (`tools/play_try.gd` has these).
- **Many things named at once:** if the wait drags, design the first few before the place is laid out and the rest while you ride in.
- **A visit that brings things:** "we sit on a bench by the stables, beside a small fire". Do they stand sensibly, and rise as you come?
- **Visiting a person:** a still figure or an upright creature. People who talk and move are Stage 3.
- **Moods:** eerie, cheerful and bleak light and mist.
- **Designs in pictures** (`python tools/compose_try.py --round r7 --shots-only`, a window off screen): the three-headed dog, the windmill, the airship, the gallows and the graveyard.

## The game teaching itself

The aim: autoplay overnight is the teacher. It plays, the game learns, and the morning report says what it learned and what it couldn't. No more nights until the engine is open: four nights' fixes were mostly new words in lists. Guards: keep only what passes (or two askings agree), measured before and after.
- **Families as data the AI writes:** a kind that keeps failing gets a recipe (parts with numbers) the AI writes and the world keeps, not shape code.
- **A lesson told with its fault:** shown only told with what the first try got wrong ("last time this was read as arriving, but it was only a stop"), and only if the bench (`--lessons`) says that helps.
- **Designs found by meaning** (`KitMeaning`): "a pavilion" should find the tent already designed. Needs a closeness threshold for word against word, measured on the live embedder; a guessed one would merge things that aren't alike.
- **Watch for:** things the designer turns away (a torch on a hill was "not a thing"), and places made from a light seen ("a faint glow ... a lantern hung from a tree" is an arrival every time).

## Issues

**Journeys**
- Leaving a place with no bridge carries you over the water, with no ferry. Leave it for now.
- The road doesn't draw itself out as the place builds. Leave it.
- About 22 s from the model's answer to arriving. Leave it unless it feels slow.
- Arriving by water or rail, you glide in from the jetty or platform at a carriage's pace. Leave it unless it shows in play.
- From up high, the far country is flat and hazy. Leave it until play; then low hills in the distance.
- A viaduct's valley is hidden from far off. Leave it.
- No wind you can hear: when sound comes.

**Canon**
- Only places and the narrated road are canon; the road between is made afresh going back. Leave it.
- A new session starts on the road from the last place. Leave it.
- One world: a new one replaces the old. Leave it.

**Going round a place**: tune when play says.
- The walking pace (3.4 m/s), where you stand (3 m out from the thing, on the side you came from), and how close a new thing is before it rises (24 m).
- Walking round things is rough: each thing's a circle, and up to five detours are tried. If walks clip corners or go the long way round, a grid path over the place's footprints.
- A place laid out again (going back) keeps a new thing where it was put, but its trees and bushes can shift a little round it.

## Risks

| Risk | Mitigation |
|---|---|
| The 9B model can't write the language well | The paper try finds out first; then our own trained storyteller, or a bigger model taking turns on the card. |
| The model misreads | Its own-words reading first, two askings agreeing where it matters, one retry; measured before and after every change. |
| What's narrated comes out wrong | Rough first, then better: designed, then made from a picture; the eye looks at the result; code checks only that it can be built. |
| Too slow to hide | The journey goes on until the place is built; things appear as stand-ins at once and are made better in view. |
| Layout looks random or cramped | Constraint scoring; places kept small. |

## After the PoC: three stages

Roughly in this order. Stage 2 starts alongside Stage 1's last part.

### Stage 1: Voice narration
- **Always on** (greyed out for now): narration taken whenever you speak, ended by a pause. Hard parts: narration pauses mid-thought, and the microphone will hear the game's sound. Build it once push to talk has been used a while, with the pause's length as a setting.

### Stage 2: Improving the uninhabited world
- **Interiors:** going inside a building when it's narrated ("into the inn" takes you in, not to its door).
- **Variations of what's built:** ruined, overgrown, burnt, abandoned; size, age, colour, as the model's settings.
- **Wilderness, events, time passing, thresholds.**
- **Payoffs:** a hand-drawn map, a storybook.
- **Looking round from the keyboard:** sort out typing against controls first.
- **Sound:** the world's (wind, birds, rain, water), the journey's (hooves, oars, rails), and music you can narrate.
- **Other views** (first person stays the default): third person behind the carriage; second person, an onlooker at the place watching you arrive. Both need the carriage and the traveller made.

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
