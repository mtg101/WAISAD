# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: more lived in, to see in play** (Russell, 22 Dec): all built; what's left is seeing it.
   - **To check in play** (built, not yet seen; tick off as seen):
     - **The light moving on:** stopped a while, the sun sinks (or climbs) as the storyteller said it was going, about 4 degrees a minute, with no stutter as the sky's drawn again every few seconds (the frames log); the next narration goes on from the time it's got to.
     - **Lamps:** at dusk and night, warm windows on the way side of houses and inns, on their walls (not floating out at the eaves), lit one by one as the sun goes down (not barns or ruins); none seen by day. Try "at dusk we came to a hamlet" and wait.
     - **The skyline:** far hills, a spire or smoke said far off drawn as soft silhouettes past the ground (each a plain hump, smoke too: too flat, too bright at dusk?). Only what a narration says is seen far off: try "far off across the vale a spire stood on a ridge".
     - **North:** the map turned so north is at its top, N there, once a narration's read; "we turn north" points the way up the map, and the map doesn't spin through turns that name no direction.
     - **Far figures as cards:** a small thing (a walker, a dog) more than 90 m off shown as its picture on a card, its shape again as you come near (its background really cleared, whatever colour it was painted on; no hitch as it's made).
2. **Then: one retrain of everything** (Russell, 22 Dec: once, not after each batch; about 7 to 8 hours of the card and a set of Claude agents' answers each time): the trained 4B learnt language draft 41's readings and expected draft 6's answers.
   - Its reading answers in the game's language then (draft 46: the facing spread, groups 180 and rows 0, what lived in adds, and the world beyond and people), measured on `tools/language_try.py` (the facing set, dev, lived in's own and beyond) against the storyteller as it is.
   - Expected answers with what's left mid-job (never a signboard or an animal) and life moving, no example copied, measured on `tools/expected_try.py` against draft 10's 14 of 28.
   - **The last retrain's two losses, put right in this one** (the page, 21 Dec), measured on the same seven scores:
     - **Made-up place names (8 of 12 to 2 of 12):** every training answer's place was already a name and 67 of 106 copied it; place-name questions with the place put as a description ("the large village"), so making a name up is practised.
     - **Only what flies flies away** (22 Dec, draft 44): the storyteller as it is had a carter on his cart and a shepherd fly away as the traveller came (draft 45, saying so, made it worse); training answers where people leaving walk or drive off; measured on the "lived" set (`tools/language_try.py --set lived`, draft 44 14 of 24).
     - **Draft 46's misses** (22 Dec, `tools/language_try.py --set beyond`, 20 of 28): windows lit at noon, a spire seen far off left out or built as a thing, smoke ahead missed, and a turn that names no direction leaving the heading as it was (3 of 4); training answers with lit windows only in the dark, far things only in `far_off`, the heading turned with the way. And expected things with their lamps (left out now: with them expected fell from 20 to 12 of 28).
     - **Placed sounds' question** (22 Dec, `THING_ASK`): the 160 things from play, Claude agents' answers; measured on `tools/sound_try.py --things` by eye (16 wrong of 160), once its judge agrees with the eye.
     - **Sound pick (149 to 140 of 222):** the new model says "none" 12 times, mostly honestly (hail, bees: nothing in the library); see whether the score should count an honest "none" apart from a wrong pick.
   - **Done when** each measures at least as well as before, and a playtest finds lived in in play, the river stays put, the church isn't drawn twice, and a change happens to the thing in view.
3. **Then: music, the storybook and land with shape** (Russell, 22 Dec), after the retrain:
   - **Music always playing** (Russell, 20 Dec): a backing track that never stops and changes as the scene does, not music now and then when something calls for it; a small set of CC0 tracks, picked by mood as sounds are now.
   - **A storybook of the journey, a first one:** a page of the narrations with a picture of each place, so a play went somewhere.
   - **Land with shape drawn** (Russell, 22 Dec: said in draft 46, before the retrain; drawn after, 3 to 5 hours): rolling ground, a valley, a ridge to come over, as the storyteller says them (now flat off the way): every arrival a reveal; ground that isn't flat, and the way and things sitting on its slopes.
4. **Then: improving, from what's noted.**
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **The design question says what the drawer does:** it says a part's position is its bottom centre, but the drawer lifts each part by half its height and turns it about its centre, so a laid or tilted part drawn as asked is wrong (the answering agent, 21 Dec); and it doesn't say round shapes stay round from above. Asked as drawn, measured with `tools/scene_try.py`.
   - **The reader's movement labels checked again:** the join checks each reading against them, and the answering agents bent unsure answers to agree several times, and the 24 of 1,241 that still fail are all readings kept against the label, many unsure ("we continue down the main street": labelled staying; `reports/train/language_d41/failed.json`); relabel those that disagree.
   - **The reading's question made clearer:** the answering agents found draft 41 unclear in 18 places (starting inside a place, a part's whole brought in, a ford, the driver, riding that clashes with where): a draft that settles them, measured on the bench ([plan-details.md](plan-details.md#what-the-language-must-manage)).
   - **The save grows a little faster than the journey** (same run: 1.7 to 59 KB, about 1.2 KB a narration and rising): see what it keeps.
   - **Smoke from chimneys read as three things** (play, 22 Dec, Hartley): "smoke drifting from the chimneys" gave 6 free-standing 6 m chimneys apart from the cottages, 6 solid 4 m smoke shapes flying in circles, and smoke everywhere like weather, none of it from a chimney; the reading should keep a chimney part of its house and give smoke as particles from it. Likewise "an inn sign creaks on its bracket" gave a sign hanging in the air on nothing (`hangs_on` empty) and no inn. Asked or trained, measured on `tools/language_try.py`.
   - **A train made as one stretched wedge** (play, 22 Dec): read as 60 m long, designed as one 25 m coach, its picture (one coach seen three-quarters on, with "a painted inn sign" from the scene before) made into a shape and stretched to 60 m: a long thing in carriages to be made as one carriage repeated, and the picture's question kept to the thing.
   - **A large city read as "Hartley"**, the village just left (play, 22 Dec): the reading said somewhere new but gave the last place's name, and going back goes by the name alone, so the village's 11 kept things were drawn round the city. Asked or trained, as made-up names are (going back can't go by the reading's "somewhere new": back, it said new in 4 of 6).
   - **The story panel names the place by its reading** ("stopped at Thatched Cottage Village") while the map calls it Hartley: the panel to show the place's name.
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
- **Ground worn by use** (lived in, Russell, 21 Dec): trodden earth between doors, the well and the road; mud at gateways; grass thin where feet go and long where they don't. With places laid out.
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place.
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
