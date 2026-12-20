# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: what's already there.** The storyteller is told where the traveller is, how they travel, the time and weather, never what's round them, so it can't keep it: with a river on the left, "there are boats on the river" redrew the river on the right; with a church in the village, "we go over to the church" got a new "church with tall windows", designed and made again (both seen 20 Dec). Golden rule 4: the fix is the asking, measured, not a rule in code. In this order:
   1. **Told what's round them:** a short "around you now" with each narration, from the scene being ridden through: the way and what's on each side ("a river on the left, a meadow on the right"), the things near by their own words; and to use a thing's own words and keep it where it is when the narration means something already there.
   2. **Measured on the bench, before and after:** new cases that refer back (boats on a river already on the left; going over to a church already there), checked for the river kept on its side, the thing's own words, nothing added twice.
   3. **If the trained storyteller stumbles on it** (it was trained without that section): it goes into the next retrain's prompts.
   - **Done when** the bench's referring-back cases pass, and in a playtest the river stays put and the church isn't made again. The stand-in stays as the net meanwhile.
   - **That playtest also checks** what's not yet tried in play: the names over things (X), the view moved in and out (left stick), made things standing level, and wrong stand-ins noticed.
2. **Then: improving, from what's noted.**
   - **The storyteller:** playtests go on (F5); one retrain for everything they find. Its untrained questions (designs, picture prompts, stand-ins: 7 of 30 wrong, a goat as the cowshed) checked.
     - **A plain opening fills the scene:** "We set off again from the village" got only a way and ground; even a plain setting-off should draw what's round it (seen 20 Dec).
     - **The sides the same as the way:** in a village it said the ground everywhere was "village street", the way's own words and colour, so the road doesn't show (seen 20 Dec, plainer now there are tiles).
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **Rendering:**
     - **Trees come out tiny:** made trees (and their stand-ins) are drawn far smaller than trees should be (seen more than once, again 20 Dec).
     - **Weather isn't a thing:** rain was made as 3D things; it should be the scene's weather, not something placed (seen 20 Dec).
     - **The scene right:** detail in [plan-details.md](plan-details.md).
   - **Done when** made things sit on the ground and come in good time; then [after the PoC](#after-the-poc-two-stages).

Anything found along the way is noted under "Then: improving", not fixed then; when it's fixed, generically (the asking, the model or its training, or a way to build), measured before and after.

A separate Claude checks each change against the golden rules.

## When you test

In the game (F5), with the live model. Say it (hold Alt), type it or pick a suggestion. Anything wrong is noted under "Then: improving".
- **Now: what's already there:** say something about what's in view ("there are boats on the river", "we go over to the church"): does it stay where it was, and is it the same thing, not made again?
- **Any playtest, the storyteller:** does the map show what you said? At a place, do the suggestions make sense?
- **Made things:** do they stand level on the ground (asked at eye level and levelled since 20 Dec), and does a like thing stand in till each is made?
- **Any time,** to push the language: [what it must manage](plan-details.md#what-the-language-must-manage).

## After the PoC: two stages

The main plan is the AI engine making the world. In this order; everything in them is narrated and written in the language: a new stage adds what the language can say, never code for one kind of content. Set aside for later, off the main plan: [plan-details.md](plan-details.md#set-aside-for-later).

### Stage 1: Improving the uninhabited world
- **Places laid out:** a place is now a collection of things (an inn, a bench, houses); to feel real it needs what joins them: roads and paths between buildings, gardens, walls and fences, a green or a yard, all written in the language like everything else (asked 20 Dec).
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place.
- **Time passing:** a narration that spans a night or a season, and the world showing it.
- **Payoffs:** a hand-drawn map, a storybook.
- **Sound:** the world's (wind, birds, rain, water), the journey's (hooves, oars, rails), and music you can narrate, written in the language like everything else.
- **Riding in something:** the carriage, boat or train you're in is seen and goes with you: in a carriage nothing of it shows, and a train drawn at a station stays behind when you leave in it (seen 20 Dec).
- **Other views** (first person stays the default): third person behind the carriage; second person, an onlooker at the place watching you arrive. Both need the carriage and the traveller made.

### Stage 2: Adding NPCs
- **People in places:** the people a narration puts there, as LLM agents with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices. Open: how narrating and speaking to someone are told apart (two buttons, or inferred from how it's phrased).
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.
