# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: the next retrain, as a goal in stages** (Russell, 23 Dec: "get on with the next retrain", before the next play), each stage committed when done so a failure keeps the ones before; its answers are what "Retrain: what the next one answers" lists:
   - **Stage 4, training overnight** (about 6 h, from about 23:00; the card in full use, so overnight): on about 3,300 answers, a tenth held back (of the 1,432 readings, 356 over the 4,096 tokens that fit the card, left out); into Ollama as `waisad-storyteller-4`, with the 8,192-token context.
   - **Stage 5, measured and switched** (morning, about 1 h): every question's own score against today's; then F5 plays it as `waisad-storyteller`, today's kept as `waisad-storyteller-3`.
   - **Then: the play checks' first run** (after stage 5, about 2½ h, the card free; `python tools/play_checks.py`): every play three times on the retrained storyteller, the pictures answered by Claude agents, so the next play starts with the list answered. Not tried yet: a play with pictures (a window kept behind, a picture as each line settles), and whether each settle is long enough for things to be made.
2. **Retrain: what the next one answers** (Russell, 23 Dec: so one night answers this playtest's findings, the first do-overs and the land as drawn, on draft 49's question), each measured on its own score:
   - **The 23 Dec retrain's two losses:**
     - **Expected, 15 to 10 of 28:** 12 lived-in scenes given no sign of someone at work (7 before) and 6 near-empty answers; 146 of the 400 training answers had no "left at work" thing. Answers where a lived-in place always has its sign of work, on `tools/expected_try.py`; done at 15 of 28 or more.
     - **Sound pick, 780 to 720 of 1,483:** mostly mixed sounds ("ducks quacking, the carriage wheels"), where the new model picks the other half and not the ride. Training answers for mixed sounds; judged by storyteller-1 (neither model: with a blind eye on 85 of 100 picks, the old judge 74; `tools/sound_eye_heard.json`); done at today's storyteller's score by that judge or more.
   - **A steam train on a packed earth road** (playtest, 23 Dec): "we set out in a steam train" from Chipping Ormsby was read with the way still the town's "packed earth road"; the way should be what the ride runs on (a railway line). The asking or the next retrain's answers, measured on narrations that change the ride.
   - **Smoke from chimneys read as three things** (play, 22 Dec, Hartley): "smoke drifting from the chimneys" gave 6 free-standing 6 m chimneys apart from the cottages, 6 solid 4 m smoke shapes flying in circles, and smoke everywhere like weather, none of it from a chimney; the reading should keep a chimney part of its house and give smoke as particles from it. Likewise "an inn sign creaks on its bracket" gave a sign hanging in the air on nothing (`hangs_on` empty) and no inn. Asked or trained, measured on `tools/language_try.py`.
   - **A large city read as "Hartley"**, the village just left (play, 22 Dec): the reading said somewhere new but gave the last place's name, and going back goes by the name alone, so the village's 11 kept things were drawn round the city. Asked or trained, as made-up names are (going back can't go by the reading's "somewhere new": back, it said new in 4 of 6).
   - **What the answer leaves out or misplaces** (seen with the 9B; checked again on the trained 4B's bench answers first): a walled town as two lengths of wall, a doorway inside the inn, "on a ridge" 45 m in the air, "over the bridge and on along the river" with no river. Things said to be on the right went left about 1 time in 3.
   - **The reading names what the answer leaves out:** "a dense forest on both sides" came as only leaves on the ground (17 Dec), the waterfall before it; for the next retrain's answers.
   - **The reading's question made clearer** (tried 23 Dec as draft 48, twice, and kept out: worse on dev, beyond and lived both times; the first wording ran out of the game's 4,096-token context): the places the answering agents found unclear (21 Dec, on 68 answers); settled in the asking or the training answers, measured on dev, beyond, facing and lived, without making the question longer.
     - Starting inside a named place ("in the village of Larkhill"): stopped or staying, with no stretches, or passing through? (Moving about inside one: the place you can move about in, above.)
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
     - Answers bent to agree with a movement label: of the 24 that failed it, 18 labels stood when relabelled blind (23 Dec), so the answers were wrong; the question says when the traveller is still somewhere and when they've moved on.
   - **The land's shape said:** each ground's `lie` and `rise_m` given as the land is (in the 23 Dec play all 17 came back level, 0 m, even round "rolling fields"; on `tools/land_try.gd` 5 of 9 rose or fell where said plainly, but a deep valley came back -40 m, falling away from the way, where the hillsides rise from it), and rolling land given as the ground's lie, never as a thing (the expected's "rolling fields", 300 by 400 m, made as one solid shape round the train); measured on a set of narrations of hills, valleys and brows, and on `tools/expected_try.py` (no thing bigger than its scene).
   - **Draft 49's question, how rolling the land is** (Russell, 23 Dec: a world fact like the weather; the game's question since 23 Dec): `swells_m` asked and told next time (`tools/language_drafts/d49.py`), drawn already (`SceneLand`, gentle swells, 0 till an answer gives them). Untrained, on the "land" set: 11 of 16 against draft 47's 6 (downs rolling, the fen level, rolling kept), the fells and the moor 0 m; elsewhere level with draft 47 run again the same afternoon (dev 68 and 68 of 102, beyond 30 and 28 of 36, facing 12 and 13 of 22, lived 10 and 12 of 24); the morning's draft 47 scores (75, 30, 15, 12) were run-to-run variation, 7 on dev alone. Taken into the game now (Russell), as it measures no worse. The retrain trains on draft 49 (its answers giving swells as the land is; `tools/language_data.py` asks it); measured on dev, beyond, facing, lived and land, two runs of each before and after (one run varies 7 on dev), done at today's scores or more and land 14 of 16 or more.
3. **Then: the next play** (Russell plays, on the retrained storyteller):
   - **To try in the next play:** the storybook (pause menu, "The storybook"): done when a play of a few places reads as a short illustrated story, judged by Russell; each place's photo taken as you leave it (and after 45 s there), with no text box, labels or dot in it; the way's joining sentences in the storyteller's own words, adding nothing; a place renamed since shown by its new name; a busy place (the village with two inns, two pubs and a statue) drawn whole, with the 8,192-token context (8 to 16 s to read); land said to climb, fall away or come to a brow drawn so, things standing on it, and no cliff where one scene's land meets the next; rolling land (downs, moors) drawn rolling, and the rolling carried on; music always playing, a backing tune that suits the moment and changes as the scene does (night, snow, rain), and a tune heard in the story (a fiddler) played instead while it's heard.
4. **Then: CC0 sounds fetched as needed** (Russell, 23 Dec), after the retrain:
   - **CC0 sounds fetched as needed, the AI picking** (Russell, 23 Dec: CC0 sounds are fine for starters; our own made sounds after the PoC; about 3 to 4 hours), as pictures were picked before they were made: what nothing in the folder fits (a pick of "none", or judged rough) plays the nearest meanwhile; the storyteller writes search words from what's heard; Freesound is searched for CC0 only and the storyteller picks from the results' own descriptions and tags; the preview fetched, cut to a loop as `tools/gather_sounds.py` does, listed with its page and licence. Freesound's limits kept (a few backed-off tries, then stop), the game plays on fine offline, and a key of the player's own if it's given to others.
     - **Safeguards** (Russell, 23 Dec: never downloading endlessly from websites):
       - **Only a gap that stays:** a pick of "none" (rough plays the nearest, no fetch), still heard once the scene's settled (nothing being read, the layer unchanged about 20 s); gaps no longer heard dropped from the queue.
       - **Asked once ever:** a ledger kept between plays of every search (its words and embedding), those that found nothing too; words near an old search in meaning count as asked.
       - **Each search's whole page kept:** all 10 results' descriptions and tags in the ledger, embedded, so a later gap can pick one and only download it.
       - **Fetched sounds in the player's user folder** (Russell), kept between plays and in the shortlist like the folder's; a tool moves good ones into `assets/sounds/` with page and licence.
       - **A fetched sound fades in** over the stand-in in the same scene (Russell), as made things replace stand-ins.
       - **At most one request to Freesound a minute** (Russell), search or preview alike: 1,440 a day even played round the clock, under Freesound's 2,000 (60 a minute); previews may well count, so both are counted.
       - **Refusals:** Retry-After honoured a few times, then none that play; a quota message stops it for the day; offline, the nearest plays and nothing's said.
       - **Off switch** in the settings; off with no key.
     - **Freesound's API terms** (read 23 Dec, `freesound.org/help/tos_api/`; the web terms they include not yet read):
       - **Keeping previews between plays** (Russell, 23 Dec): personal use, kept only because the game needs them, deleted when it's no longer played, which is clause 1(b)'s "limited intermediate copies ... deleted when they are no longer required"; a settings button deletes the fetched folder.
       - **The key:** one key per application, not to be shared: each player applies for their own (`freesound.org/apiv2/apply`). The key never logged or sent anywhere but Freesound.
       - **In the docs (README and toolchain):** anyone running the game fetches with their own key and is bound by Freesound's terms the same way (personal use, fetched sounds deleted when they stop playing, the request limit kept).
       - **Licences:** only CC0 kept (each result's licence checked, not just the search filter); no credit required, credited anyway in the ledger.
       - Free use, no commercial rule; "reasonable request volume"; access can be withdrawn any time.
5. **Then: improving, by automated plays** (Russell, 23 Dec: the list kept growing; Claude plays to find and answer it): each issue gets a short play that shows it and a check that says whether it's there, so a fix is measured before and after on the same play, and new issues come from plays, not one-offs (golden rules 7 and 9).
   - **The play checks** (`tools/play_checks.py`, the plays in `data/play_checks.json`; tests.md, "The play checks"): each issue below has its play; a new issue joins with a play and a check that shows it.
     - **Free plays find new issues:** `tools/autoplay.py` on made-up quests beside them; what its report calls out joins the list only with a play that shows it.
     - **The eye's judgements into code checks** where they can be (eye to heuristics), once a few runs have been judged.
   - **Stopping point:** the first run gives the list as it stands; then fixes one at a time, each generic (the asking, the model or its training, or a way to build) and measured on its own play; done when every play passes twice, or the next fix wouldn't change what Russell plays next; then Russell's playtest, then [after the PoC](#after-the-poc-two-stages).
   - **Checked from the log:**
     - **Moving about in and adding to a place:** "we walk along the stone wall" while staying walked 200 m past an 80 m town; "there is a wizard's tower in this town" came only as `only_mentioned`, so nothing was drawn (golden rule 1). Wanted: a place an area that keeps its things, the traveller moving among them ("to the tower", no stretch, out past its edge is leaving), a thing said new joining it at a free spot; the asking or the next retrain's answers. Play: arrive at a village, add a tower, walk to it and back to the inn, everything staying put.
     - **A town built on the road:** an arrival's cottages and lamp posts all at bearing 0, "in a line", stood on the way; a street's houses go either side. Play: arrivals at villages and towns, nothing standing on the way; and no made-up name used before ("Gullhaven" came again).
     - **Footsteps heard twice:** on foot the ride and what's heard round both picked footsteps (5 times a play). Wanted: one sound picked by two layers plays once; what's heard round leaves out the ride's own sound. Play: walking lines, no sound on two layers at once.
     - **Making old things whole holds up what's just said:** a narration doesn't stop the card making earlier plays' things whole (40 to 100 s each; golden rule 5). Play: time from said to made, nothing older made first.
     - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1). Every play: every line has its reading.
     - **The save grows faster than the journey** (about 1.2 KB a narration, rising): a long free play's save size a narration, and what it keeps.
     - **The same ground kept the same:** the storyteller isn't told the ground so far. Play: grass said twice in a row, the same green.
     - **The light sticks:** play: a bright morning said after dusk comes back bright.
     - **A sun said above 60° is drawn at 60°** (the clock's noon): every play: any sun said higher; fixed only if seen.
     - **Land given as a thing:** the expected's "rolling fields", 300 by 400 m, made as one shape round the train. Every play: no thing bigger than its scene; and `tools/expected_try.py`.
   - **Checked from pictures:**
     - **Busy places look empty:** play: a town and a market, the eye saying whether each looks busy and how much is missing.
     - **Far things not seen:** hills at 4 km drawn as a 1.5° hump near the sky's colour, the sea as nothing; "open sky" read as a far thing hiding the mountains; a spire "on the horizon" read as a thing 3 km off. Wanted: far land seen against the sky, the sea as far flat water, names with X, and the asking giving only what's far. Play: skylines, the eye saying whether each far thing said can be seen.
     - **Whole shapes made as boxes:** the hawthorn's whole shape a 1 m box with the bush painted on its sides (its first shape round), a crow on a telegraph pole a box. Play: a lane of hawthorns and a crow on a pole, stopped once they're made whole, the eye saying box or not; find what TRELLIS.2's step does; a whole shape no better than its first not swapped in.
     - **A train made as one stretched wedge:** one coach's picture stretched to 60 m. Wanted: a long thing in carriages made as one carriage repeated, its picture kept to the thing. Play: trains, the eye counting carriages.
     - **Side ways lie flat on slopes:** a road leaving the way runs level into the hillside. Play: hilly ground with a crossing, the eye saying whether the road follows the land.
   - **Measured on the try tools already:**
     - **The design question says what the drawer does:** a part's position is said as its bottom centre but drawn about its middle, and round shapes aren't said to stay round from above; asked as drawn, on `tools/scene_try.py`.
     - **More tunes, and more varied picks:** 9 of the 40 tunes over 68 moments, most "a calm tune for travelling the road"; more CC0 tunes for towns, woods, the moor and mountains, on `tools/music_try.py`, then by ear.
   - **Small jobs, no play needed:**
     - **An overall volume:** a slider on the master bus beside the four.
     - **The story panel names the place** as the map does ("Hartley", not "Thatched Cottage Village").
     - **The text box stays put** when a long line wraps above it (checked by a shot).
     - **What's left from the proof of concept** ([audit.md](audit.md), about 3,800 lines): a file-by-file list of what each is, what still uses it and what would replace it, for Russell to decide on; nothing deleted till it's explained.
   - **Waiting:**
     - **Indoors:** an inn's or a castle's rooms show the open road; [Stage 1](#stage-1-improving-the-uninhabited-world), at least arriving at the door till then.
     - **Small far things** (a hawk, geese) are specks; painted backdrops or billboards ([specialised AIs](plan-details.md#specialised-ais-to-try)) may answer it.

Anything found along the way is noted under "Then: improving", not fixed then; when it's fixed, generically (the asking, the model or its training, or a way to build), measured before and after.

A separate Claude checks each change against the golden rules.

## After the PoC: two stages

The main plan is the AI engine making the world. In this order; everything in them is narrated and written in the language: a new stage adds what the language can say, never code for one kind of content. Set aside for later, off the main plan: [plan-details.md](plan-details.md#set-aside-for-later).

### Stage 1: Improving the uninhabited world
- **One world, not redrawn places:** going back to a place draws its kept things round the end of a new way, a fresh copy of it, not the spot left on the road behind; fine for the PoC (Russell, 20 Dec).
- **Places laid out:** past the basic ground (gardens, yards, a path to each thing), what joins a place's things: streets between buildings, walls, fences and hedges, a green or a square, all written in the language like everything else (asked 20 Dec).
- **More of the expected:** scenes filled in more fully with what anyone would expect there, past the PoC's first pass (asked 20 Dec).
- **Ground worn by use** (lived in, Russell, 21 Dec): trodden earth between doors, the well and the road; mud at gateways; grass thin where feet go and long where they don't. With places laid out.
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place. With it, a building's own windows lit from inside (Russell, 22 Dec: the windows are only painted on a made building's picture, so where they are needs knowing, as going in does).
- **Time passing:** a narration that spans a night or a season, and the world showing it.
- **Payoffs, past the first storybook:** a hand-drawn map, illustrations of places (not just screenshots: made to look like old-timey photos, given our setting, or drawn or painted).
- **Sound and music:**
  - **More sounds:** what the 121 don't fit (hooves on cobbles, a harbour, a waterfall, hail), from Freesound and the sounds waiting on Wikimedia, a few at a time.
  - **Made by AI, like the pictures** (Russell, 20 Dec): a local sound model makes each sound from the storyteller's words in the game; the nearest CC0 sound plays at once and the made one replaces it when ready, as stand-ins and made things do now.
    - **The pipeline** (23 Dec; a try-out headless, 3 to 4 hours, then the game, 4 to 6): what no CC0 sound fits (a pick of "none", or judged rough) gets the nearest CC0 sound at once as its stand-in; the storyteller writes a short sound prompt from its own words, as it writes picture prompts; a local sound model in ComfyUI (Stable Audio Open, or its small version for the 12 GB; its licence checked first) makes 10 to 45 s in quiet moments, as the painter does; cut and crossfaded into a seamless loop (as the ground tiles are) at an even loudness; kept with its words beside the made things and added to the list, so the shortlist and pick find it and it replaces the stand-in. Measured with the sound judge (fits, rough, wrong) and by ear, before and after.
    - **Our own starter sounds:** made by the same model to sit beside or replace the CC0 folder, more in keeping with golden rule 3.
    - **Open, decided then:** keep the CC0 sounds as stand-ins, or remove them once ours cover enough.
- **Inside what you ride:** first person inside the train or carriage, with going inside buildings.
- **Other views:** second person, an onlooker at the place watching you arrive.

### Stage 2: Adding NPCs
- **People in places:** the people a narration puts there, as LLM agents with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices. Open: how narrating and speaking to someone are told apart (two buttons, or inferred from how it's phrased).
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.
