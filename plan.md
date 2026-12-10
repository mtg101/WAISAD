# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md).
- **Only what's still to do goes here.** When something's built it comes out: what happened into the [devlog](docs/index.md), how it works into [architecture.md](architecture.md); a part-built item keeps only what's left.
- Elsewhere: the model's quirks in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md), what exists now in the [README](README.md#status).
- **What to do next is the first section.** Then what needs a playtest, the later work, [the three stages](#after-the-poc-three-stages), and the issues as they matter.

## Do next, in order

Each step is one sitting of work, none needs a window, and each ends with the tests and, where the AI is involved, the bench.

1. **Stop showing lessons where they don't help.** The third night: first tries right at a place 87% with a lesson against 95% without, on the way 89% against 90%, and only 57% when the lesson was over 0.80 alike. Stop showing them at a place, and on the way above 0.80 alike (*recommended:* both, as the night shows the closest lessons do the most harm); then the bench before and after. Keep learning them, so a fourth night can say whether they'd help some other way (with their fault, below).
2. **Why quests got there less, and runs got stuck more:** 7 of 62 runs reached their quest's place (19 of 78 the second night), stuck 18 (6), fell back 9 (4). Read the stuck runs and a few quests that never got there (the monastery and fortress were reached often the second night) in `reports/autoplay/2026-12-09_*` and `2026-12-10_*`. Is it the new ways of telling it moving on less (3.0 arrivals a run), or something the game does? Also the report's quest judge: the wool quest's walled city counted as reached at a village market.
3. **The ways the game misreads, onto the bench and fixed:** a long stretch first (68% right first time; a thing named and not built), then passing by, going back, very short and not doing (86 to 87%). Bench narrations written fresh, in the way's manner, not copied from the night.
4. **The word book's question, again,** before the lists' words move into it (so the lists shrink to a seed). The third night it disagreed with the lists on castle, fortress, lighthouse, farm, camp and gate (things, not places), ridge (a place, not the way), yew (a thing), half and slat (not things); and it called "it", "with", "saw" and a herb (moonpetal) people, collection, storage and procession the way, and "that", "those", conversation and presence things. What the word book bench still gets wrong: parts of clothing and the body as things or people (a hat, faces), a crowd as a thing (a throng), the way as a place (a ford) and little words as the way (away, forward). Add the night's wrong answers to the word book bench first.
5. **A fourth night** once 1 to 3 are in: retries (9.5% the third night), quests reached, and the worst ways again.
6. **Your playtest** (the list below), with whatever the nights have taught it.

After that, the bigger steps towards the game improving itself (each measured by the bench, all in data you can read and undo):
- **An eye that looks.** A small vision model (about 5 GB, taking turns with the storyteller within the 10 GB) looks at what was built and says whether it shows what was said; a "no" goes back to the designer with its reason, as the code checks' problems do. Needs pictures, so a window, and the VRAM turn-taking.
- **Families as data the AI writes:** a kind that keeps failing gets a recipe (parts with numbers) the AI writes and the world keeps, instead of shape code.
- **A lesson told with its fault:** with each lesson, what the first try got wrong ("last time this went wrong: ..."), if lessons keep helping.

The aim: autoplay overnight is the teacher. It plays, the game learns, and the morning report says what it learned and what it couldn't, which is all that's left for us. Guards: only keep what passed every check (or two askings agree), and the bench before and after.

## Your playtest: what to look at in the window

Everything below has only been checked headless. It needs you (or a window, with your OK), with the live model. Anything that looks wrong becomes a step above.
- **Things the kit lacks, designed and built,** at places and on journeys; and the wait for each new design (about 4 to 15 s on the 8B model).
- **Things passed on the way:** a graveyard, a flock and deer. Do they go in the right part of the journey (crows were over the bridge, not the woods)? Do the graveyard's headstones read as headstones (they came out as stone crags, and the dead yew green)? Their live run waits for a quiet card (KTBT's autoplay had it).
- **New kinds of place:** the castle, the harbour town, the monastery, the city square and the stilt village (`tools/play_try.gd` has all five).
- **Many things named at once:** up to 5 stand-ins a narration are designed now. If the wait drags, design the first few before the place is laid out and the rest while you ride in.
- **A visit that brings things:** "we sit on a bench by the stables, beside a small fire" adds the bench and the fire by the stables. Do they stand sensibly, and rise as you come?
- **Visiting a person:** they're designed now (a still figure, an upright creature). People who talk and move are Stage 3.
- **Moods:** eerie, cheerful and bleak light and mist, and an eerie or bleak wood's dead trees.
- **Round 7 of the designs in pictures** (`python tools/compose_try.py --round r7 --shots-only`, a window off screen): the three-headed dog, the windmill, the airship, the gallows and the graveyard. Also how often the proportions check asks again (each retry costs a few seconds).

## Later: M11, tell any story

The storyteller designs whatever the kit hasn't got, and code builds it (the golden rules below). Left, when play or the reports show it matters:

**Watch in autoplay reports** (`python tools/autoplay.py --turns 30`; reports in `reports/autoplay/`)
- **Things the designer turns away:** a torch on a hill was "not a thing", and a figure in a clearing was designed as a creature (the kit's crate stood in).
- **Seeing a place light up** ("a faint glow appears ... a lantern hung from a tree") is an arrival every time. That's fair, but a long run makes a new clearing every few turns.

**Places**
- **Water you can see across:** a harbour is a jetty by a river, not the sea, and a swamp's water is ponds on the ground. A place on a coast or a lake (the sea to one side, the shore along it).
- **A place's own walls** (a walled town, a castle you arrive inside): the layout puts things round the road, not inside a wall.
- Things on the water at a place (a floating island on a lake).

**Better designs**
- **Group designs:** better member designs, and a wall or fence as an edge (round a graveyard).
- **Parts of a whole designed as wholes:** the balloon's basket and sandbags were designed as vessels, the basket 10 m aloft on its own. Things the scene lists that hang on another (a basket under a balloon) could go on it, as a thing's parts do.
- **Designs found by meaning** (`KitMeaning`): "a pavilion" should find the tent already designed. This needs a closeness threshold for word against word, measured on the live embedder, as `SURE` was for the kit. A guessed one would merge things that aren't alike.
- **Checks made from the rig's verdicts** (`tests/data/made/`), scored against the eye, once there are verdicts (none yet).
- **Sails that turn, and other moving parts:** the builder would need to nest moving parts, which the group and size code don't expect yet.
- More families where the rig shows a kind keeps failing.

## Golden rules
- we want the player to be able to describe anything and it happens
  - ai generated low res what was asked for is always better than just doing a generic thing
  - we are much better off building ways to build whatever the player ask for, rather than having a set list of things we know how to do
  - we can use tricks t give Ais time to do their thing while the gaame covers for it: witing for trains, not until the next corner, etc
  - and Claude Ai can help make us do it all based on AI... suggest your ideas towards this gaol!


## Issues

**Kit gaps** (stand-ins for now; more packs if they matter):
- **Rowing boat:** a plank box stands in. Quaternius's LowPoly Ship Pack may have one.
- **Train:** only seen from inside (plain boxes). Quaternius's train pack may have one.
- **Carriage and horses:** the farm wagon stands in. Quaternius's animal packs have horses.
- **Waterwheel, chapel bell:** not in the kits; could be recipes.

**From the bench** (details in [llm-tuning.md](llm-tuning.md#open))
- "...a stone bridge crossed beside a mill" reads as a journey. Leave it.
- "As night approached" sometimes stays at dusk.
- The hovercraft is sometimes a journey, failing the live places test. Give that test a narration that plainly arrives.
- "After we pass the old mill we come to a stop by a herd of cows", told just past the mill: the model arrives at the mill first two times in three, and on seed 1 both tries run to the 30-second limit (a runaway reply) and fall back to keywords. If runaways show in the nights' fallbacks, cap the reply's length.
- Matching by meaning looks up some words that aren't things ("ahead", "crossed", "take": the end of a phrase after "a"). Harmless (none comes near), but each costs a lookup. Leave it unless it shows.

**Places (M4)**
- Places vary a lot between runs; the layout copes. Leave it unless it shows in play.
- Places are small and open: no fences, walls or paths. Add paths and fences next.

**Journeys (M5, M7)**
- Leaving a place with no bridge carries you over the water, with no ferry. Leave it for now.
- The road doesn't draw itself out as the place builds. Leave it.
- About 22 s from the model's answer to arriving. Leave it unless it feels slow.
- Arriving by water or rail, you glide in from the jetty or platform at a carriage's pace. Leave it until walking.
- No river locks (no spec feature for one). Leave it.
- An arrival's way of travelling is a guess when the narration doesn't say. Leave it.
- Turns are gentle (about an 80 m radius). Leave it until play says they don't read.
- No snow, wind or rainbow. Snow with the seasons; wind and rainbows when sound comes.
- From up high, the far country is flat and hazy. Leave it until play; then low hills in the distance.
- Things passed stand halfway along, whatever side was said. Next, if play wants it: a side for each.
- A viaduct's valley is hidden from far off. Leave it.

**Canon (M6)**
- Only places and the narrated road are canon; the road between is made afresh going back. Leave it.
- Going back needs a word for it ("back", "again") and something the place has. Leave it until play shows misses.
- A new session starts on the road from the last place. Leave it.
- One world: a new one replaces the old. Leave it.

**Going round a place (M10)**: tune when play says.
- The walking pace (3.4 m/s), where you stand (3 m out from the thing, on the side you came from), and how close a new thing is before it rises (24 m).
- Walking round things is rough: each thing's a circle, and up to five detours are tried. If walks clip corners or go the long way round, a grid path over the place's footprints.
- A place laid out again (going back) keeps a new thing where it was put, but its trees and bushes can shift a little round it.
- Interiors: "into the inn" stands you at its door.
- Tense: "we went to the inn" is read as happening now.

## Risks

| Risk | Mitigation |
|---|---|
| LLM too slow to hide behind a corner | The journey goes on until the place is built; keyword fallback. |
| 8B model ignores rules or makes weak twists | Schema, examples, code repairs and checks, one retry; the bench measures every change. |
| Kit looks cheap or mismatched | One kit family, one shader pass. |
| Assembling houses from parts is hard | Recipes start hand-written and few. |
| Layout looks random or cramped | Constraint scoring, tuned on the four place types; places kept small. |

## After the PoC: three stages

Roughly in this order. Stage 2 starts alongside Stage 1's last part.

### Stage 1: Voice narration
- **Always on** (greyed out for now): narration taken whenever you speak, ended by a pause. Hard parts: narration pauses mid-thought, and the microphone will hear the game's sound. Build it once push to talk has been used a while, with the pause's length as a setting.

### Stage 2: Improving the uninhabited world
- **Walking and interiors:** get out and walk round; go inside buildings.
- **What you name gets made** ("said and done"), a ladder, each rung tried in turn:
  1. **The kit's piece, matched by meaning** (M9).
  2. **A variation of it:** ruined, overgrown, burnt, abandoned; size, age, colour. Buildings become generators with settings.
  3. **A recipe of parts:** a tent is poles and cloth; a windmill a tower, a cone roof and sails. Hand-written first, later proposed by the model and checked. A part the kit lacks (the sails) can be a made shape.
  4. **A shape LLaMA-Mesh makes** (M9), close up too.
  5. **The nearest piece**, logged as wanted.
- **More kit** for the gaps, when the substitution log says they matter.
- **Wilderness, events, time passing, thresholds.**
- **Payoffs:** a hand-drawn map, a storybook.
- **Looking round from the keyboard:** sort out typing against controls first.
- **Sound:** the world's (wind, birds, rain, water), the journey's (hooves, oars, rails), and music you can narrate.
- **Other views** (first person stays the default): third person behind the carriage; second person, an onlooker at the place watching you arrive. Both need outside models (the kit gaps).

### Stage 3: Adding NPCs
- **People in places:** LLM agents from `people_hints`, with goals, secrets and memories (short text with embeddings, the relevant ones pulled into the prompt).
- **Talking to people:** by voice, with Piper voices; narrating and speaking told apart.
- **A director** that stirs things up: arrivals, clashing goals, grudges and promises.
- **Returning home to changes:** places have moved on, and people remember you.

### Whenever it's needed
- **NobodyWho** (llama.cpp inside Godot) instead of Ollama.
- **Releases**, once there's a way to ship or point at the model.

## Open questions (from the concept)

- How much should the world push back before it stops feeling like the player's story?
- Is there a goal: creative toy, storytelling game, or a journey with a destination?
- What latency feels instant?
- How will narrating and speaking to someone be told apart once people exist?
