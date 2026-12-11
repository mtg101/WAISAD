# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **The order:** the golden rules, what to do next, the specialised AIs, what the language must manage, the playtest, the game teaching itself, the risks, and [the three stages](#after-the-poc-three-stages).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess.

## Do next, in order

Each step is one sitting of work, none needs a window, and each ends with the tests and, where the AI is involved, a measure of the model.

1. **One way to describe anything: on paper.** One small language the storyteller writes everything in, in primitives only (golden rule 3), and one builder that builds whatever's written in it. The ground is a surface with things scattered on it; a helicopter that follows us is a shape on a path that keeps pace; a hairpin is the traveller's path; snow is particles and a white surface. The storyteller reads the whole narration at once and writes what it makes happen: the traveller's movement, what's there and where. Tried headless with `qwen3.5:9b` on narrations the engine can't do today, written fresh (the list in [what the language must manage](#what-the-language-must-manage)): what it writes for each, beside what a blind Claude reader writes, and could one builder build all of it? The first draft is tried (llm-tuning.md): Blind Claude passes every check; Qwen passes 20 of 32 with its own-words reading first and 16 without, ignoring the "ends" check that the draft never defined. Next: a second draft that defines "at a place" and "on the way", is short enough to stay under the context (surfaces by name, defaults left out) and keeps the reading. Then the real misses get looked at again: things that fly built on the ground, the only-mentioned built, the formation and ring arrangements. Then could one builder build all of it?
2. **Onto the language, a piece at a time:** a stretch of journey first, then a place. Today's road pieces, sceneries, place types, weathers and families become examples the prompt shows, not code; the readers (whether a narration stops, leaves or arrives) become the model's answer about the sentence, and their word lists bench expectations. Each piece measured before and after, and the old code it replaces deleted in the same change (files, functions, lists, their tests and their docs), never left beside the new. Each deletion takes its rows out of [audit.md](audit.md) and its lists out of the register (`python tools/list_check.py --shrink`); done when both are empty. Accepted, under the golden rules: more asks a narration (hidden by the journey), and a while where the scores may dip. Tests stay repeatable: the fake AI answers the new questions as it did the old.
3. **Your playtest** (the list below), once the engine is open enough to be worth looking at.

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

Once the engine is open. It needs you (or a window, with your OK), with the live model. Anything that looks wrong becomes a step above.
- **What the language must manage** (the list above), narrated and ridden through: does each look like what was said?
- **The wait:** how long from saying it to seeing it, at a place and on the road. Does the journey hide it?
- **The world built in front of you:** stand-ins becoming made shapes as you watch. Does it read as the world being made, or as things popping?
- **Looking round:** riding and at a place, with the right stick.

## The game teaching itself

The aim: autoplay overnight is the teacher. It plays, and by morning the game is better and the report says what it learned and what it couldn't. No more nights until the engine is open: four nights' fixes were mostly new words in lists. Now what it learns goes into the model, not the code:
- **The storyteller retrained overnight** (in [specialised AIs](#specialised-ais-to-try)): a bigger local model labels the night's narrations, the storyteller is retrained on them, and kept only if it does better on a fixed exam.
- **Made things kept and found again:** what's designed or made from a picture is kept in the world, and found by meaning next time ("a pavilion" finds the tent already made), at a closeness measured on the live embedder, never guessed.

## Risks

| Risk | Mitigation |
|---|---|
| The 9B model can't write the language well | The paper try finds out first; then our own trained storyteller, or a bigger model taking turns on the card. |
| The model misreads | Its own-words reading first, if the paper try shows it's worth the time; measured before and after every change; better asking or training, never a rule in code. |
| What's narrated comes out wrong | Rough first, then better: designed, then made from a picture; the eye looks at the result; code checks only that it can be built. |
| Too slow to hide | The journey goes on until the place is built; things appear as stand-ins at once and are made better in view. |
| Too long a reply for the context | The language kept short: surfaces by name, defaults left out (the paper try's runaways hit 4,096 tokens). |

## After the PoC: three stages

Roughly in this order. Stage 2 starts alongside Stage 1's last part. Everything in them is narrated and written in the language: a new stage adds what the language can say, never code for one kind of content.

### Stage 1: Voice narration
- **Always on** (greyed out for now): narration taken whenever you speak, ended by a pause. Hard parts: narration pauses mid-thought, and the microphone will hear the game's sound. Build it once push to talk has been used a while, with the pause's length as a setting.

### Stage 2: Improving the uninhabited world
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place.
- **Time passing:** a narration that spans a night or a season, and the world showing it.
- **Payoffs:** a hand-drawn map, a storybook.
- **Sound:** the world's (wind, birds, rain, water), the journey's (hooves, oars, rails), and music you can narrate, written in the language like everything else.
- **Other views** (first person stays the default): third person behind the carriage; second person, an onlooker at the place watching you arrive. Both need the carriage and the traveller made.

### Stage 3: Adding NPCs
- **People in places:** the people a narration puts there, as LLM agents with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices.
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.

### Whenever it's needed
- **NobodyWho** (llama.cpp inside Godot) instead of Ollama.
- **Releases**, once there's a way to ship or point at the model.

## Open questions (from the concept)

- Is there a goal: creative toy, storytelling game, or a journey with a destination?
- How will narrating and speaking to someone be told apart once people exist?
