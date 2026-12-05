# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md). **Only what's still to do goes here, never what's done:** when something's built, it comes out, into the [devlog](docs/index.md) (and how it works, into [architecture.md](architecture.md)), and a part-built item keeps only what's still to do. The model's quirks are in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md).

The first goal is a **proof of concept**, and it asks one question:

> Does going round the corner into a place you just described give you a little thrill?

Everything in the PoC serves that question. If the answer is no, stop and find out why before building more (see the [Gate](#gate-is-the-reveal-any-good)).

What exists now, and how to see it, is in the [README](README.md#status); how it got built, in the [devlog](docs/index.md).

## What you'll see at each stage

| After | You'll see |
|---|---|
| **Gate** | Nothing new to see: other people play it, and we watch whether the corner gives them a little thrill. |

## Scope of the proof of concept

**In**
- Typed narration → LLM → spec → checks → layout → kit assembly → reveal.
- Places shown with a slow turn on the spot (no player controller).
- Journeys on rails, starting with **road by carriage**; then river, train, boat.
- Four kinds of place from one kit: **inn, river crossing, hamlet, forest clearing**.
- Weather: clear, cloudy, rain, storm, fog. Time of day: day, dusk, night.
- Generation hidden behind corners, hill crests and fog.
- Canon: places and journeys persist and can be revisited.
- Substitution log for assets that don't exist.
- Fake AI mode and seeded randomness, so everything runs and tests without a GPU.

**Out (for now)**
People and agents, walking, interiors, wilderness, events, time skips, map/storybook, generated assets. (Voice narration, push to talk, came in early: M8.)

## Watch for: the stutter

A stutter every few seconds while riding was seen in play on 5 Dec, and was gone the next time (after the M8 commits; nothing was done to it, so the cause isn't known). If it comes back: the run log and Godot's profiler (building a piece's things a few a frame, freeing what's behind, the work queue, shaders compiling the first time a model's seen). A hitch at the corner would spoil the reveal, so it's worth fixing before the Gate.

## Gate: is the reveal any good?
The last step of the proof of concept: everything in its scope is built. Play it with a few people. Watch for: did they smile at the corner, did they notice the implied detail and the twist, did any detail they wrote go missing? If it feels flat, look at timing, the build animation, how much of their words came back, and the art before adding anything else.

## Issues

**Kit gaps** (things parts can't make well). **Decided (5 Dec):** the three free packs are enough for the proof of concept, and stand-ins do for these. More packs only after the PoC, if they matter.
- **A rowing boat:** a plank box stands in, in the places and as the boat you ride in (M7). Quaternius's older LowPoly Ship Pack may have one.
- **A train:** you only ride inside one, a carriage made of plain boxes (M7); there's no engine or carriage to see from outside. Quaternius's older train pack may have one.
- **A carriage and horses:** the farm wagon stands in for the carriage. Quaternius's animal packs have horses.
- **A waterwheel for the mill, a bell for the chapel:** not in the free kits; could be made from parts.

From the bench (details and recommendations in [llm-tuning.md](llm-tuning.md#open)):
- "The road ran down to the river, where a stone bridge crossed beside a mill" reads as a journey. Recommendation: leave it.
- "As night approached" sometimes stays at dusk.
- The hovercraft narration is sometimes read as a journey, which fails the live places test (`--llm`). Recommendation: give that test a river-crossing narration that plainly arrives.

From M4's places:
- **The model's places vary a lot between runs.** The same narration can come back with the bridge as a prop, the jetty and boat as features, or a "shore" made of a yard. The layout copes (river things go to the river however they're listed), but some runs are sparse. Recommendation: leave it until the Gate shows whether it matters.
- **Places are small and open.** Everything stands near the road on open grass; there are no fences, walls or paths between buildings yet. Recommendation: add paths and fences before the Gate, now that the reveal shows what the corner needs (from the hill, the place reads as a few houses on a lawn).

From M5's journeys:
- **Leaving a place with no bridge crosses the water.** Where the road stops at a river (a ferry), setting off again carries the traveller straight over the water, as if on the ferry, with no boat. Recommendation: leave it until the Gate; making it a real crossing means the place's river and the way joining up.
- **The road doesn't draw itself out.** The plan said the road would draw out as the place builds; only the things on it rise. Recommendation: leave it unless the Gate finds the reveal flat.
- **A second arrival waits.** Narrating another arrival before reaching the first is turned down ("You haven't reached the last place yet"). Recommendation: leave it; it's rare, and the message says why.
- **From narration to arriving takes about 35 s** (the road already built ahead, a hiding piece, then the place). Recommendation: leave it until the Gate: it feels like a journey, and shorter would mean building closer, in view.

From M7's ways of travelling:
- **Arriving by water or rail, you step off at the place's edge and go on in at a carriage's pace,** gliding up from the jetty or the platform. Recommendation: leave it until the Gate; walking would want a slower pace and a step down from the boat.
- **No locks on the river.** The plan had meanders, banks and locks; there's no lock, since the spec has no feature for one, and adding one means a prompt change and a bench run. Recommendation: leave it.
- **The way of travelling for an arrival is a guess** when the narration doesn't say: "the train pulled in" is by rail and "the boat came in" by water, but "we came to a hamlet" carries on the way it's going. Recommendation: leave it; the model's arrival has no mode in the spec, and words do well enough.
- **Turns are gentle.** A turn off the road curves round a radius of about 80 m, not a corner, because the ground is laid as a strip 70 m either side of the way and a tighter curve folds it; the road you left running on ahead is what makes it read as a turn. Recommendation: leave it until play says it doesn't read; a sharp corner needs the ground laid out round the junction in its own way (a patch, not a strip).
- **No snow, wind or a rainbow yet.** The weathers are clear, cloudy, rain, storm and fog. Snow needs more than falling flakes: white on the ground, roofs and trees, which every material would have to learn (as they learnt wetness); the painted ground and road shaders are where it would start. Recommendation: add snow with the seasons (Stage 2's time passing), and a windy day and a rainbow after rain when sound comes, since wind is mostly heard.
- **From up high, the far country is flat and hazy.** On a ridge the ground falls away to the land, and beyond the ground built along the way the distance is one flat plane, which in the haze can look like a lake. Recommendation: leave it until play; if it jars, give the distance some low hills of its own.
- **Things passed stand halfway along, on either side,** whatever the narration says ("an inn on the left", "the fork by an old oak"). Recommendation: next, if play wants it: a side for each thing passed, like the way's, and things at a fork standing by the junction.
- **A viaduct's valley is hidden from far off,** under the level ground that fills the distance (it's at the height of the land), and opens up within about 110 m. Recommendation: leave it; fog and distance mostly hide it.

From M6's canon:
- **Only the places and the narrated road are canon.** Going back, you pass the same things in reverse order (the shrine, the bridge), but the road between them, its bends and the scenery, is made afresh, and so is the piece that hides the place. Recommendation: leave it until the Gate shows whether anyone notices; saving every piece of road is possible (the road is seeded data) but makes the world file much bigger.
- **Going back needs a word for it.** "Back", "again", "returned", "once more" and the like, and naming something the place has ("the inn", "the chapel"). "We came to the inn where we'd slept" with no such word builds a new inn. Recommendation: leave it until play shows misses; then ask the model whether the narration returns somewhere, in the spec.
- **A new session starts on the road from the last place,** not at it. Recommendation: leave it; it's a ride of a few seconds back, and starting there means building it with no reveal.
- **One world.** Starting a new one ("Play WAISAD (a new world)") replaces the old. Recommendation: leave it for the PoC.

## Risks

| Risk | Mitigation |
|---|---|
| LLM too slow to hide behind a corner | Median 2.0 s, worst 6.2 s with a retry (M5's bench). The journey goes on until the place is built (M5): a slow reply only makes the ride longer. Keyword fallback spec. |
| 8B model ignores rules or makes weak twists | Schema constraint, examples, code repairs and checks, one retry; the bench measures every change. Try larger models if hardware allows. |
| Kit looks cheap or mismatched | One kit family, one shader pass, judge under the shader before layout work. |
| Assembling houses from parts is hard | Recipes start hand-written and few (inn, cottage, stable); one place type at a time. |
| Layout looks random or cramped | Simple constraint scoring first, tune against the four place types; keep places small. |
| Reveal feels flat | It's the whole point: the Gate exists to catch this before people and agents are built. |

## After the PoC: three stages

In this order, each finished before the next. Within a stage the order is rough.

### Stage 1: Voice narration
Brought forward: push to talk is M8 (above). What's left of it:
- **Always on** (greyed out in the options for now): narration taken whenever you speak, ended by a pause. Knowing when someone's finished is the hard part: the usual way is to wait for about a second of silence (whisper.cpp has voice activity detection for this), but narration has natural pauses mid-thought, so it would sometimes cut you off or wait too long; and once the game has sounds and music, the microphone hears them too unless you wear headphones. Build it once push to talk has been tried, with the silence's length as a setting.

### Stage 2: Improving the uninhabited world
Still no people: make the world itself richer to narrate and to be in.
- **Player controller and interiors:** get out and walk round a place; go inside buildings.
- **Things built from parts** ("said and done": what you name gets made). When the kit hasn't got a whole piece, build it from a recipe of parts before falling back to the nearest piece: a tent is two poles, a ridge pole and cloth over them; a tower is walls stacked under a roof. The order becomes: whole piece, then a recipe, then the nearest piece (logged as wanted). Recipes are hand-written at first; later the LLM proposes them and code checks them, as with specs. The M4 builder places a recipe's parts the same way it places a place's buildings, so a recipe is a very small place. The substitution log says which recipes to write first.
- **More kit:** the packs for the kit gaps (boats, horses and the like; see Issues), if the Gate showed they matter.
- **Background generation of missing assets** from the substitution log, for what parts can't make.
- **Wilderness, events, time passing, thresholds.**
- **Payoffs:** hand-drawn map, storybook.
- **Looking round from the keyboard:** a controller's right stick looks round (M8), but the keyboard's keys go to the narration box. Work out typing against controls first (a key to switch between them, say, or the mouse to look while the box keeps the keys), then give the keyboard and mouse a way to look round.
- **Sound:** the world's own (wind, birds, rain, the river, the sea; by place, time of day and weather), the way of travelling's (hooves and wheels, oars and water, the train on its rails, the tunnel's roar), and music you can narrate ("a slow fiddle tune drifted from the inn", "the music swelled as the town came into view"): the narration sets the music's mood and instruments, as it sets the weather.
- **Other views, as options** (first person stays the default):
  - **Third person:** the camera behind and above the carriage, the boat or the train, so you see yourself travelling.
  - **Second person:** seeing yourself through someone else's eyes. It's rare in games but possible, and suits this one: the camera is an onlooker in the place you're arriving at (at the inn's window, on the bridge), watching you come round the corner. Since the camera's on rails and the place is built before you arrive, it's a matter of placing a watcher in the place's plan and pointing them at the road. Worth trying for the arrival.
  - Both need models seen from outside: a carriage and horses, a boat, a train (the kit gaps).

### Stage 3: Adding NPCs
- **People in places:** LLM agents built from `people_hints`, with goals, secrets and memory of you. Memories are stored as short text entries with embeddings; when you talk to someone, the most relevant ones (by similarity, recency and importance) are pulled into their prompt, so the 8B model's small context window isn't a limit.
- **Talking to people:** by voice, with Piper for their voices; separate modes for narrating and speaking to someone (two buttons, or inferred from how it's phrased).
- **A director** that stirs things up: arrivals, clashing goals, returning grudges and promises.
- **Returning home to changes:** places you go back to have moved on, and the people there remember you.

### Whenever it's needed
- **NobodyWho backend** (llama.cpp inside Godot) as an alternative to Ollama.
- **Releases** with exported builds, once there's a way to ship or point at the model.

## Open questions (from the concept)

- How much should the world push back before it stops feeling like the player's story?
- Is there a goal: creative toy, storytelling game, or a journey with a destination?
- What latency feels instant? (M1: median 2.7 s, worst 8.1 s; the reveal in M5 will show whether that hides behind a corner.)
- How will narrating and speaking to someone be told apart once people exist?
