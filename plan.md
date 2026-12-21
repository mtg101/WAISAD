# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: play the retrained storyteller** (Russell, 21 Dec)
   - **`waisad-storyteller-2` is in Ollama, measured:** five of seven questions better, place names and sound pick worse ([reports/retrain/2026-12-21/page.md](reports/retrain/2026-12-21/page.md)).
   - **In the game for the playtest** (21 Dec): copied over `waisad-storyteller` in Ollama, the old one kept as `waisad-storyteller-1`; if the playtest says go back, `ollama cp waisad-storyteller-1 waisad-storyteller`.
   - **First, from the playtest (Russell, 21 Dec: "jarring"), in order** (the makers tried before the facing's tuned: a new maker may change it):
     - **Whole from every side** (the camera circles the ride): TRELLIS.2 and Hunyuan3D mini downloaded and tried against TripoSR on the same pictures ([plan-details.md](plan-details.md#specialised-ais-to-try)), judged by eye from four sides and timed against the card's 12 GB. If better but slower, made in stages: TripoSR's shape at once, the better one replacing it when ready.
     - **The ride faces the way it goes** (the walker faced left, the carriage pointed at the roadside), for every made thing: each picture asked from one known view, front three-quarter (what image-to-3D builds best from), and the shape turned so that front is the way it goes. A camera rule, not content; no retrain. Measured by eye on `tools/made_try.py`, then in play.
   - **What the playtest checks:**
     - Things already there marked, and keeping their words.
     - Made-up place names in the answer.
     - Going back: not somewhere new, back the way it came, arriving.
     - Picture prompts that end (29 of 30 did on the page).
     - The ride's size, scattered things' heights.
     - The ground, the weather, what's heard, kept short.
     - The expected: other kinds, ways meeting at 10 to 170 degrees.
     - A plain opening still fills the scene.
     - The sides not the same ground as the way.
     - Better stand-ins and design sizes.
     - "Quiet when the window's behind" works.
   - **Done when** a playtest has checked those, and the river stays put, the church isn't drawn twice, a change happens to the thing in view.
2. **Then: improving, from what's noted.**
   - **The next retrain's two losses** (the page, 21 Dec), measured on the same seven scores:
     - **Made-up place names (8 of 12 to 2 of 12):** every training answer's place was already a name and 67 of 106 copied it; place-name questions with the place put as a description ("the large village"), so making a name up is practised.
     - **Sound pick (149 to 140 of 222):** the new model says "none" 12 times, mostly honestly (hail, bees: nothing in the library); see whether the score should count an honest "none" apart from a wrong pick.
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **More sounds:** the 121 are enough for now (Russell, 20 Dec); later, what still doesn't fit (hooves on cobbles, a harbour, a waterfall, hail), from Freesound and the sounds waiting on Wikimedia, a few at a time.
   - **The design question says what the drawer does:** it says a part's position is its bottom centre, but the drawer lifts each part by half its height and turns it about its centre, so a laid or tilted part drawn as asked is wrong (the answering agent, 21 Dec); and it doesn't say round shapes stay round from above. Asked as drawn, measured with `tools/scene_try.py`.
   - **The reader's movement labels checked again:** the join checks each reading against them, and the answering agents bent unsure answers to agree several times, and the 24 of 1,241 that still fail are all readings kept against the label, many unsure ("we continue down the main street": labelled staying; `reports/train/language_d41/failed.json`); relabel those that disagree.
   - **The reading's question made clearer:** the answering agents found draft 41 unclear in 18 places (starting inside a place, swinging and flapping things, a part's whole brought in, a ford, the driver, riding that clashes with where): a draft that settles them, measured on the bench ([plan-details.md](plan-details.md#what-the-language-must-manage)).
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
