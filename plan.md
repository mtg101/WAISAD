# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **The order:** the golden rules, what to do next, the specialised AIs, what the language must manage, your basic test, the game teaching itself, the risks, [the three stages](#after-the-poc-three-stages) and the open questions.

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only draws shapes.

1. **Into the game:** a first version plays (F5 "Play: scenes from the language (new)").
   - **A new scene drops a frame** (about 20 ms to draw, from 70): off the main thread if it's noticed (the drawer's kept triangles then need a lock).
2. **Your basic test** (what to look at: [below](#your-basic-test-what-to-look-at)): narrate a few things, ride, stop, and say what looks wrong. What you find comes before better pictures.
3. **Better pictures** (now about 3 out of 10). Judged by pictures of the 62 test sentences, each round put beside the last and judged blind by Claude (which is better, and marks out of 10).
   - **Things that look like themselves:** better since the AI says each thing's parts in words first, but a design is still a sleigh one time and a blob the next (round parts laid on their side fixed in the asking: 109 to 63 of about 400, 13 Dec; a horse's legs still lie down sometimes). Try: a few designs per thing, the best kept.
   - **What the answer leaves out or misplaces:** a walled town is still two lengths of wall, a doorway stands inside the inn, "on a ridge" is 45 m in the air, a windmill said to be on the right is put on the left; "over the bridge and on along the river" gave a 50 m bridge as the way and no river, and the bridge stopped at was 10 m tall and 2 m long (13 Dec, live). Drafts 16 to 18 (more ground in view, the things' own description) made no difference judged blind against a control, so the game stays on draft 15; the next try should be at one of these misplacings, not the whole picture.
   - **The same ground kept the same:** the storyteller isn't told the ground so far (a side it says nothing of keeps its ground, but said again, grass may come back another green). Tell it, measured over two narrations in a row.
   - **Busy scenes full:** a town or a market shows one or two shapes.
   - **Small far things:** a hawk or geese far off are specks.
   - **What the traveller rides** (camels, a pony, a barge): drawn, it spoilt most pictures (a lump beside everything); try again once designs look like themselves.
   - Keep going while the score climbs; stop when most pictures clearly show their sentence.
4. **The rest of the game brought over:** looking round, voice, suggestions and the dashboard; then the old game's code goes and the new one is the main scene.

A separate Claude checks each change against the golden rules.

**Small things left over:**
- The ride carried to the next sentence reads oddly ("travelling horse-drawn carriage").
- In the old game, a stop on the road should halt the journey without building a new place.

## Specialised AIs to try

Each measured against what we have, as `tools/understanding_try.py` measured the storyteller.
- **An eye in the game:** something that looks at what was built and says whether it shows what was said, a "no" going back with its reason. Qwen and Gemma 4 can't yet tell a better picture from a worse (13 Dec; Claude can, but isn't local); a stronger local eye, or Qwen trained on Claude's verdicts, would do.
- **Shapes from pictures:** image-to-3D is far ahead of text-to-3D (LLaMA-Mesh: about 2 good in 17). TripoSR (small, fast, rough, which suits the look) and TRELLIS.2 (better; whether it fits on the 12 GB card, taking turns with the storyteller, needs checking); Hunyuan3D's licence excludes the UK. Five steps:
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

Narrations for the language's try (`data/language_narrations.json`) and, later, the bench, each written fresh. Each one is something the engine can't do today, and none should need code of its own.
- **Ground:** "the ground either side of the road is paved with concrete, not a sign of green in sight"; cobbled streets; a flagstone square; sand, mud, snow, ash.
- **Movement:** "a helicopter follows us for a while"; "we pass under a low flying helicopter"; geese crossing the sky; a hawk circling high above.
- **The road:** a hairpin bend up a hillside; a switchback; a long straight.
- **Sky and weather:** snow falling; a sandstorm; an ash-grey sky.
- **Places:** a harbour on the sea, the shore along one side; a town by a lake; a walled town, and a castle you arrive inside; a floating island on a lake; paths and fences.
- **Things:** a balloon with its basket hanging under it (not designed as two things, the basket aloft on its own); sails and rotors that turn; a graveyard with a wall round it; a river lock.

## Your basic test: what to look at

In the new game (F5 "Play: scenes from the language (new)"), with the live model. Anything that looks wrong becomes a step above.
- **Does it show what you said?** Things, ground, the way, the light and weather, each narration in turn.
- **The wait:** how long from saying it to seeing it. Does the riding hide it?
- **Blocks becoming shapes:** does it read as the world being made, or as things popping?
- **The ride:** the way going on when you say nothing, scenes joining up, a stop halting where you said.
- **What the language must manage** (the list above), when you want to push it.

## The game teaching itself

The aim: autoplay overnight is the teacher. It plays, and by morning the game is better and the report says what it learned and what it couldn't. No more nights until the engine is open: four nights' fixes were mostly new words in lists. Now what it learns goes into the model, not the code:
- **The storyteller retrained overnight** (in [specialised AIs](#specialised-ais-to-try)): a bigger local model labels the night's narrations, the storyteller is retrained on them, and kept only if it does better on a fixed exam.
- **Made things kept and found again:** what's designed or made from a picture is kept in the world, and found by meaning next time ("a pavilion" finds the tent already made), at a closeness measured on the live embedder, never guessed.

## Risks

| Risk | Mitigation |
|---|---|
| The 9B model can't write the language well enough | It gets 81% on paper (Gemma 4 12B 89%, blind Claude all): better asking first, then our own trained storyteller, or a bigger model taking turns on the card. |
| The model misreads | Its own-words reading first (on paper it's worth it for Qwen: 68 against 59 of 92); measured before and after every change; better asking or training, never a rule in code. |
| What's narrated comes out wrong | Rough first, then better: designed, then made from a picture; the eye looks at the result; code checks only that it can be built. |
| Too slow to hide | The journey goes on until the place is built; things appear as stand-ins at once and are made better in view. |
| Too long a reply for the context | The language kept short, and its guide in the prompt: about 1,200 characters an answer since, none running out. |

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
