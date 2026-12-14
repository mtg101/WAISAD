# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **The order:** the golden rules, what to do next, the specialised AIs, what the language must manage, your basic test, the game teaching itself, the risks, [the three stages](#after-the-poc-three-stages) and the open questions.

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after. An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Each thing is made from a picture: the storyteller writes the picture's prompt, a local image model paints it, the storyteller checks it, and image-to-3D makes the shape. Until a made shape comes, its block or design stands in, so nobody waits.

1. **A bigger storyteller tried: Qwen3.5-35B-A3B** (mixture of experts: 35B in all, about 3B used a word), against `qwen3.5:9b`. Set up: llama.cpp's `llama-server` keeps its experts in the PC's memory and the rest on the card (3.9 GB measured, against the 9B's 6½), which Ollama can't do; the try-out tools take `--model llama:<label>` (`tools/llama_server.py`; setup in [toolchain](toolchain.md#setting-up)). **Run when you choose** (a night: the card, processor and memory all busy):
   1. **Faster first:** it writes only about 10 tokens a second ([llm-tuning](llm-tuning.md#where-it-stands)); try fewer of its 40 layers' experts off the card (`--n-cpu-moe` below 40, into the card's free 6 GB), timed on a few narrations.
   2. **On paper:** `python tools/llama_server.py serve`, then `language_try.py --draft d19 --seeds 4 --model llama:qwen3.5-35b-a3b` (the 9B: 202 of 248) and `understanding_try.py --model llama:qwen3.5-35b-a3b` (the 9B: 75% on what happens, 89% on where the traveller ends; Claude 96% on both), then `llama_server.py stats`. Logged: seconds an answer, prompt time, tokens a second, peak card and PC memory. The model's 22 GB file is mapped, so Windows counts only about 10 GB of it as in use: watch for paging to disk too, not just that figure.
   3. **The eye, same night:** `scene_try.py compare --label s2 --against s1 --eye-model llama:qwen3.5-35b-a3b` against Claude's blind 41 to 12 (Gemma 4: 5 to 1, 56 unsure). Little expected.
   4. **If it clearly wins on paper:** it becomes the overnight labeller and teacher ([our own storyteller, trained](#specialised-ais-to-try)), with no change to play.
   5. **Only then, live:** in the game with Klein and TripoSR running, measuring the processor, card and memory and any stutter; a full answer may take ~15 s against the 9B's 4 to 9 s, and the player mustn't wait. The game would talk to `llama-server` from `scripts/llm/` (a step towards NobodyWho).
   - Won't fix what comes from the engine's own categories (leaving against travelling on).
2. **Things made from pictures** (the agreed pipeline), in the new game (F5 "Play: scenes from the language (new)"):
   1. **The PC kept smooth:** with the game making things (14 Dec), the card reached 11.8 of 12 GB at 100% while Klein painted beside Qwen: too full, stutter likely. Klein is already let go after each picture; try Qwen and Klein never on the card together, or painting only while the player isn't narrating; measured by the card log and by watching video at the same time. If it can't be gentle enough, things are made ahead (overnight, or while the game's idle) and kept. Heavy try-outs run overnight or when asked.
   2. **The try-out on all 62 sentences** (`tools/made_try.py`, TripoSR first):
      - Qwen's check of each picture (whole, plain background, shows what was said), measured against Claude's on the same pictures before a "no" paints it again.
      - The scenes with made shapes judged blind by Claude against the designs' round: only 9 of s11's scenes share a thing's words with the m2 pictures, so paint from s11's own answers (or a fresh round) first.
      - Which way a made shape faces: the picture's three-quarter view may turn it against the answer's facing; checked in the pictures.
      - TRELLIS.2 (better, tight on 12 GB) and Stable Fast 3D tried against TripoSR if it isn't good enough.
   3. **In the game, measured live:** what's said never waiting on painting (the storyteller's reading times while Klein paints, over a longer ride than the first 4 sentences), and from said to made faster than 1 to 3½ minutes. Scattered things made too, once a made shape can be given a size (the answer gives scatter none). A kept shape is used for its words for good: a poor one should be made again (when the eye says so).
   4. **Seen being made:** the change shown as it happens (rising, filling in like paint), not a swap; tried in pictures.
   5. **The eye in the scene:** the storyteller looks at the made thing where it stands (does it read as what was said, its size and place right?), once a local eye is shown to agree with Claude.
3. **Your basic test** (what to look at: [below](#your-basic-test-what-to-look-at)): narrate a few things, ride, stop, watch the made shapes arrive, and say what looks wrong. What you find comes before the rest.
4. **The scene right** (judged by pictures of the 62 test sentences, blind, as now):
   - **What the answer leaves out or misplaces:** a walled town is still two lengths of wall, a doorway stands inside the inn, "on a ridge" is 45 m in the air; "over the bridge and on along the river" gave a 50 m bridge as the way and no river, and the bridge stopped at was 10 m tall and 2 m long. One at a time, each with paper checks of its own. Things said to be on the right still go left about 1 time in 3.
   - **The same ground kept the same:** the storyteller isn't told the ground so far (a side it says nothing of keeps its ground, but said again, grass may come back another green). Tell it, measured over two narrations in a row.
   - **Busy scenes full:** a town or a market shows one or two shapes.
   - **Small far things:** a hawk or geese far off are specks.
   - **What the traveller rides** (camels, a pony, a barge): drawn as a design it spoilt most pictures; try again with made shapes.
   - **The stand-in designs:** a third have parts floating loose (a lighthouse's top, a hut's roof), and tall things often come out lying flat: the design is told the size as "width, depth, height" but writes its parts as length, height, width. Say the size in words; measured, if designs stay the first thing seen.
5. **The rest of the game brought over:** looking round, voice, suggestions and the dashboard; then the old game's code goes and the new one is the main scene.

A separate Claude checks each change against the golden rules.

**Small things left over:**
- The ride carried to the next sentence reads oddly ("travelling horse-drawn carriage").

## Specialised AIs to try

Beyond the ones in use and the two in [Do next](#do-next-in-order) (the bigger storyteller and the picture pipeline), each measured against what we have:
- **An eye in the game, local:** something on this PC that looks at what was built and says whether it shows what was said, a "no" going back with its reason. Qwen and Gemma 4 can't yet tell a better picture from a worse (13 Dec); a stronger local eye, or Qwen trained on Claude's verdicts, would do. With one, a few made shapes per thing could be tried and the best kept.
- **Surfaces from an image model:** a surface in the language can be a tile painted once ("concrete slabs, cracked") by the same image model, and repeated.
- **Our own storyteller, trained** (not yet): the blind Claude reader labels thousands of narrations (the nights' 5,000 and fresh ones: what each makes happen, what's here, what's only mentioned), and `qwen3.5:9b` is fine-tuned on them (LoRA, on this PC). The gap to close: 89% against 96% on where the traveller ends up. Later, retrained overnight: a bigger local model (Qwen3.5-35B-A3B, if it wins its try-out in [Do next](#do-next-in-order)) labels the day's narrations, `qwen3.5:9b` is retrained on them, and kept only if it does better on a fixed exam labelled by Claude and never trained on.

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
- **The storyteller retrained overnight** (in [specialised AIs](#specialised-ais-to-try)): a bigger local model (Qwen3.5-35B-A3B, if it wins its try-out) labels the night's narrations, the storyteller is retrained on them, and kept only if it does better on a fixed exam.
- **Made things kept and found again:** what's designed or made from a picture is kept in the world, and found by meaning next time ("a pavilion" finds the tent already made), at a closeness measured on the live embedder, never guessed.

## Risks

| Risk | Mitigation |
|---|---|
| The 9B model can't write the language well enough | It gets 81% on paper (Gemma 4 12B 84% when last run, on draft 14; blind Claude all): better asking first, a bigger model split between the card and the PC's memory (Qwen3.5-35B-A3B, being tried), then our own trained storyteller. |
| A bigger storyteller too slow to play with | Qwen3.5-35B-A3B writes about 10 tokens a second split across card and memory (a full answer ~30 s, against the 9B's 4 to 9 s): more of it kept on the card; else it teaches overnight and the 9B plays. |
| Making things overwhelms the PC | The card filled (11.8 of 12 GB) while pictures were painted beside the storyteller, and video stuttered: one model on the card at a time, the processor's share watched too, things made ahead (overnight or while idle) and kept if it can't be gentle enough. |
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
