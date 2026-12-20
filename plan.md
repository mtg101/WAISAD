# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

1. **Now: passed things made in time.** Said to made is about 20 s for the first thing and about 10 s more for each after; said to passed is about 10-15 s (the 20 Dec playtest), so a thing passed is gone while still a block or its design. Golden rules 2 and 5: something rough and right at once. In this order:
   1. **A like thing stands in:** a thing waiting to be made shows the nearest thing already made ("a broken well" as the well, "a birch" as the oak) instead of blocks, until its own is ready; it also hides the same thing named again ("a church with tall windows" as the church). [Detail](plan-details.md#a-like-thing-stands-in).
   2. **On the ground:** made shapes come out tipped (4° to 67°, about 15° typical) and stand on a corner: the picture asked for at eye level, and each shape's base set level as it's made; measured as the tilt before and after on the kept shapes.
   3. **A playtest,** checking: the first things made sooner (the makers started side by side, things and tiles taking turns), what's said drawn about 120 m ahead (seen at once, reached about 12 s later); are things you pass made before you reach them (about 6 s each once running); does what you say still feel quick; do the names over things (X) and the view moved in and out (left stick) help.
   - **Done when** in a playtest things said are made before they're passed.
2. **Then: improving, from what's noted.**
   - **The storyteller:** playtests go on (F5); one retrain for everything they find. Its untrained questions (designs, picture prompts) checked.
     - **Sides flip:** with a river on the left, "there are boats on the river" redrew the river on the right (seen 20 Dec): the storyteller isn't sure which side things already are.
     - **A plain opening fills the scene:** "We set off again from the village" got only a way and ground; even a plain setting-off should draw what's round it (seen 20 Dec).
     - **The same thing named again:** with a church in the village, "we go over to the church" got a new "church with tall windows", designed and made again; it should name the church already there by its own words (seen 20 Dec). A like thing standing in (in Now) hides the wait meanwhile.
     - **The sides the same as the way:** in a village it said the ground everywhere was "village street", the way's own words and colour, so the road doesn't show (seen 20 Dec, plainer now there are tiles).
   - **A lost reading asked again:** a reading that times out is dropped, so what was said never happens (golden rule 1; the opening, 20 Dec): ask it once more.
   - **Rendering:**
     - **Weather isn't a thing:** rain was made as 3D things; it should be the scene's weather, not something placed (seen 20 Dec).
     - **The scene right:** detail in [plan-details.md](plan-details.md).
   - **Done when** made things sit on the ground and come in good time; then [after the PoC](#after-the-poc-two-stages).

Anything found along the way is noted under "Then: improving", not fixed then; when it's fixed, generically (the asking, the model or its training, or a way to build), measured before and after.

A separate Claude checks each change against the golden rules.

## When you test

In the game (F5), with the live model. Say it (hold Alt), type it or pick a suggestion. Anything wrong is noted under "Then: improving".
- **Now: passed things made in time:** is what you pass made, roughly at least, before you reach it?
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
- **Riding in something:** the carriage, boat or train you're in is seen and goes with you: in a carriage nothing of it shows, and a train drawn at a station stays behind when you leave in it (seen 20 Dec).
- **Other views** (first person stays the default): third person behind the carriage; second person, an onlooker at the place watching you arrive. Both need the carriage and the traveller made.

### Stage 2: Adding NPCs
- **People in places:** the people a narration puts there, as LLM agents with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices. Open: how narrating and speaking to someone are told apart (two buttons, or inferred from how it's phrased).
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.
