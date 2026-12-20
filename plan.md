# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: ground with texture, not plain colour.** The biggest thing missing in play (20 Dec): the ground is often one flat colour. Each ground's own words ("wet meadow grass", "cracked flagstones") painted once by Klein as a repeating tile; no list of grounds. In this order:
   1. **A playtest,** checking: the storyteller's volume (Esc), grounds and ways listed with the things being made, scattered things (corn, trees) made, each ground and road painted once and fading in, its ruts along the road, soft edges where grounds meet, things still coming in good time, the card not spilling.
   - **Done when** in a playtest the ground reads as grass, mud, sand or stone at a glance, and painting tiles doesn't hold up the things.
   - Detail: [surfaces from an image model](plan-details.md#specialised-ais-to-try).
2. **Then: improving, from what's noted.**
   - **The storyteller:** playtests go on (F5); one retrain for everything they find. Its untrained questions (designs, picture prompts) checked.
     - **The sides the same as the way:** in a village it said the ground everywhere was "village street", the way's own words and colour, so the road doesn't show (seen 20 Dec, plainer now there are tiles).
   - **Rendering:**
     - **On the ground:** made shapes come out tipped; ask for the picture at eye level, measure the tilt.
     - **Weather isn't a thing:** rain was made as 3D things; it should be the scene's weather, not something placed (seen 20 Dec).
     - **Made in stages,** once there's a slower, better maker: every waiting thing roughly first, then each made better in turn.
     - **A like thing stands in:** "a broken well" shows the well already made until its own is ready; [detail](plan-details.md#a-like-thing-stands-in).
     - **The scene right:** detail in [plan-details.md](plan-details.md).
   - **Done when** made things sit on the ground and come in good time; then [after the PoC](#after-the-poc-two-stages).

Anything found along the way is noted under "Then: improving", not fixed then; when it's fixed, generically (the asking, the model or its training, or a way to build), measured before and after.

A separate Claude checks each change against the golden rules.

## When you test

In the game (F5), with the live model. Say it (hold Alt), type it or pick a suggestion. Anything wrong is noted under "Then: improving".
- **Now: ground with texture:** does the ground read as what was said? Do things still come in good time?
- **Any playtest, the storyteller:** does the map show what you said? At a place, do the suggestions make sense?
- **Later: made things,** once they're asked at eye level: do they sit on the ground?
- **Any time,** to push the language: [what it must manage](plan-details.md#what-the-language-must-manage).

## After the PoC: two stages

The main plan is the AI engine making the world. In this order; everything in them is narrated and written in the language: a new stage adds what the language can say, never code for one kind of content. Set aside for later, off the main plan: [plan-details.md](plan-details.md#set-aside-for-later).

### Stage 1: Improving the uninhabited world
- **Inside:** going into a building when it's narrated ("into the inn" takes you in, not to its door): the language describing a room as it describes a place.
- **Time passing:** a narration that spans a night or a season, and the world showing it.
- **Payoffs:** a hand-drawn map, a storybook.
- **Sound:** the world's (wind, birds, rain, water), the journey's (hooves, oars, rails), and music you can narrate, written in the language like everything else.
- **Other views** (first person stays the default): third person behind the carriage; second person, an onlooker at the place watching you arrive. Both need the carriage and the traveller made.

### Stage 2: Adding NPCs
- **People in places:** the people a narration puts there, as LLM agents with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices. Open: how narrating and speaking to someone are told apart (two buttons, or inferred from how it's phrased).
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.
