# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: the big playtest** (Russell, 20 Dec): every change below built, then one long playtest of them all, before the long run and the retrain.
   - **What you ride in** (built): you see the carriage you ride from behind, a block then its shape; changing to a boat ("we board a barge") changes it. A train drawn at a station, then boarded, still stays behind: the storyteller saying which thing is boarded (as `already_there` says which is there) would let the one there be the ride, if the playtest shows it matters.
   - **Sizes** (built): trees tower over the carriage and stand taller than a cottage; scattered things (stones, reeds, undergrowth) at their own size, not a metre each.
   - **The ground** (built, draft 39): a cottage has its garden round it and a path to the road, and an inn its yard (6 of 8 on paper; the cottage's path the miss). A row of cottages gets no gardens (a patch is drawn only round one thing), and a path is always the road's colour.
   - **Weather** (built, draft 39): "it starts to rain" brings rain falling round you, and no rain-shaped things on the ground; it keeps raining till the weather changes.
   - **Sound** (built: 23 CC0 sounds, the storyteller picking from the embedder's shortlist, about 6 of 112 wrong on paper): a river sounds like a river, the carriage clatters, and "a fiddler strikes up a jig" brings music; each layer fades as it changes. Narrating aloud with music playing: check whisper still hears you, not the fiddler.
   - **The paper scores are generous:** the ground's 6 of 8, the weather's and what's heard 16 of 16, and the expected's 12 of 20 were scored on narrations much like the prompts' own examples (a cottage's garden, a fine drizzle, a fiddler's jig; "lone", "nothing else"), with none held back; the playtest is the real score.
   - **More sounds** (found missing, not built): no CC0 church bells, cart or carriage wheels, steam train, oars, footsteps, sea or dogs were found as single files (some are in archives this PC can't open yet); the next sounds to gather, if the playtest misses them.
   - **The expected** (built, expected draft 2: 12 of 20 on paper): a scene settles, then fills in with what anyone would expect: a village has more than what was named, a road has lanes leaving it, a forest isn't one kind of tree. Watch for more of what's already there (oaks round a glade of oaks), and for the scene jumping as it's redrawn.
   - **Found in the first session** (20 Dec, to fix before the long run, in this order):
     - **GitHub's sound test:** 3 failures on GitHub, none here (every pick timed out): the test now sets the fake AI's thinking time itself; to commit and check.
     - **Sound too loud, and no levels:** the sounds drown the storyteller; a level each for what's round you, the ride and music, in the options beside the storyteller's.
     - **The boat faced sideways:** what you ride must face along the way.
     - **Stuttering:** the frame rate isn't shown anywhere (the overlay gave none), so first a frame-rate readout and the slowest frames in the log, then the cause (7 of 12 GB on the card, so not memory).
     - **Side ways never seen:** the expected asked for four in the session ("farm track" twice, "dirt road up the river" twice) and none showed: the drawing, not the asking.
     - **Back at a place, not on the map:** arriving back puts you somewhere new on the map, not at the place.
     - **No crossings, junctions or rivers meeting:** the way is one line; the language can't say a crossroads, a fork, or a river joining or splitting, so a place has never had two different ways to it (the map's two connections untested). A new draft of the language and the drawing, measured.
     - **Picture prompts running away:** 3 ran to 2,048 tokens (25 s each: a willow, duckweed); for the retrain, or a shorter cap.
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
   - **The expected:** expected answers that add other kinds, never more of what's drawn, and side ways in farmland and villages (untrained, draft 2: 12 of 20; three drafts couldn't stop the repeats).
   - **Scattered things' heights:** draft 36's `height_m` on each scattered thing in the training answers (untrained, every one sensible on the dev set: trees 12 to 18 m, heather 0.6 m, reeds 1.5 m).
   - **A plain opening fills the scene:** "We set off again from the village" got only a way and ground; even a plain setting-off should draw what's round it (seen 20 Dec).
   - **The sides the same as the way:** in a village it said the ground everywhere was "village street", the way's own words and colour, so the road doesn't show (seen 20 Dec, plainer now there are tiles).
   - **Its untrained questions** (designs, picture prompts, stand-ins: 7 of 30 wrong, a goat as the cowshed) checked.
   - **Done when** in a playtest the river stays put, the church isn't drawn again, and a change to something there (sails turning, a light coming on) happens to the one in view. The stand-in stays as the net meanwhile.
4. **Then: improving, from what's noted.**
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **The scene right:** what's still wrong in what's drawn, in [plan-details.md](plan-details.md#the-scene-right).
   - **Done when** a playtest after the retrain finds nothing here worth doing before the stages; then [after the PoC](#after-the-poc-two-stages).

Anything found along the way is noted under "Then: improving", not fixed then; when it's fixed, generically (the asking, the model or its training, or a way to build), measured before and after.

A separate Claude checks each change against the golden rules.

## After the PoC: two stages

The main plan is the AI engine making the world. In this order; everything in them is narrated and written in the language: a new stage adds what the language can say, never code for one kind of content. Set aside for later, off the main plan: [plan-details.md](plan-details.md#set-aside-for-later).

### Stage 1: Improving the uninhabited world
- **One world, not redrawn places:** going back to a place draws its kept things round the end of a new way, a fresh copy of it, not the spot left on the road behind; fine for the PoC (Russell, 20 Dec).
- **Places laid out:** past the basic ground (gardens, yards, a path to each thing), what joins a place's things: streets between buildings, walls, fences and hedges, a green or a square, all written in the language like everything else (asked 20 Dec).
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place.
- **Time passing:** a narration that spans a night or a season, and the world showing it.
- **Payoffs:** a storybook of the journey, with hand-drawn map, maybe illustrations of places (not just screenshots - made to look like old-timey photos (given our setting) or drawn/painted)
- **Sound, fuller:** past the basic three layers, sounds placed where they come from (the mill wheel by the mill).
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
