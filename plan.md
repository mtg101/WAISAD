# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: the big playtest** (Russell, 20 Dec): the jobs below built, then one long playtest of everything since the first, before the long run and the retrain.
   - **Before it, in order:**
     - **Ways meeting the way, expected too** (Russell, 20 Dec): forks, joins and crossroads along the journey even unsaid. The expected's side ways become the language's own (both sides for a crossing; by land or water), and its asking says ways meet wherever people live, none in wild country. Measured on `tools/expected_try.py`, at most 3 drafts; done when the lived-in narrations get one and the wild ones none.
     - **A bigger CC0 sound library:** the 23 sounds are too few. Aimed at coverage, with 250 as the ceiling: how many heard phrases (`tools/sound_try.py`) get a sound that fits. Biggest gaps first (footsteps, bells, wheels, a steam train, oars, the sea, dogs, farm animals). Done at about 9 in 10, or when CC0 sources run dry.
     - **GitHub's sound test:** fails only on GitHub (every pick times out; GitHub draws about 10 frames a second). The test now prints the sound's state when it fails: read it on the next push.
   - **To check in the playtest** (built since the first, not yet seen):
     - **Sound:** quieter, with a level each for what's round you, the ride and music in the options.
     - **The ride:** a boat made from a picture faces along the way.
     - **The frame rate:** on the progress line and in the log (`frames`, every 10 s).
     - **Ways meeting the way, said** (draft 41): a crossroads, a fork, a lane, a brook joining, a railway crossing, at the road's height (each logged in `side_ways_drawn`).
     - **The ground:** a garden or yard round each of a group (a village's cottages); a cottage's path to the road (the miss on paper) and its colour (always the road's).
     - **Journeys:** carry on one or begin a new one at the start, the storyteller loading meanwhile; Delete asks twice; the old save is the first journey.
     - **The map:** M or a click on the mini-map opens it; back at a place, you're on its dot; places kept with no way to them are lone dots.
     - **The sky:** a sun where the light comes from, clouds, and at night a moon and stars.
   - **Done when** each is seen right or noted under "Then: improving" (a whole step wrong goes back to be fixed before the long run).
2. **Then: a long run overnight** (asked 20 Dec): tests and playtests are short; a long journey grows the kept world, the made things and the save, and nothing yet shows whether the game slows, fills the card or runs out of memory as they pile up (golden rule 7).
   - **One long journey:** `tools/night_ride.py`'s way of playing the game (in a window kept behind), but one journey of a few hundred narrations, logging the game's memory, the card's, the frame rate and the save's size every minute, and how long each reading waits on the one model now also asked the expected and the sounds.
   - **A morning page:** each of them against the narrations so far, with anything that only climbs called out.
   - **Done when** a night's run gives that page, and anything that climbs is noted under "Then: improving".
3. **Then: the retrain**, after the big playtest and the long run (Russell, 20 Dec): one retrain for everything noted, including the answers' new ground, weather, sound and expected words, then a playtest.
   - **What's already there:** draft 27's `already_there` in the training answers (untrained, it already marks every one right on the bench), and a thing already there keeping its words ("windmill with turning sails" is designed and made again, though drawn as the one there).
   - **Places named in the answer:** made-up names in the training answers' place, so the naming question can go (asked on its own, 8 of 12 made up; in the answer, none).
   - **Back isn't somewhere new:** arriving back at a place, it says somewhere new in 4 of 6 (the game now goes by the name).
   - **The way back:** told each place's way back (draft 29), the storyteller still rides back in one stretch of its own, and reads "we head back to the mill" as still on the way: training answers that go back the way they came, arriving.
   - **The ride's size:** draft 37's `riding_size_m` in the training answers (untrained: a carriage 2.4 by 5 by 2.4 m, on foot 1.7 m tall).
   - **The ground, the weather, what's heard:** draft 39's `own_ground`, `weather` and `heard` in the training answers, kept short (`own_ground` '' for most things: its answers are a fifth longer, and the hairpin ran out of tokens).
   - **The expected:** expected answers that add other kinds, never more of what's drawn, and ways meeting the way wherever people live (untrained, draft 2: 12 of 20; three drafts couldn't stop the repeats).
   - **Scattered things' heights:** draft 36's `height_m` on each scattered thing in the training answers (untrained, every one sensible on the dev set: trees 12 to 18 m, heather 0.6 m, reeds 1.5 m).
   - **A plain opening fills the scene:** "We set off again from the village" got only a way and ground; even a plain setting-off should draw what's round it (seen 20 Dec).
   - **The sides the same as the way:** in a village it said the ground everywhere was "village street", the way's own words and colour, so the road doesn't show (seen 20 Dec, plainer now there are tiles).
   - **Picture prompts running away:** 3 of the first playtest's ran to 2,048 tokens (25 s each: a willow, duckweed); trained shorter, or a shorter cap.
   - **Its untrained questions** (designs, picture prompts, stand-ins: 7 of 30 wrong, a goat as the cowshed) checked.
   - **Done when** in a playtest the river stays put, the church isn't drawn again, and a change to something there (sails turning, a light coming on) happens to the one in view. The stand-in stays as the net meanwhile.
4. **Then: improving, from what's noted.**
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **The walker faced sideways** (Russell, 20 Dec: after the retrain): a made shape faces however its picture showed it. The storyteller says with each picture prompt which way the thing faces, and the shape is turned by that (TripoSR's viewer is the game's front), for every made thing. Measured by eye on `tools/made_try.py` first.
   - **The scene right:** what's still wrong in what's drawn, in [plan-details.md](plan-details.md#the-scene-right).
   - **Done when** a playtest after the retrain finds nothing here worth doing before the stages; then [after the PoC](#after-the-poc-two-stages).

Anything found along the way is noted under "Then: improving", not fixed then; when it's fixed, generically (the asking, the model or its training, or a way to build), measured before and after.

A separate Claude checks each change against the golden rules.

## After the PoC: two stages

The main plan is the AI engine making the world. In this order; everything in them is narrated and written in the language: a new stage adds what the language can say, never code for one kind of content. Set aside for later, off the main plan: [plan-details.md](plan-details.md#set-aside-for-later).

### Stage 1: Improving the uninhabited world
- **One world, not redrawn places:** going back to a place draws its kept things round the end of a new way, a fresh copy of it, not the spot left on the road behind; fine for the PoC (Russell, 20 Dec).
- **Places laid out:** past the basic ground (gardens, yards, a path to each thing), what joins a place's things: streets between buildings, walls, fences and hedges, a green or a square, all written in the language like everything else (asked 20 Dec).
- **More of the expected:** scenes filled in more fully with what anyone would expect there, past the PoC's first pass (asked 20 Dec).
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place.
- **Time passing:** a narration that spans a night or a season, and the world showing it.
- **Payoffs:** a storybook of the journey, with hand-drawn map, maybe illustrations of places (not just screenshots - made to look like old-timey photos (given our setting) or drawn/painted)
- **Sound, fuller:** past the basic three layers, sounds placed where they come from (the mill wheel by the mill).
- **Music always playing** (Russell, 20 Dec): a backing track that never stops and changes as the scene does, not music now and then when something calls for it (fine for the PoC).
- **Sound made by AI, like the pictures** (Russell, 20 Dec): a local sound model makes each sound from the storyteller's words in the game; the nearest CC0 sound plays at once and the made one replaces it when ready, as stand-ins and made things do now. We know how from the picture engine, so it waits till after the PoC.
  - **Our own starter sounds:** made by the same model to sit beside or replace the CC0 folder, more in keeping with golden rule 3.
  - **Open, decided then:** keep the CC0 sounds as stand-ins, or remove them once ours cover enough.
- **Inside what you ride:** first person inside the train or carriage, with going inside buildings.
- **Other views:** second person, an onlooker at the place watching you arrive.

### Stage 2: Adding NPCs
- **People in places:** the people a narration puts there, as LLM agents with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices. Open: how narrating and speaking to someone are told apart (two buttons, or inferred from how it's phrased).
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.
