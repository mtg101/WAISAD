# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: more lived in, to see in play** (Russell, 22 Dec): all built; what's left is seeing it.
   - **To check in play** (built, not yet seen; tick off as seen):
     - **Lights as things:** lanterns and lamps said hanging on a building (by its door, on a bracket) on its wall facing the road, at their said height, glowing in their own colours with a warm light of their said colour round them; those "from dusk" lit one by one as the sun goes down below about 6°, those lit "now" from the start, none seen by day; a lamp on a post or a bonfire glowing where it stands; they settle on the wall once the building's made (not left where its block was). Try "at dusk we come to an inn with a lantern by its door" and wait a few minutes, or "on a dark night we arrive at a village where lamps hang over the shop fronts".
2. **Then: one retrain of everything** (Russell, 22 Dec: once, not after each batch; about 7 to 8 hours of the card and a set of Claude agents' answers each time): the trained 4B learnt language draft 41's readings and expected draft 6's answers.
   - Its reading answers in the game's language then (draft 47: the facing spread, groups 180 and rows 0, what lived in adds, the world beyond and people, and lights as things), measured on `tools/language_try.py` (the facing set, dev, lived in's own and beyond) against the storyteller as it is.
   - Expected answers with what's left mid-job (never a signboard or an animal) and life moving, no example copied, measured on `tools/expected_try.py` against draft 10's 20 of 28 (asked with language draft 46, the same with 47 as the lights are left out; its 14 was with draft 41).
   - **Overnight, as a goal** (Russell, 22 Dec): about 23:00 to 09:30, each stage committed and pushed as it's done; nothing on screen; a stage that fails its measure ends the night there (stage 2 instead keeps draft 47 and goes on), and the morning page says why.
     - **Before it starts:** draft 47 committed by the lamps session (and the docs' tidy with it), and the card free (no KTBT, no game left open).
     - **Stage 1, the measures ready** (about an hour):
       - **The placed-sound judge agreeing with the eye** (`tools/sound_try.py --things`): its silent check fits the eye, but it called 0 of about 90 picked sounds a fit (a church's bells, a smithy's anvil); reworded and scored against the eye's count, so the retrain can be measured on it.
       - **The movement labels checked again:** the 24 of 1,241 readings that fail the join all kept a reading against the label, many unsure ("we continue down the main street": labelled staying; `reports/train/language_d41/failed.json`); relabelled by Claude agents reading blind, so no wrong label is trained in.
     - **Stage 2, the reading's question made clearer** (about 2 hours): draft 48 settles the places the answering agents found unclear (21 Dec, on 68 answers), so the answers it learns from agree; one wording round, kept if at least as good as draft 47 on dev, beyond, facing and lived in:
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
     - **Stage 3, the answers** (about an hour): every reading and every other question built from the game's question as it then is, answered by Claude agents, checked and joined (if agents are refused or rate-limited: a few backed-off tries, then stop and say what's left).
     - **Stage 4, training** (about 5 hours): the 4B on everything, as `waisad-storyteller-3`; stops itself if it spills off the card. Models and answers stay private: nothing of them committed.
     - **Stage 5, measured and switched** (about 1½ hours): every score below, before and after, on a morning page; then the new one copied over `waisad-storyteller`, so F5 plays it, and the one before kept as `waisad-storyteller-2` to compare with or go back to.
   - **Put right in this one**, measured on the same seven scores; the last retrain's two losses (the page, 21 Dec) first:
     - **Made-up place names (8 of 12 to 2 of 12):** every training answer's place was already a name and 67 of 106 copied it; place-name questions with the place put as a description ("the large village"), so making a name up is practised.
     - **Sound pick (149 to 140 of 222):** the new model says "none" 12 times, mostly honestly (hail, bees: nothing in the library); see whether the score should count an honest "none" apart from a wrong pick.
     - **Only what flies flies away** (22 Dec, draft 44): the storyteller as it is had a carter on his cart and a shepherd fly away as the traveller came (draft 45, saying so, made it worse); training answers where people leaving walk or drive off; measured on the "lived" set (`tools/language_try.py --set lived`, draft 44 14 of 24).
     - **Drafts 46 and 47's misses** (22 Dec, `tools/language_try.py --set beyond`, 25 of 36): lanterns put out at first light still lit, a noon village's lamps not said lit from dusk, a spire seen far off left out or built as a thing, smoke ahead missed, and a turn that names no direction leaving the heading as it was (3 of 4); training answers with lights lit only when they would be, far things only in `far_off`, the heading turned with the way. And expected things with their lights (left out now: with draft 46's lamps expected fell from 20 to 12 of 28).
     - **Only the time or weather changing isn't leaving** (22 Dec, play): stopped at Hartley's, "night falls" was read as rolling on from it (our own reader said staying, and disagreed); training answers where a narration of only the time or weather keeps the traveller where they are.
     - **Readings with many things round the traveller run long** (22 Dec, play at Hartley's): with 8 or more things round them, 5 of 15 readings ran past 2,048 tokens giving every thing again (the limit's 3,072 now); training answers that give the things already there briefly, measured on how long readings with 10 or more round them run.
     - **Placed sounds' question** (22 Dec, `THING_ASK`): the 160 things from play, Claude agents' answers; measured on `tools/sound_try.py --things` by eye (16 wrong of 160), and by its judge once that agrees with the eye.
   - **Done when** each measures at least as well as before (where one doesn't, it's put right in the next answers, or Russell goes back to `waisad-storyteller-2`), and a playtest finds lived in in play, the river stays put, the church isn't drawn twice, and a change happens to the thing in view.
3. **Then: music, the storybook and land with shape** (Russell, 22 Dec), after the retrain:
   - **Music always playing** (Russell, 20 Dec): a backing track that never stops and changes as the scene does, not music now and then when something calls for it; a small set of CC0 tracks, picked by mood as sounds are now.
   - **A storybook of the journey, a first one:** a page of the narrations with a picture of each place, so a play went somewhere.
   - **Land with shape drawn** (Russell, 22 Dec: said in draft 46, before the retrain; drawn after, 3 to 5 hours): rolling ground, a valley, a ridge to come over, as the storyteller says them (now flat off the way): every arrival a reveal; ground that isn't flat, and the way and things sitting on its slopes.
4. **Then: improving, from what's noted.**
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **The design question says what the drawer does:** it says a part's position is its bottom centre, but the drawer lifts each part by half its height and turns it about its centre, so a laid or tilted part drawn as asked is wrong (the answering agent, 21 Dec); and it doesn't say round shapes stay round from above. Asked as drawn, measured with `tools/scene_try.py`.
   - **The save grows a little faster than the journey** (same run: 1.7 to 59 KB, about 1.2 KB a narration and rising): see what it keeps.
   - **Smoke from chimneys read as three things** (play, 22 Dec, Hartley): "smoke drifting from the chimneys" gave 6 free-standing 6 m chimneys apart from the cottages, 6 solid 4 m smoke shapes flying in circles, and smoke everywhere like weather, none of it from a chimney; the reading should keep a chimney part of its house and give smoke as particles from it. Likewise "an inn sign creaks on its bracket" gave a sign hanging in the air on nothing (`hangs_on` empty) and no inn. Asked or trained, measured on `tools/language_try.py`.
   - **A train made as one stretched wedge** (play, 22 Dec): read as 60 m long, designed as one 25 m coach, its picture (one coach seen three-quarters on, with "a painted inn sign" from the scene before) made into a shape and stretched to 60 m: a long thing in carriages to be made as one carriage repeated, and the picture's question kept to the thing.
   - **A large city read as "Hartley"**, the village just left (play, 22 Dec): the reading said somewhere new but gave the last place's name, and going back goes by the name alone, so the village's 11 kept things were drawn round the city. Asked or trained, as made-up names are (going back can't go by the reading's "somewhere new": back, it said new in 4 of 6).
   - **What's left from the proof of concept, explained before anything goes** (Russell, 22 Dec: nothing deleted till it's explained): [audit.md](audit.md) lists about 3,800 lines of list-style code from 4 to 11 Dec; some of what uses it is still needed (the suggestions' bench in `tools/bench.py --suggestions`, `read_language`), so first a file-by-file list of what each is, what still uses it and what would replace it, for Russell to decide on.
   - **The story panel names the place by its reading** ("stopped at Thatched Cottage Village") while the map calls it Hartley: the panel to show the place's name.
   - **The scene right:** what's still wrong in what's drawn, each measured before and after (the bench, pictures judged blind, or a playtest), and fixed in the asking, the model or a way to build.
     - **The light sticks:** once dusk is said, the storyteller's told the sun's height and keeps it, even for "bright sunlight" (seen with the 9B on 15 Dec; checked again with the trained 4B before anything's done). Since draft 46 it's also told which way the sun's going, and the clock moves the light on, travelling or staying, so see in play whether a bright morning said after dusk still comes back dark.
     - **A sun said above 60° is drawn at 60°** (the golden-rule review, 22 Dec): the clock's noon is 60°, so a higher sun is drawn lower than said; the clock's day sized to the sun said, if it's ever seen.
     - **What the answer leaves out or misplaces** (seen with the 9B; checked again on the trained 4B's bench answers first): a walled town as two lengths of wall, a doorway inside the inn, "on a ridge" 45 m in the air, "over the bridge and on along the river" with no river. Things said to be on the right went left about 1 time in 3.
     - **The reading names what the answer leaves out:** "a dense forest on both sides" came as only leaves on the ground (17 Dec), the waterfall before it; for the retrain's answers.
     - **The same ground kept the same:** the storyteller isn't told the ground so far, so grass said again may come back another green. Tell it, measured over two narrations in a row.
     - **Indoors:** an inn's or a castle's rooms show the open road; till going inside ([Stage 1](#stage-1-improving-the-uninhabited-world)), at least arriving at the door.
     - **Small far things:** a hawk or geese far off are specks; painted backdrops or billboards ([specialised AIs](plan-details.md#specialised-ais-to-try)) may answer it.
     - **Busy places look empty:** a town or a market shows a few things; the expected filled in (built 20 Dec) adds some; the next playtest says how many more are wanted.
   - **Done when** a playtest after the retrain finds nothing here worth doing before the stages; then [after the PoC](#after-the-poc-two-stages).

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
    - **Our own starter sounds:** made by the same model to sit beside or replace the CC0 folder, more in keeping with golden rule 3.
    - **Open, decided then:** keep the CC0 sounds as stand-ins, or remove them once ours cover enough.
- **Inside what you ride:** first person inside the train or carriage, with going inside buildings.
- **Other views:** second person, an onlooker at the place watching you arrive.

### Stage 2: Adding NPCs
- **People in places:** the people a narration puts there, as LLM agents with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices. Open: how narrating and speaking to someone are told apart (two buttons, or inferred from how it's phrased).
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.
