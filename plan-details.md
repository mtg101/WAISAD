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
  - Tipped: TripoSR builds a shape as if its picture were taken from level, so a picture painted looking down (as now) comes out tipped towards the camera, and stands on one corner. Measured as the tilt of its flat base from level (the 13 made by 19 Dec: 4° to 67°, about 15° typical; the inn in the playtest 18°).
  - TRELLIS.2 and Stable Fast 3D tried against TripoSR, if TripoSR isn't good enough.
- **In the game, measured live:**
  - What's said never waits on painting, over a longer ride than the first 4 sentences.
  - A poor kept shape made again, when the eye says so.
- **Seen being made:** things now grow up out of the ground as they're drawn or change (20 Dec); a made shape could fill in like paint over its design instead, tried in pictures.
- **The eye in the scene:** the storyteller looks at the made thing where it stands (does it read as what was said, size and place right?), once a local eye is shown to agree with Claude.

## The scene right

Judged by pictures of the 62 test sentences, blind, as now; each item below one evening, kept only if the blind judging prefers it.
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

## What the language must manage

Narrations for the language's try (`data/language_narrations.json`) and, later, the bench, each written fresh. Each one is something the engine can't do today, and none should need code of its own.
- **Ground:** "the ground either side of the road is paved with concrete, not a sign of green in sight"; cobbled streets; a flagstone square; sand, mud, snow, ash.
- **Movement:** "a helicopter follows us for a while"; "we pass under a low flying helicopter"; geese crossing the sky; a hawk circling high above.
- **The road:** a hairpin bend up a hillside; a switchback; a long straight.
- **Sky and weather:** snow falling; a sandstorm; an ash-grey sky.
- **Places:** a harbour on the sea, the shore along one side; a town by a lake; a walled town, and a castle you arrive inside; a floating island on a lake; paths and fences.
- **Things:** a balloon with its basket hanging under it (not designed as two things, the basket aloft on its own); sails and rotors that turn; a graveyard with a wall round it; a river lock.

## Specialised AIs to try

Beyond the ones in use and the two above ([our own reader](#our-own-reader-trained) and [things made from pictures](#things-made-from-pictures)), each measured against what we have:
- **To explain to Russell before anything's done** (his call, after the picture pipeline's test):
  - **Painted backdrops for distance:** Klein paints a wide horizon strip for a scene (hills, a city's spires, the sea), so distant scenery is one picture rather than many shapes. Recommended first of the three: it fixes small far things and is light on the card.
  - **Billboards for far things:** a far thing shows its painted picture on a flat card facing the traveller, and becomes its 3D shape as they near it.
  - **Better image-to-3D** (TRELLIS.2, Hunyuan3D mini), if TripoSR's shapes stay too rough (the picture pipeline's try-out).
- **An eye in the game, local:** something on this PC that looks at what was built and says whether it shows what was said, a "no" going back with its reason. Qwen and Gemma 4 can't yet tell a better picture from a worse (13 Dec); a stronger local eye, or one trained on Claude's verdicts, would do. With one, a few made shapes per thing could be tried and the best kept.
- **Surfaces from an image model:** a surface in the language can be a tile painted once ("concrete slabs, cracked") by the same image model, and repeated.
- **Fast then right** (wired: `--right`, `--fast=<model>`; parked): a quick reading drawn at once and a bigger model putting it right in view. The 35B was no better than the 9B; for what happens, our own reader now does this job (Two readers checking each other), so the 35B stays parked.

## The game teaching itself

The aim: autoplay overnight is the teacher. It plays, and by morning the game is better and the report says what it learned and what it couldn't. No more nights until the engine is open: four nights' fixes were mostly new words in lists. Now what it learns goes into the model, not the code:
- **The reader retrained overnight** ([our own reader](#our-own-reader-trained) works: 98%): the night's narrations labelled blind by Claude while we build, and the day's playtests, added, it's trained again, and kept only if it does better on the same exam.
- **Made things kept and found again:** what's designed or made from a picture is kept in the world, and found by meaning next time ("a pavilion" finds the tent already made), at a closeness measured on the live embedder, never guessed. Brought forward as a stand-in: [a like thing stands in](#a-like-thing-stands-in).

## A like thing stands in

Russell's idea (20 Dec): a thing waiting to be made shows the nearest thing already made ("a broken well" shows "a well") instead of blocks, until its own is ready. Rule 2 (rough and right beats generic) and rule 5 (something at once).
- **How near is near enough:** found by meaning on the embedder, the closeness measured against Claude's or the eye's "would this do", never guessed; or the storyteller asked which kept thing would do (it understands "broken" matters, rule 4).
  - Recommended: the embedder (embeddinggemma, already loaded for the old game; a few ms, no ask competing with readings), its cut-off measured on pairs from the kept things judged by Claude; the storyteller asked only if the embedder can't tell a stand-in from a wrong one.
- **Open: when it gives way.** To the design's blocks once designed, or only to its own made shape? Recommended: the kept shape stays until the thing's own made shape is ready, as a made well looks more like a broken well than blocks do; to be judged in pictures.
- **Open: changed rather than swapped.** The kept shape as the image model's starting picture (picture-to-picture: "the same well, broken"), which may also be quicker to paint than from nothing; tried once rendering's timed.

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
| A kept world carried on wrong | The world's kept between plays (user://scene_world.json): a wrong or stale place goes on being drawn and told to the storyteller. Esc's "Start a new journey" (or `--fresh`) forgets it; what's kept is in the run log (`scene_world`, `back_to`). |

## Set aside for later

Not part of the main plan (the AI engine making the world); picked up only when Russell asks.
- **Always-on voice** (greyed out in the options): narration taken whenever you speak, ended by a pause. Hard parts: narration pauses mid-thought, and the microphone will hear the game's sound. Push to talk does the job meanwhile; the pause's length would be a setting.

## Small things left over

- The ride carried to the next sentence reads oddly ("travelling horse-drawn carriage").
