# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: what you ride in, seen** (asked 20 Dec): today in a carriage nothing of it shows, and a train drawn at a station stays behind when you leave in it.
   - **Built, to try in play:** the camera behind and above what you ride in (first person, inside, waits for going inside an inn: [Stage 1](#stage-1-improving-the-uninhabited-world)); made from the answer's own `riding` words like any thing, a block till then, at the storyteller's size (draft 37); static, so on foot a figure standing still.
   - **The one boarded stays behind:** a train drawn at a station, then boarded, is left there and the one ridden drawn afresh; the storyteller saying which thing is boarded (as `already_there` says which is there) would let the one there be the ride. Measured first, if the playtest shows it matters.
   - **Done when** in a playtest you see the carriage you ride, a forest's trees tower over it, and changing to a boat ("we board a barge") changes it.
   - **Sizes, checked in that playtest:** trees stand taller than a cottage, scattered things (stones, reeds, undergrowth) at their own size; a scattered stand-in was drawn about a metre tall, and scattered things now take the storyteller's height (draft 36).
2. **Then: the ground in places, basic** (asked 20 Dec): a place's things stand on bare ground; roads, fences and gardens would be great, but something simple and quick to start.
   - **One prompt draft for the ground, weather and sound:** all three are new words in the storyteller's answer, so one draft and one bench run measure them together, made here; if the bench drops, the draft is split to find which.
   - **To start:** the storyteller says what's round each thing in its own words ("a vegetable garden", "a cobbled yard") and whether a path leads to it; code draws a flat patch of ground painted from those words round it, and a strip of path to the way (golden rule 4: the model decides, code lays it out).
   - **Later, not now:** fences, walls and hedges (lines of a made thing), greens and squares, streets between houses: [Stage 1](#stage-1-improving-the-uninhabited-world).
   - **Done when** in a playtest a cottage has its garden round it and a path to the road, and an inn its yard.
3. **Then: weather** (seen 20 Dec): rain was made as 3D things; weather should be the scene's own, falling and in the light, not something placed.
   - **The storyteller says the weather** in the answer, in its own words, as the sky is now ("a light drizzle", "snow falling thickly"); code draws it as falling specks and haze (golden rule 4). Measured with the draft, including the language's "snow falling; a sandstorm; an ash-grey sky".
   - **Done when** in a playtest "it starts to rain" brings rain over the whole scene and no rain-shaped things on the ground.
4. **Then: basic sound and music** (asked 20 Dec): the world is silent today. Simple and quick first; the fuller version is in [Stage 1](#stage-1-improving-the-uninhabited-world). After the ground and weather: its own system, and the folder of sounds to gather first.
   - **The storyteller says what's heard,** in its own words in the answer ("wind in the reeds, a distant bell", "a slow fiddle tune"), like everything else; code only plays it (golden rules 3 and 4). Measured with the draft.
   - **From a folder of free (CC0) sounds and tunes** (Russell, 20 Dec), each picked by the nearest meaning to the words (embeddings, as the stand-ins are): quick, costs no card, nothing to wait for; it's data the model's words find, not a list in code. Sound made by AI is after the PoC ([Stage 1](#stage-1-improving-the-uninhabited-world)).
   - **Three layers:** the place's background (wind, birds, water), what you ride (hooves, oars, rails), and music; each fades into the next when the narration changes them.
   - **Done when** in a playtest a river sounds like a river, the carriage clatters, and "a fiddler strikes up a jig" brings music.
5. **Then: the expected filled in** (asked 20 Dec): what's said is only the part worth saying; the scene should hold what anyone would expect round it. Last before the retrain: the biggest, and it looks right only with sizes and ground in.
   - **Roads:** junctions, turns and side roads, not one straight road with nothing joining it.
   - **Places:** a village "with an inn and a church" also has houses, maybe a square with a fountain, or a pond with a bench.
   - **Country:** a forest of tall trees also has smaller ones, bushes, flowers, the odd small animal.
   - **The model fills it in, not code** (golden rules 3 and 4): the storyteller (or a specialised AI after it) is asked for the unsaid but expected, in the language; never a list of what a village or forest holds. Kept apart from what was said, so it never contradicts the narration (golden rule 1). A prompt change: measured first.
   - **Done when** in a playtest a village has more than what was named, a road has side roads, and a forest isn't one kind of tree.
6. **Then: a long run overnight** (asked 20 Dec): tests and playtests are short; a long journey grows the kept world, the made things and the save, and nothing yet shows whether the game slows, fills the card or runs out of memory as they pile up (golden rule 7).
   - **One long journey:** `tools/night_ride.py`'s way of playing the game (in a window kept behind), but one journey of a few hundred narrations, logging the game's memory, the card's, the frame rate and the save's size every minute.
   - **A morning page:** each of them against the narrations so far, with anything that only climbs called out.
   - **Done when** a night's run gives that page, and anything that climbs is noted under "Then: improving".
7. **Then: the retrain**, after the ride, the ground, weather, sound and the expected (Russell, 20 Dec): one retrain for everything noted, including the answers' new ground, weather, sound and expected words, then a playtest.
   - **What's already there:** draft 27's `already_there` in the training answers (untrained, it already marks every one right on the bench), and a thing already there keeping its words ("windmill with turning sails" is designed and made again, though drawn as the one there).
   - **Places named in the answer:** made-up names in the training answers' place, so the naming question can go (asked on its own, 8 of 12 made up; in the answer, none).
   - **Back isn't somewhere new:** arriving back at a place, it says somewhere new in 4 of 6 (the game now goes by the name).
   - **The way back:** told each place's way back (draft 29), the storyteller still rides back in one stretch of its own, and reads "we head back to the mill" as still on the way: training answers that go back the way they came, arriving.
   - **The ride's size:** draft 37's `riding_size_m` in the training answers (untrained: a carriage 2.4 by 5 by 2.4 m, on foot 1.7 m tall).
   - **Scattered things' heights:** draft 36's `height_m` on each scattered thing in the training answers (untrained, every one sensible on the dev set: trees 12 to 18 m, heather 0.6 m, reeds 1.5 m).
   - **A plain opening fills the scene:** "We set off again from the village" got only a way and ground; even a plain setting-off should draw what's round it (seen 20 Dec).
   - **The sides the same as the way:** in a village it said the ground everywhere was "village street", the way's own words and colour, so the road doesn't show (seen 20 Dec, plainer now there are tiles).
   - **Its untrained questions** (designs, picture prompts, stand-ins: 7 of 30 wrong, a goat as the cowshed) checked.
   - **Done when** in a playtest the river stays put, the church isn't drawn again, and a change to something there (sails turning, a light coming on) happens to the one in view. The stand-in stays as the net meanwhile.
8. **Then: improving, from what's noted.**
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
- **Sound, fuller:** past the basic three layers, sounds placed where they come from (the mill wheel by the mill), and the weather heard.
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
