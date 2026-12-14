# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **The order:** the golden rules, what to do next, the specialised AIs, what the language must manage, your basic test, the game teaching itself, the risks, [the three stages](#after-the-poc-three-stages) and the open questions.

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Each thing is made from a picture: the storyteller writes the picture's prompt, a local image model paints it, the storyteller checks it, and image-to-3D makes the shape. Until a made shape comes, its block or design stands in, so nobody waits.

1. **Two readers checking each other** (the hard question: what the narration makes happen): the 9B, asked the movement question on its own (its reading first: without it, a coin toss), and the **meaning reader**, a tiny classifier on embeddinggemma's meanings trained on Claude's labels (`tools/meaning_reader.py`, milliseconds, no room on the card). They work nothing alike, so they go wrong in different places: on the first try, where they agreed (31 of 47) the 9B was right every time; where they didn't, it was right 5 times in 16. Agreed, it goes; not, a second look.
   - **Tonight (proper, three seeds):** every way of asking on the 9B and the 4B (`tools/hard_questions_night.py`: plain, alone, the yes or no, with thinking); then scored together: agreed, the 9B's answer; not, the 9B thinking's (thinking takes about 30 s, so only on the ones they disagree on).
   - **Kept if** the pair beats the 9B alone by at least 8 points on what happens over three seeds.
   - **Then in the game, the quickest version** (rule 9): the meaning reader's numbers saved for the game, which already asks embeddinggemma, and its sum done in GDScript. The scene is drawn at once from the 9B; if the meaning reader disagrees, the traveller eases off (built: `SceneRide.unsure`, today set by `--right`'s queue; to be set by the disagreement) and the 9B thinks again in the background, the scene put right in view if it changes its mind (`--right`'s machinery, with the same model, no second one loaded). Stops when it plays end to end; then your test.
   - **Then better, an evening each, kept only if the pair gains at least 5 points:**
     - more labels for the meaning reader (it has 1,283; Claude labels more of the 8,000 logged);
     - the 3 labelled narrations nearest in meaning shown to the 9B as worked examples (the old lessons leaked their time of day: measured for that too);
     - the story so far (the last two narrations) in the asking.
2. **Our own reader, trained** (the model learns our language, not just reads a prompt about it): golden rule 4's "or its training".
   - **The first pass, the night of 14 Dec** (rule 9: the quickest whole, before any of the below is done properly): the 4B, LoRA on 1,283 narrations from the old autoplays labelled blind by Claude (`tools/reader_data.py`, `tools/reader_train.py`), the rarer movements repeated; examined in Python before and after (no Ollama yet). What it shows decides what the rest of this step does first, and whether the trained 4B becomes the second look where the two readers disagree (quicker than thinking, and it fits beside the 9B).
   - **Explained:** a page for Russell, written beside the first pass's results: what training a model is, LoRA (small add-on weights trained on top of a model left as it is, so it fits on this PC), what can go wrong (it learns the training's mistakes, or forgets other things), and how we'd know.
   - **What it learns first:** the hard questions only (what happens, somewhere new, the place), a narrow job a small model can learn well; the whole language later, if that works.
   - **What it learns from:**
     - Claude's blind readings of many narrations (the nights' 5,000 and fresh ones): Claude labels them while we build; the game itself never calls Claude;
     - made by construction: the answer chosen first (stops at a mill; rides on past one; leaves the inn), then a model writes narrations of it in many voices, the answer said indirectly (as players do: "after leaving the village"), so each one's answer is known; ones a second reader disagrees with are the hard cases, kept for Russell or Claude to settle, not dropped;
     - Russell's own narrations, and his corrections in playtests;
     - never the test narrations, nor anything written from them (the exam stays unseen).
   - **Claude's part:** labelling the training narrations, marking the exam, and checking a sample of the made ones.
   - **How:** QLoRA (training on the 4-bit model, to fit 12 GB) with a tool such as Unsloth, overnight on this PC; the 4B first (quick to train, and fast to ask), then the 9B if it pays; the result into Ollama as a model of its own, beside the 9B (which also reads pictures: a text-only training may break that).
     - First a smoke test of a few steps: Qwen 3.5 is a hybrid model, and the training tools may not handle it yet (on Windows, WSL2 if native fails).
     - The asking in training and in play the same, thinking off in both.
   - **The exam:** the understanding test and the language's sentences, never trained on, three seeds; against the untrained 9B (75% on what happens), the best of the step above, and Claude's 96%.
   - **Stops after two nights:** kept if it beats both by at least 8 points on what happens (the trained reader answers the same each time, so its one answer against the others' three seeds), and is no worse at the rest; else what was learned goes in the devlog and we stop.
3. **The storyteller's reading spoken** (for playtesting): built, untried by ear: Kokoro on the processor says each scene's reading a sentence at a time (`--mute` for none). Left: hear it in a play, and its speed with the processor free (14 Dec, beside the 35B: about 2½ s a sentence, a bit slower than it speaks); stops when it's heard over a ride without lagging behind the scenes.
4. **Things made from pictures** (the agreed pipeline), in the new game (F5 "Play: scenes from the language (new)"):
   1. **The PC kept smooth:** with the game making things (14 Dec), the card reached 11.8 of 12 GB at 100% while Klein painted beside Qwen: too full, stutter likely. Klein is already let go after each picture; try Qwen and Klein never on the card together, or painting only while the player isn't narrating; measured by the card log and by watching video at the same time. If it can't be gentle enough, things are made ahead (overnight, or while the game's idle) and kept. Heavy try-outs run overnight or when asked.
   2. **The try-out on all 62 sentences** (`tools/made_try.py`, TripoSR first; two nights at most, then what's learned decides):
      - Qwen's check of each picture (whole, plain background, shows what was said), measured against Claude's on the same pictures before a "no" paints it again.
      - The scenes with made shapes judged blind by Claude against the designs' round: only 9 of s11's scenes share a thing's words with the m2 pictures, so paint from s11's own answers (or a fresh round) first.
      - Which way a made shape faces: the picture's three-quarter view may turn it against the answer's facing; checked in the pictures.
      - TRELLIS.2 (better, tight on 12 GB) and Stable Fast 3D tried against TripoSR if it isn't good enough.
   3. **In the game, measured live:** what's said never waiting on painting (the storyteller's reading times while Klein paints, over a longer ride than the first 4 sentences), and from said to made faster than 1 to 3½ minutes. Scattered things made too, once a made shape can be given a size (the answer gives scatter none). A kept shape is used for its words for good: a poor one should be made again (when the eye says so).
   4. **Seen being made:** the change shown as it happens (rising, filling in like paint), not a swap; tried in pictures.
   5. **The eye in the scene:** the storyteller looks at the made thing where it stands (does it read as what was said, its size and place right?), once a local eye is shown to agree with Claude.
5. **Your basic test** (the night of 14 Dec also plays the new game itself: three to six logged journeys through it, pictures every few seconds, `tools/night_ride.py`, judged blind the next morning; any time: it needs your time, not the PC's, so it needn't wait for the steps above; what to look at: [below](#your-basic-test-what-to-look-at)): narrate a few things, ride, stop, watch the made shapes arrive, and say what looks wrong. What you find comes before the rest.
6. **The scene right** (judged by pictures of the 62 test sentences, blind, as now; each item below one evening, kept only if the blind judging prefers it):
   - **What the answer leaves out or misplaces:** a walled town is still two lengths of wall, a doorway stands inside the inn, "on a ridge" is 45 m in the air; "over the bridge and on along the river" gave a 50 m bridge as the way and no river, and the bridge stopped at was 10 m tall and 2 m long. One at a time, each with paper checks of its own. Things said to be on the right still go left about 1 time in 3.
   - **The same ground kept the same:** the storyteller isn't told the ground so far (a side it says nothing of keeps its ground, but said again, grass may come back another green). Tell it, measured over two narrations in a row.
   - **Busy scenes full:** a town or a market shows one or two shapes.
   - **Small far things:** a hawk or geese far off are specks.
   - **What the traveller rides** (camels, a pony, a barge): drawn as a design it spoilt most pictures; try again with made shapes.
   - **The stand-in designs:** a third have parts floating loose (a lighthouse's top, a hut's roof), and tall things often come out lying flat: the design is told the size as "width, depth, height" but writes its parts as length, height, width. Say the size in words; measured, if designs stay the first thing seen.
7. **The rest of the game brought over:** looking round, voice, suggestions and the dashboard; then the old game's code goes and the new one is the main scene.

A separate Claude checks each change against the golden rules.

**Small things left over:**
- The ride carried to the next sentence reads oddly ("travelling horse-drawn carriage").

## Specialised AIs to try

Beyond the ones in use and the two in [Do next](#do-next-in-order) (the trained reader and the picture pipeline), each measured against what we have:
- **To explain to Russell before anything's done** (his call, after the picture pipeline's test):
  - **Painted backdrops for distance:** Klein paints a wide horizon strip for a scene (hills, a city's spires, the sea), so distant scenery is one picture rather than many shapes. Recommended first of the three: it fixes small far things and is light on the card.
  - **Billboards for far things:** a far thing shows its painted picture on a flat card facing the traveller, and becomes its 3D shape as they near it.
  - **Better image-to-3D** (TRELLIS.2, Hunyuan3D mini), if TripoSR's shapes stay too rough (the picture pipeline's try-out).
- **An eye in the game, local:** something on this PC that looks at what was built and says whether it shows what was said, a "no" going back with its reason. Qwen and Gemma 4 can't yet tell a better picture from a worse (13 Dec); a stronger local eye, or one trained on Claude's verdicts, would do. With one, a few made shapes per thing could be tried and the best kept.
- **Surfaces from an image model:** a surface in the language can be a tile painted once ("concrete slabs, cracked") by the same image model, and repeated.
- **Fast then right** (wired: `--right`, `--fast=<model>`; parked): a quick reading drawn at once and a bigger model putting it right in view. The 35B was no better than the 9B, so it waits for a reader worth correcting with, such as a trained one.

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
- **The reader retrained overnight** (once [our own reader](#do-next-in-order) works): the night's made narrations and the day's playtests added, it's trained again, and kept only if it does better on the same exam.
- **Made things kept and found again:** what's designed or made from a picture is kept in the world, and found by meaning next time ("a pavilion" finds the tent already made), at a closeness measured on the live embedder, never guessed.

## Risks

| Risk | Mitigation |
|---|---|
| The 9B model can't write the language well enough | It gets 81% on paper and 75% on what happens (blind Claude 96%); bigger local models were no better (the 35B, Gemma 4 12B). Two readers checking each other (the 9B and a meaning reader trained on Claude's labels), then our own reader, trained. The game never calls Claude. |
| Training doesn't pay | A trained reader may learn the made narrations' habits and not real ones, or forget what it knew: the exam is never trained on, and two nights is the limit before we stop and write up why. |
| A big model left running (fast then right, parked) | `llama-server`, started by the game, is stopped when the game ends; if the game crashes it keeps about 4 GB of the card and much of the PC's memory till the next game reuses it or it's stopped by hand. A check on start for one left over (and saying so), if it happens. |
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
