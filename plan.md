# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: the night of 21 Dec, in goals** (Russell, 21 Dec: all seven questions retrained, not just the reading; finished by 10:00, noon at worst; each stage prints its scores so a `/goal` can follow it; nothing pushed overnight; the game keeps today's storyteller till Russell's seen the page and played).
   - **The third goal, overnight** (from about 01:30 to 10:30, noon at worst; the before scores so far in `reports/retrain/2026-12-21/before.md`), in this order:
     - **The other questions' inputs** made for all the reading answers (`tools/questions_make.py make`; design answers placed as the game draws them, each part's position its centre less half its height, whatever the question says), and scorers for stand-ins (the try-out's are by eye), designs (fitting their schema, sizes sensible; no pictures) and picture prompts (how many run away).
     - **Claude answers the rest of the readings** (agents, about 6 at a time: 40 took one about 5 minutes): the other 22 chunks and the long run's own readings (`make --more` first, which keeps what's made), joined and checked.
     - **The rest of the before scores** (the card): stand-ins, designs and picture prompts, once their scorers are written.
     - **Claude answers the other questions:** about 400 designs, 400 picture prompts, 400 expected, 300 place names, 300 stand-ins, 300 sound picks, each checked by its try-out's own checks.
     - **The training** (the card, about 5 hours): about 3,300 answers, 2 epochs; it stops itself if it spills off the card. A failed stage is tried once more, then stops, and the page says what's left.
     - **Into Ollama and measured:** as `waisad-storyteller-2`, the same seven scores after (the sound pick on the same answers file as before, `before_reading_answers.json`), and `reports/retrain/2026-12-21/page.md` with before and after side by side.
     - **Done when** the page is there, every question at least as good as before (or the page says which isn't); then a playtest with it.
2. **Then: what the retrain is for** (each checked on the page and in the playtest):
   - **What's already there:** draft 27's `already_there` in the training answers (untrained, it already marks every one right on the bench), and a thing already there keeping its words ("windmill with turning sails" is designed and made again, though drawn as the one there).
   - **Places named in the answer:** made-up names in the training answers' place, so the naming question can go (asked on its own, 8 of 12 made up; in the answer, none).
   - **Back isn't somewhere new:** arriving back at a place, it says somewhere new in 4 of 6 (the game now goes by the name).
   - **The way back:** told each place's way back (draft 29), the storyteller still rides back in one stretch of its own, and reads "we head back to the mill" as still on the way: training answers that go back the way they came, arriving.
   - **The ride's size:** draft 37's `riding_size_m` in the training answers (untrained: a carriage 2.4 by 5 by 2.4 m, on foot 1.7 m tall).
   - **The ground, the weather, what's heard:** draft 39's `own_ground`, `weather` and `heard` in the training answers, kept short (`own_ground` '' for most things: its answers are a fifth longer, and the hairpin ran out of tokens).
   - **The expected:** expected answers that add other kinds, never more of what's drawn, and ways meeting the way wherever people live, their angles always 10 to 170 (expected draft 6 gives a right turn a negative angle 4 times in 28; untrained, draft 2: 12 of 20; three drafts couldn't stop the repeats).
   - **Scattered things' heights:** draft 36's `height_m` on each scattered thing in the training answers (untrained, every one sensible on the dev set: trees 12 to 18 m, heather 0.6 m, reeds 1.5 m).
   - **A plain opening fills the scene:** "We set off again from the village" got only a way and ground; even a plain setting-off should draw what's round it (seen 20 Dec).
   - **The sides the same as the way:** in a village it said the ground everywhere was "village street", the way's own words and colour, so the road doesn't show (seen 20 Dec, plainer now there are tiles).
   - **Picture prompts running away:** 3 of the first playtest's ran to 2,048 tokens (25 s each: a willow, duckweed); trained shorter, or a shorter cap.
   - **Its untrained questions** (designs, picture prompts, stand-ins: 7 of 30 wrong, a goat as the cowshed) checked.
   - **To check in its playtest:** the Esc menu's "Quiet when the window's behind" (on unless turned off) silencing the game while another window's in front.
   - **Done when** in a playtest the river stays put, the church isn't drawn again, and a change to something there (sails turning, a light coming on) happens to the one in view. The stand-in stays as the net meanwhile.
3. **Then: improving, from what's noted.**
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **The walker faced sideways** (Russell, 20 Dec: after the retrain): a made shape faces however its picture showed it. The storyteller says with each picture prompt which way the thing faces, and the shape is turned by that (TripoSR's viewer is the game's front), for every made thing. Measured by eye on `tools/made_try.py` first.
   - **More sounds:** the 121 are enough for now (Russell, 20 Dec); later, what still doesn't fit (hooves on cobbles, a harbour, a waterfall, hail), from Freesound and the sounds waiting on Wikimedia, a few at a time.
   - **The design question says what the drawer does:** it says a part's position is its bottom centre, but the drawer lifts each part by half its height and turns it about its centre, so a laid or tilted part drawn as asked is wrong (the answering agent, 21 Dec); and it doesn't say round shapes stay round from above. Asked as drawn, measured with `tools/scene_try.py`.
   - **The reader's movement labels checked again:** the join checks each reading against them, and the answering agents bent unsure answers to agree 7 times in 308 while 3 clear ones disagreed ("we continue down the main street": labelled staying); relabel those that disagree.
   - **The reading's question made clearer:** the answering agents found draft 41 unclear in 18 places (starting inside a place, swinging and flapping things, a part's whole brought in, a ford, the driver, riding that clashes with where): a draft that settles them, measured on the bench ([plan-details.md](plan-details.md#what-the-language-must-manage)).
   - **Making slows the game** (the long run, 21 Dec: 50 narrations): while things are painted and shaped the card reached 11.4 GB of 12, busy 100%, the frame rate fell to 9 and readings took 10 to 18 s (3 to 8 s otherwise); making gives way to drawing and reading.
   - **The save grows a little faster than the journey** (same run: 1.7 to 59 KB, about 1.2 KB a narration and rising): see what it keeps.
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
