# WAISAD: Plan details

The detail behind [the plan](plan.md): what's still to do in each part of the game, for when a playtest or a self-play points at that part. Not an order: [the plan](plan.md#do-next-in-order) says what's next. As the plan, it holds only what's left; what's built goes to the devlog and architecture.md.

## Two readers checking each other

The hard question: what the narration makes happen. Built: `--pair` asks our own reader every narration (98% on the exam, the 9B 75%), and where they disagree the scene ends as it says; the meaning reader and the thinking look are only for when there's no reader of our own.
- **Then:** your basic test with it (`--pair`); ridden live on 15 Dec, it settled every disagreement rightly.
- **Its answer in the scene:** today the scene takes our reader's "stopped or not" over the 9B's; a stop it adds has no place named. Try asking our reader first and telling the 9B what happens; measured on the 62 sentences, kept if the blind judging prefers it; one evening.

## Our own reader, trained

The model learns our language, not just reads a prompt about it: golden rule 4's "or its training". The first pass is kept (98% on what happens; [training.md](training.md) explains it).
- **Next it learns, if the 9B gets it wrong:** the place, in plain words (what the next narration's told about where the traveller is). Measured first: Claude labels the exam narrations' places blind and the 9B's are scored against them. (Somewhere new now decides going back: if going back goes wrong in plays, the 9B's is measured against Claude's blind labels first.)
- **What it learns from:** Claude's blind labels of real play (4,283 so far; narrations written to order made it worse); Russell's narrations and his corrections in playtests; never the test narrations, nor anything written from them.
- **Stops** when a question's reader isn't 8 points better after two nights: what was learned goes in the devlog.

## The storyteller's reading spoken

For playtesting. Built, untried by ear: Kokoro on the processor says each scene's reading a sentence at a time (`--mute` for none). Left: hear it in a play, and its speed with the processor free (14 Dec, beside the 35B: about 2½ s a sentence, a bit slower than it speaks); stops when it's heard over a ride without lagging behind the scenes.

## Things made from pictures

The agreed pipeline, in the new game:
- **The picture's background is any colour the image model names, and no cut-out is kept:** the far cards (`SceneCards`) clear it from the picture's border colour, inward from the edges, so a thing touching the edge or coloured like its background loses or keeps pieces; the shape service's own background removal (birefnet) saved beside each .glb as a clear .png would do for cards and painted backdrops alike.
- **Faster** (fast enough in the 20 Dec playtests; what's left if it slows again):
  - **Where the time goes now:** a thing takes about 6 s once running; a narration every 25-30 s names one or two.
    - Painting: about 5.3 s (2 steps at 384 px); most of it is encoding the prompt with the encoder swapped onto the card (about 3 s), not the steps.
    - Shaping: about 0.6 s (TripoSR on the card at half precision).
  - **The card while painting:** about 10.6 GB measured without the game's own drawing (about 1 GB): about 11.6 of 12 in the game, for a few seconds a thing; it looked fine in play. Ground tiles will be painted through the same painter; if it spills, TripoSR goes back to the processor (8 cores and a 64-step grid: about 10 s).
  - **Shadows:** Klein paints one on the ground despite "no shadow"; the cut-out drops most (a faint smear by a willow was left). Watched for in playtests.
  - **If painting's still slow once running:** about 3 s of each 5.3 s picture is encoding the prompt with the encoder swapped onto the card; keeping the encoder there, if the card has room with the game (measured, guarded against spilling).
  - **Made in stages,** only once there's a slower, better maker such as TRELLIS.2: the rough pass first, then each made better in turn (Klein's own proper pass looked hardly better than its rough, 20 Dec).
  - **Also, each measured:**
    - The next thing painted while the last is shaped.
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
  - A poor kept shape made again, when the eye says so.
- **Seen being made:** things now grow up out of the ground as they're drawn or change (20 Dec); a made shape could fill in like paint over its design instead, tried in pictures.
- **The eye in the scene:** the storyteller looks at the made thing where it stands (does it read as what was said, size and place right?), once a local eye is shown to agree with Claude.

- **The leveller tips tall thin things over:** a horse with its rider, painted from the front three-quarters, was turned 64° onto its side by `level.py` (`reports/maker_try/triposr_turned/`, 21 Dec); TRELLIS.2's whole shape replaces it, but the stopgap's wrong meanwhile.
- **The facing judge can't see three-quarter views:** `tools/facing_try.py`'s vision model (qwen3.5:9b) said "towards the viewer" or a profile for every picture, so 21 Dec's measure was by eye (about 14 of 16); a judge that can tell them (asked differently, or a picture checked against TRELLIS.2's own front) before the view's tuned again.

## The scene right

What's still wrong in what's drawn, for "Then: improving" in [the plan](plan.md#do-next-in-order). Each item measured before and after (the bench, pictures judged blind, or a playtest), and fixed in the asking, the model or a way to build.
- **The light sticks:** once dusk is said, the storyteller's told the sun's height and keeps it, even for "bright sunlight" (seen with the 9B on 15 Dec; checked again with the trained 4B before anything's done). Since draft 46 it's also told which way the sun's going and the light moves on while staying, so see in play whether a bright morning said after dusk still comes back dark.
- **What the answer leaves out or misplaces** (seen with the 9B; checked again on the trained 4B's bench answers first): a walled town as two lengths of wall, a doorway inside the inn, "on a ridge" 45 m in the air, "over the bridge and on along the river" with no river. Things said to be on the right went left about 1 time in 3.
- **The reading names what the answer leaves out:** "a dense forest on both sides" came as only leaves on the ground (17 Dec), the waterfall before it; for the retrain's answers.
- **The same ground kept the same:** the storyteller isn't told the ground so far, so grass said again may come back another green. Tell it, measured over two narrations in a row.
- **Indoors:** an inn's or a castle's rooms show the open road; till going inside ([Stage 1](plan.md#stage-1-improving-the-uninhabited-world)), at least arriving at the door.
- **Small far things:** a hawk or geese far off are specks; painted backdrops or billboards ([specialised AIs](#specialised-ais-to-try)) may answer it.
- **Busy places look empty:** a town or a market shows a few things; the expected filled in (built 20 Dec) adds some; the next playtest says how many more are wanted.

## What the language must manage

Narrations for the language's try (`data/language_narrations.json`) and, later, the bench, each written fresh. Each one is something the engine can't do today, and none should need code of its own.
- **Ground:** "the ground either side of the road is paved with concrete, not a sign of green in sight"; cobbled streets; a flagstone square; sand, mud, snow, ash.
- **Movement:** "a helicopter follows us for a while"; "we pass under a low flying helicopter"; geese crossing the sky; a hawk circling high above.
- **The road:** a hairpin bend up a hillside; a switchback; a long straight.
- **Sky and weather:** a sandstorm; an ash-grey sky (snow falling goes through the weather since draft 39: check it in the next playtest).
- **Places:** a harbour on the sea, the shore along one side; a town by a lake; a walled town, and a castle you arrive inside; a floating island on a lake; paths and fences.
- **Things:** a balloon with its basket hanging under it (not designed as two things, the basket aloft on its own); sails and rotors that turn; a graveyard with a wall round it; a river lock.

- **Where draft 41's question is unclear** (the answering agents, 21 Dec, on 68 answers; settle each in the asking, measured on the bench):
  - Starting inside a named place ("in the village of Larkhill"): stopped or staying, with no stretches, or passing through?
  - A place with no name (a ferry landing): made up, or ''? Still travelling through a town: is it the place?
  - Halted by the way (gates shut in front): stopped, with no place?
  - Ringing things (a bell): no path kind fits; speed in m/s for spinning things. (Swinging and flapping: draft 44.)
  - A part whose whole isn't in the narration (the bridge's lamps): bring the whole in to hang it on?
  - Things only mentioned as landmarks ("from the jetty"): already there, so in the answer or not?
  - Already-there things carry only a side, not a distance: where to put them.
  - Riding that clashes with where (on foot, "in front of the boat"; self-play's), and getting out of a ride (into a cottage): does riding change?
  - "Back to X", "head back to X": arrived or still going?
  - No stretches (not moving): what heading and facing are measured from.
  - A suggestion ("we should take a closer look"): done, or not?
  - A ford: a stretch of water, or a stream crossing the way?
  - The driver: a thing, or part of the ride?
  - The reader's movement labels the join checks against can be wrong ("stepping back to let us continue", labelled staying): an answer was changed to agree.

## Specialised AIs to try

Beyond the ones in use and the two above ([our own reader](#our-own-reader-trained) and [things made from pictures](#things-made-from-pictures)), each measured against what we have:
- **To explain to Russell before anything's done** (his call, after the picture pipeline's test):
  - **Painted backdrops for distance:** the skyline's far things (draft 46's `far_off`, drawn now as plain humps, smoke too) painted by Klein as pictures on cards, as the far small things are, so a spire looks like a spire and smoke like smoke; light on the card.
  - **Better image-to-3D** (TRELLIS.2, Hunyuan3D mini), if TripoSR's shapes stay too rough (the picture pipeline's try-out).
- **An eye in the game, local:** something on this PC that looks at what was built and says whether it shows what was said, a "no" going back with its reason. Qwen and Gemma 4 can't yet tell a better picture from a worse (13 Dec); a stronger local eye, or one trained on Claude's verdicts, would do. With one, a few made shapes per thing could be tried and the best kept.
- **Surfaces from an image model:** a surface in the language can be a tile painted once ("concrete slabs, cracked") by the same image model, and repeated.
- **Fast then right** (wired: `--right`, `--fast=<model>`; parked): a quick reading drawn at once and a bigger model putting it right in view. The 35B was no better than the 9B; for what happens, our own reader now does this job (Two readers checking each other), so the 35B stays parked.

## The game teaching itself

The aim: autoplay overnight is the teacher. It plays, and by morning the game is better and the report says what it learned and what it couldn't. No more nights until the engine is open: four nights' fixes were mostly new words in lists. Now what it learns goes into the model, not the code:
- **The reader retrained overnight** ([our own reader](#our-own-reader-trained) works: 98%): the night's narrations labelled blind by Claude while we build, and the day's playtests, added, it's trained again, and kept only if it does better on the same exam.
- **Made things kept and found again:** what's designed or made from a picture is kept in the world, and found by meaning next time ("a pavilion" finds the tent already made), at a closeness measured on the live embedder, never guessed. Brought forward as a stand-in: [a like thing stands in](#a-like-thing-stands-in).

## A like thing stands in

Built 20 Dec (the embedder shortlists, the storyteller picks; the stand-in stays till the thing's own shape is made). What's left:
- **Changed rather than swapped:** the stand-in as the image model's starting picture (picture-to-picture: "the same well, broken"), which may also be quicker to paint than from nothing; tried once rendering's timed.
- **Its wrong ones:** 7 of 30 in the first try-out (a goat as the cowshed), 19 of 40 right against Claude's picks before the retrain of 21 Dec, 27 of 40 after (`tools/questions_score.py`); the 13 left wrong mostly a near neighbour (a sailing ship as a rowing boat, an inn sign as a signpost), from the page.

## Risks

| Risk | Mitigation |
|---|---|
| The storyteller can't write the language well enough | The 9B got 79% on the bench, and bigger local models were no better (the 35B, Gemma 4 12B). Training is the way: our reader, the 4B trained on Claude's labels, gets 98% on what happens, and the storyteller, the 4B trained on Claude's answers, 87%. The game never calls Claude. |
| Training doesn't pay | It paid for what happens (98%). A trained reader may still learn habits that aren't play's (narrations written to order made it worse: 53%) or meet players who say things otherwise: the exam is never trained on, live rides check it, and two nights is the limit for each new question before we stop and write up why. |
| A big model left running (fast then right, parked) | `llama-server`, started by the game, is stopped when the game ends; if the game crashes it keeps about 4 GB of the card and much of the PC's memory till the next game reuses it or it's stopped by hand. A check on start for one left over (and saying so), if it happens. |
| Making things overwhelms the PC | The card filled (11.8 of 12 GB) while pictures were painted beside the storyteller, and video stuttered; our reader (about 3 GB) now shares the card too, and if Ollama lets the 9B go to fit it, every narration waits for the 9B to load again (watched in the card log on the next ride): one model on the card at a time, the processor's share watched too, things made ahead (overnight or while idle) and kept if it can't be gentle enough. |
| The model misreads | Training first (our reader: 98% on what happens, with no reading of its own needed); for the rest, the storyteller's own-words reading first (worth it for Qwen: 68 against 59 of 92); measured before and after every change; never a rule in code. |
| What's narrated comes out wrong | Rough first, then better: designed, then made from a picture; the eye looks at the result; code checks only that it can be built. |
| Too slow to hide | The journey goes on until the place is built; things appear as stand-ins at once and are made better in view. |
| Too long a reply for the context | The language kept short, and its guide in the prompt: about 1,200 characters an answer since, none running out. |
| A kept world carried on wrong | Each journey's kept between plays (user://journeys): a wrong or stale place goes on being drawn and told to the storyteller. Begin a new journey, or delete the old one from the list at the start (or `--fresh`); what's kept is in the run log (`scene_world`, `back_to`). |
| The private backup outgrows the LFS allowance | Every adapter trained is backed up (about 125 MB each, through LFS, kept for ever, sharing the account's 10 GB with this repo's models): 496 MB on 20 Dec. The `Backup:` line shows what's stored; past about 2 GB, back up only the adapters the game or a comparison still uses. |

## Set aside for later

Not part of the main plan (the AI engine making the world); picked up only when Russell asks.
- **Always-on voice** (greyed out in the options): narration taken whenever you speak, ended by a pause. Hard parts: narration pauses mid-thought, and the microphone will hear the game's sound. Push to talk does the job meanwhile; the pause's length would be a setting.

## Small things left over

- **A part that spins can't spin alone** (22 Dec): a made shape is one mesh, so a windmill's sails or a waterwheel (`what_spins`) stay still while only a whole thing can turn; needs shapes in parts (or a spinning part made apart from the rest).
- **Things passing pop round:** something passing across shrinks away at the end and grows in at the start again (`SceneMotion.EASE_M`), not leaving and new ones coming.

- **Cloud shadows are angular** (Russell, 22 Dec: fine for now): the ground shader's value noise shows its square cells at the patches' edges; a rounder noise (gradient or simplex, or a cloud texture) would soften them.

- **The placed-sound judge disagrees with the eye** (`tools/sound_try.py --things`, 22 Dec): its silent check fits the eye, but it called 0 of about 90 picked sounds a fit (a church's bells, a smithy's anvil); reword it and score it against the eye's count before the retrain is measured on it.

- The ride carried to the next sentence reads oddly ("travelling horse-drawn carriage").
