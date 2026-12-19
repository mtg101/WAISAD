# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- **The parts' own detail** (our reader, things made from pictures, the scene right, the language, specialised AIs, risks) is in [plan-details.md](plan-details.md): context for when a test points at a part, not the order.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).

## Golden rules

[golden-rules.md](golden-rules.md): what everything here is checked against. In short: whatever is narrated happens; rough and right beats polished and wrong; build ways to build, not lists; the model understands and code doesn't second-guess it; never make the player wait; everything is narrated; measure, don't guess; Claude pushes it further; try the whole thing first, improve after; the game never calls Claude (playing costs no tokens). An improving step here says when it stops.

## Do next, in order

**The aim:** a sentence becomes a 3D picture of it. The AI decides what's there; code only lays it out. Things come as blocks at once, are designed, then made from a picture; nobody waits.

**Now: our own storyteller, trained for the language.** The answer is where the game fails (a passed well scattered as a field of wells, rubble as tree-sized heaps, a tunnel left out), and asking differently stopped helping (about 80% on the bench since draft 14); training is what worked for our reader (75% to 98%). How long making takes waits until the map is right.
   - **Played:** the trained 4B (`waisad-storyteller`, clearly better than the 9B on the bench and in blind-judged maps) in a playtest, `-- --fast=waisad-storyteller`. Kept as the game's storyteller only if the playtest agrees; if not, the 9B trained the same way overnight.
     - **Watch:** the storyteller also answers the meaning reader's question when our own reader isn't there, and the 4B wasn't trained on that one.
   - **Done when** the trained storyteller is in the game and a playtest's map shows what's said; then back to making things faster.

1. **Testing the whole game, by the golden rules:** playtests and self-play (`tools/autoplay.py --turns 20`) find what's wrong.
   - **Each finding fixed generically:** the asking, the model or its training, or a way to build; never a rule for one case or one word; measured before and after.
   - **One-offs noted, not chased;** a pattern seen again becomes the next fix.
   - **A round:** one playtest or a 20-turn self-play, its worst pattern fixed (one evening, kept only if measured better), then the next round. It stops when a round finds nothing that breaks a golden rule; then [after the PoC](#after-the-poc-two-stages).
   - **Known weak parts, for a test to pick** (detail in [plan-details.md](plan-details.md)): things stay plain blocks, giant groups, the light sticking (the scene right); the 9B slowing while things are made (things made from pictures); a reading naming two big things keeping one, about 1 in 10 (17 Dec; the asking and a second look both failed: next, the model or its training); walking to a place's thing draws it again; going back untried live (does the 9B name a place been to the same?).

A separate Claude checks each change against the golden rules.

## Your basic test: what to look at

In the game (F5 "Play WAISAD"), with the live model: say it (hold Alt), type it or pick a suggestion (1 to 4; at a place 5 to 8). Anything that looks wrong goes to the round above.
- **Does it show what you said?** Things, ground, the way, the light and weather, each narration in turn.
- **The wait:** does it show it heard you at once? Does the riding hide the rest?
- **Blocks becoming shapes:** does it read as the world being made, or as things popping?
- **The ride:** the way going on when you say nothing, scenes joining up, a stop halting where you said.
- **Places and going back:** stop somewhere, go to its things, leave, go back; quit and play again (it carries on).
- **[What the language must manage](plan-details.md#what-the-language-must-manage)**, when you want to push it.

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
- **Talking to people:** by voice, with Piper voices.
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.

### Whenever it's needed
- **NobodyWho** (llama.cpp inside Godot) instead of Ollama.
- **Releases**, once there's a way to ship or point at the model.

## Open questions (from the concept)

- Is there a goal: creative toy, storytelling game, or a journey with a destination?
- How will narrating and speaking to someone be told apart once people exist?
