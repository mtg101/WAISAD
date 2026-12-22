# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: lived in, played** (Russell, 21 Dec): expected draft 10 is in the game (things left mid-job, small life moving: [llm-tuning.md](llm-tuning.md)); a playtest says whether it reads as lived in.
   - **First, shapes kept across plays** (Russell, 22 Dec): after a reload, every thing made in an earlier play is shaped again before anything new is (8 things, about 35 s, at Market Town).
     - Why: a thing's design (its parts, which the drawer needs) isn't saved, only what's made from its picture; the player waits on work already done (golden rule 5).
     - How: each design kept beside what's made and loaded with it, so a thing made before is drawn at once with nothing to shape.
     - Done when a reload at a place shapes nothing already made (the log shows no design for them) and the tests cover it.
   - **Then, each its own way** (Russell, 22 Dec): before the playtest, since every horse, pigeon and cat in a town facing one way is spooky, while a row of market stalls lined up is right.
     - Why: the language gives a group one `facing_deg` and the drawer turns every one of it that way; the model can't say otherwise.
     - How (golden rules 3 and 4: the model says, code draws): the language says how much a group's facings vary (0 all one way, like stalls in a row; up to 180, each its own way, like grazing animals), each drawn turned within it, seeded.
     - Measured on the bench before and after (rule 7); done when grouped creatures face their own ways and lined-up things still line up.
   - **Then the retrain:** the trained 4B learnt draft 6's answers; answers with what's left mid-job (never a signboard or an animal) and life moving, no example copied, then measured on `tools/expected_try.py` against draft 10's 14 of 28.
   - **What the next playtest checks:**
      - a journey saved at a place reopens stopped there, among its things (not leaving it)
      - options set once are still set on the next launch (the tests had been saving the defaults over them)
      - the debug window's list keeps what's waiting in view as things are made (finished things go after a minute)
      - each its own way: animals and people in a group face different ways, while rows (stalls, a fence, houses along a street) still line up
      - lived in (expected draft 10, in the game): things left mid-job by people where they live and work, small life moving about (birds circling, a cat crossing), none of the first in wild country; how often they look wrong (a signboard as work left, the copied woodpile)
      - inspecting while stopped: the dot green over something to pick, A (or a click) on a thing circles it with the left stick (up and down nearer and further), the right stick still looks round, LB and RB hop to the next, B, clicking the right stick or setting off goes back; the controls in the top left show only what works at the time
      - the list shows everything waiting (things passed on the road, everything to be made whole), each with its stage, in the order it'll be done; the tables read at a glance (the squares' colours, the tags)
      - closing with X ends the game within 10 s; if it sits there again, the log's last lines (after `quitting`) show where
   - **Done when** a playtest has checked those, and the river stays put, the church isn't drawn twice, a change happens to the thing in view.
2. **Then: improving, from what's noted.**
   - **The next retrain's two losses** (the page, 21 Dec), measured on the same seven scores:
     - **Made-up place names (8 of 12 to 2 of 12):** every training answer's place was already a name and 67 of 106 copied it; place-name questions with the place put as a description ("the large village"), so making a name up is practised.
     - **Sound pick (149 to 140 of 222):** the new model says "none" 12 times, mostly honestly (hail, bees: nothing in the library); see whether the score should count an honest "none" apart from a wrong pick.
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **The design question says what the drawer does:** it says a part's position is its bottom centre, but the drawer lifts each part by half its height and turns it about its centre, so a laid or tilted part drawn as asked is wrong (the answering agent, 21 Dec); and it doesn't say round shapes stay round from above. Asked as drawn, measured with `tools/scene_try.py`.
   - **The reader's movement labels checked again:** the join checks each reading against them, and the answering agents bent unsure answers to agree several times, and the 24 of 1,241 that still fail are all readings kept against the label, many unsure ("we continue down the main street": labelled staying; `reports/train/language_d41/failed.json`); relabel those that disagree.
   - **The reading's question made clearer:** the answering agents found draft 41 unclear in 18 places (starting inside a place, a part's whole brought in, a ford, the driver, riding that clashes with where): a draft that settles them, measured on the bench ([plan-details.md](plan-details.md#what-the-language-must-manage)).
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
- **Lived in** (Russell, 21 Dec), each said by the model and drawn by code:
  - **Ground worn by use:** trodden earth between doors, the well and the road; mud at gateways; grass thin where feet go and long where they don't. With places laid out.
  - **Signs of people before people:** lit windows chosen house by house, lights coming on one by one at dusk, far-off figures walking a lane as painted cards; a bridge to Stage 2.
  - **A countryside that holds together:** the storyteller keeps a short note of the region (its stone, roofs, trees, how people build), carried from scene to scene, so the next village looks like a neighbour of the last.
  - **The world going on while you look round:** smoke drifting, the light shifting, a cart leaving the yard; a place keeps changing after it's built.
  - **Swinging and flapping:** washing on a line, flags, an inn sign; the language has no way to say it yet ([plan-details.md](plan-details.md#what-the-language-must-manage)).
  - **Things that react to the traveller:** geese scattering as you come, a dog looking up.
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place.
- **Time passing:** a narration that spans a night or a season, and the world showing it.
- **Payoffs:** a storybook of the journey, with hand-drawn map, maybe illustrations of places (not just screenshots - made to look like old-timey photos (given our setting) or drawn/painted)
- **Sound and music:**
  - **Placed:** past the basic three layers, sounds placed where they come from (the mill wheel by the mill).
  - **More sounds:** what the 121 don't fit (hooves on cobbles, a harbour, a waterfall, hail), from Freesound and the sounds waiting on Wikimedia, a few at a time.
  - **Music always playing** (Russell, 20 Dec): a backing track that never stops and changes as the scene does, not music now and then when something calls for it.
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
