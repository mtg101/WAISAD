# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **The order:** the golden rules, what to do next, the specialised AIs, what the language must manage, your basic test, the game teaching itself, the risks, [the three stages](#after-the-poc-three-stages) and the open questions.

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Each thing is made from a picture: the storyteller writes the picture's prompt, a local image model paints it, the storyteller checks it, and image-to-3D makes the shape. Until a made shape comes, its block or design stands in, so nobody waits.

**Now: your first playtest** (Your basic test, below), on F5 with voice and the suggestions; what it finds comes before the rest. Then the scene right's three faults left from the night's ride, and the slowdown in things made from pictures, before our reader learns anything more (rule 9: the whole first).

1. **Two readers checking each other** (the hard question: what the narration makes happen): built: `--pair` asks our own reader every narration (98% on the exam, the 9B 75%), and where they disagree the scene ends as it says; the meaning reader and the thinking look are only for when there's no reader of our own.
   - **Then:** your basic test with it (`--pair`); ridden live on 15 Dec, it settled every disagreement rightly.
   - **Its answer in the scene:** today the scene takes our reader's "stopped or not" over the 9B's; a stop it adds has no place named. Try asking our reader first and telling the 9B what happens; measured on the 62 sentences, kept if the blind judging prefers it; one evening.
2. **Our own reader, trained** (the model learns our language, not just reads a prompt about it): golden rule 4's "or its training". The first pass is kept (98% on what happens; [training.md](training.md) explains it).
   - **Next it learns, if the 9B gets it wrong:** the place, in plain words (what the next narration's told about where the traveller is). Measured first: Claude labels the exam narrations' places blind and the 9B's are scored against them. (Somewhere new isn't used by the scene, so it isn't taught.)
   - **What it learns from:** Claude's blind labels of real play (4,283 so far; narrations written to order made it worse); Russell's narrations and his corrections in playtests; never the test narrations, nor anything written from them.
   - **The 9B trained**, only if the 4B can't learn a question (under 8 points better than the 9B after two nights) (it fits beside the storyteller; the 9B also reads pictures, which a text-only training may break).
   - **Stops** when a question's reader isn't 8 points better after two nights: what was learned goes in the devlog.
3. **The storyteller's reading spoken** (for playtesting): built, untried by ear: Kokoro on the processor says each scene's reading a sentence at a time (`--mute` for none). Left: hear it in a play, and its speed with the processor free (14 Dec, beside the 35B: about 2½ s a sentence, a bit slower than it speaks); stops when it's heard over a ride without lagging behind the scenes.
4. **Things made from pictures** (the agreed pipeline), in the new game (F5 "Play WAISAD"):
   - **The PC kept smooth:**
     - Seen 14 Dec: the card at 11.8 of 12 GB and 100% while Klein painted beside Qwen. Too full: stutter likely.
     - Seen 15 Dec (the night's ride): with things designed and made, the 9B's reading slowed from 4 s to 16-30 s, so narrations every 25 s queued minutes behind (rule 5: the player waits). Our reader beside it (3 GB) fits only with nothing made (10.9 of 12 GB).
     - Try: Qwen and Klein never on the card together, or painting only while the player isn't narrating.
     - Measured by the card log, and by watching a video at the same time.
     - If it can't be gentle enough: things made ahead (overnight, or while the game's idle) and kept.
   - **The try-out on all 62 sentences** (`tools/made_try.py`; two nights at most, then what's learned decides):
     - Qwen's check of each picture (whole, plain background, shows what was said), measured against Claude's before a "no" paints it again.
     - Scenes with made shapes judged blind by Claude against the designs' round; paint from s11's own answers first (only 9 of its scenes share words with the m2 pictures).
     - Which way a made shape faces: the picture's three-quarter view may turn it; checked in the pictures.
     - TRELLIS.2 and Stable Fast 3D tried against TripoSR, if TripoSR isn't good enough.
   - **In the game, measured live:**
     - What's said never waits on painting, over a longer ride than the first 4 sentences.
     - From said to made faster than now (1 to 3½ minutes).
     - Scattered things made too, once a made shape can be given a size.
     - A poor kept shape made again, when the eye says so.
   - **Seen being made:** the change shown as it happens (rising, filling in like paint), not a swap; tried in pictures.
   - **The eye in the scene:** the storyteller looks at the made thing where it stands (does it read as what was said, size and place right?), once a local eye is shown to agree with Claude.
5. **Your basic test** (any time: it needs your time, not the PC's; what to look at: [below](#your-basic-test-what-to-look-at)): narrate a few things, ride, stop, watch the made shapes arrive, and say what looks wrong. What you find comes before the rest. The game played itself on 15 Dec (6 journeys, 126 pictures judged blind by Claude): 0.81 out of 3, no picture a 3; what it found is at the top of the scene right, below.
6. **The scene right** (judged by pictures of the 62 test sentences, blind, as now; each item below one evening, kept only if the blind judging prefers it):
   - **Found by the night's ride (15 Dec), worst first:**
     - **A long stretch hides everything after it:** built: a way longer than 400 m is ridden off-screen, its last part drawn. Left: the next night's ride judges it.
     - **Things stay plain blocks:** the 9B names them (a willow, a boat, a slumped figure), but designs come too slowly (29 queued), so most are never shaped before they're passed; indoor scenes (an inn, a castle's rooms) show the open road.
     - **A group is one giant block:** "a copse of trees" as one thing 20 × 25 × 18 m; the camera ends up inside it.
     - **The light sticks:** once dusk is said, the 9B's told "the sun is 6° above the horizon" and copies it, even for "bright sunlight".
     - Each one evening, kept if the night's journeys, ridden again, are judged better.
   - **What the answer leaves out or misplaces:** a walled town is still two lengths of wall, a doorway stands inside the inn, "on a ridge" is 45 m in the air; "over the bridge and on along the river" gave a 50 m bridge as the way and no river, and the bridge stopped at was 10 m tall and 2 m long. One at a time, each with paper checks of its own. Things said to be on the right still go left about 1 time in 3.
   - **The same ground kept the same:** the storyteller isn't told the ground so far (a side it says nothing of keeps its ground, but said again, grass may come back another green). Tell it, measured over two narrations in a row.
   - **Busy scenes full:** a town or a market shows one or two shapes.
   - **Small far things:** a hawk or geese far off are specks.
   - **What the traveller rides** (camels, a pony, a barge): drawn as a design it spoilt most pictures; try again with made shapes.
   - **The stand-in designs:** a third have parts floating loose (a lighthouse's top, a hut's roof), and tall things often come out lying flat: the design is told the size as "width, depth, height" but writes its parts as length, height, width. Say the size in words; measured, if designs stay the first thing seen.
7. **The rest of the game brought over:** voice, the four suggestions, looking round and the dashboard are in (15 Dec). Left: the story list above the box, places (four more suggestions there, walking to things), the saved world and going back, the game playing itself; then the old game's code goes and the new one is the main scene.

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
- **Fast then right** (wired: `--right`, `--fast=<model>`; parked): a quick reading drawn at once and a bigger model putting it right in view. The 35B was no better than the 9B; for what happens, our own reader now does this job (Two readers checking each other), so the 35B stays parked.

## What the language must manage

Narrations for the language's try (`data/language_narrations.json`) and, later, the bench, each written fresh. Each one is something the engine can't do today, and none should need code of its own.
- **Ground:** "the ground either side of the road is paved with concrete, not a sign of green in sight"; cobbled streets; a flagstone square; sand, mud, snow, ash.
- **Movement:** "a helicopter follows us for a while"; "we pass under a low flying helicopter"; geese crossing the sky; a hawk circling high above.
- **The road:** a hairpin bend up a hillside; a switchback; a long straight.
- **Sky and weather:** snow falling; a sandstorm; an ash-grey sky.
- **Places:** a harbour on the sea, the shore along one side; a town by a lake; a walled town, and a castle you arrive inside; a floating island on a lake; paths and fences.
- **Things:** a balloon with its basket hanging under it (not designed as two things, the basket aloft on its own); sails and rotors that turn; a graveyard with a wall round it; a river lock.

## Your basic test: what to look at

In the game (F5 "Play WAISAD"), with the live model: say it (hold Alt), type it or pick a suggestion (1 to 4). Anything that looks wrong becomes a step above.
- **Does it show what you said?** Things, ground, the way, the light and weather, each narration in turn.
- **The wait:** how long from saying it to seeing it. Does the riding hide it?
- **Blocks becoming shapes:** does it read as the world being made, or as things popping?
- **The ride:** the way going on when you say nothing, scenes joining up, a stop halting where you said.
- **What the language must manage** (the list above), when you want to push it.

## The game teaching itself

The aim: autoplay overnight is the teacher. It plays, and by morning the game is better and the report says what it learned and what it couldn't. No more nights until the engine is open: four nights' fixes were mostly new words in lists. Now what it learns goes into the model, not the code:
- **The reader retrained overnight** ([our own reader](#do-next-in-order) works: 98%): the night's narrations labelled blind by Claude while we build, and the day's playtests, added, it's trained again, and kept only if it does better on the same exam.
- **Made things kept and found again:** what's designed or made from a picture is kept in the world, and found by meaning next time ("a pavilion" finds the tent already made), at a closeness measured on the live embedder, never guessed.

## Risks

| Risk | Mitigation |
|---|---|
| The 9B model can't write the language well enough | It gets 81% on paper and 75% on what happens (blind Claude 96%); bigger local models were no better (the 35B, Gemma 4 12B). Our own reader, trained on Claude's labels, gets 98% on what happens (the 4B, on this PC); next, the other hard questions. The game never calls Claude. |
| Training doesn't pay | It paid for what happens (98%). A trained reader may still learn habits that aren't play's (narrations written to order made it worse: 53%) or meet players who say things otherwise: the exam is never trained on, live rides check it, and two nights is the limit for each new question before we stop and write up why. |
| A big model left running (fast then right, parked) | `llama-server`, started by the game, is stopped when the game ends; if the game crashes it keeps about 4 GB of the card and much of the PC's memory till the next game reuses it or it's stopped by hand. A check on start for one left over (and saying so), if it happens. |
| Making things overwhelms the PC | The card filled (11.8 of 12 GB) while pictures were painted beside the storyteller, and video stuttered; our reader (about 3 GB) now shares the card too, and if Ollama lets the 9B go to fit it, every narration waits for the 9B to load again (watched in the card log on the next ride): one model on the card at a time, the processor's share watched too, things made ahead (overnight or while idle) and kept if it can't be gentle enough. |
| The model misreads | Training first (our reader: 98% on what happens, with no reading of its own needed); for the rest, the storyteller's own-words reading first (worth it for Qwen: 68 against 59 of 92); measured before and after every change; never a rule in code. |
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
