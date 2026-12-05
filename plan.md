# WAISAD: Plan

What's left to build for [When All Is Said and Done](concept.md). **Only what's still to do goes here, never what's done:** when something's built, it comes out, into the [devlog](docs/index.md) (and how it works, into [architecture.md](architecture.md)), and a part-built item keeps only what's still to do. The model's quirks are in [llm-tuning.md](llm-tuning.md), testing in [tests.md](tests.md), setup in [toolchain.md](toolchain.md).

The proof of concept asked one question, "does going round the corner into a place you just described give you a little thrill?", and the answer was yes (5 Dec 2026). What's left is [the three stages](#after-the-poc-three-stages), with the issues below picked up as they matter.

What exists now, and how to see it, is in the [README](README.md#status); how it got built, in the [devlog](docs/index.md).

## Next: M9, the kit matched by meaning, and shapes the model makes

Stage 2's first and fourth rungs (below), brought forward: what you name is found in the kit by meaning, and when the kit has nothing for it, LLaMA-Mesh makes a low-poly shape of it, in the background. Until rungs 2 and 3 exist, the ladder is: the kit's piece (by meaning), a generated shape, the nearest piece. In this order: the try-out first (it says whether shapes are worth building in at all, and needs nothing else); then matching by meaning (it's what decides that the kit has nothing, so no shape is made for a "hovel" when there's a hut, and a saved windmill is found again for "the old mill"); then shapes in the game. Variations (rung 2) and recipes (rung 3) after, in the order the try-out's sheet and the substitution log suggest: recipes stay in the kit's style, shapes cover anything. The model: LLaMA-Mesh (NVIDIA's Llama 3.1 8B taught to write meshes as text), from a community 4-bit copy (Q4_K_M, about 4.9 GB; bartowski's or another on Hugging Face), pulled into Ollama with `ollama pull hf.co/<repo>:Q4_K_M`. Its licence is Llama 3.1's, as the storyteller's is. The game, with all its models, stays under 10 GB of video memory (an RTX 3080 Ti's 12 GB, with room to watch something else while it runs); the storyteller is about 5 to 6 GB, whisper and Godot about 1 GB each. TRELLIS.2 and Hunyuan3D make far better models but need about 16 GB: out.

**1. Try it out (a tool; nothing in the game changes).** `tools/mesh_try.py`: asks LLaMA-Mesh for a list of things the kit lacks (from the substitution log: a windmill, gallows, a cart, a scarecrow, a beehive, a signpost with arms, a rowing boat, a hay cart), several times each, and keeps each mesh as an OBJ with its timing, its length, and the video memory in use (`nvidia-smi`) with the storyteller loaded alongside and without. A sketch scene puts them in a row in the painted look, for shot.py, and a sheet goes in the devlog.
*You'll see:* a sheet of generated things in the game's look, with how long each took. *It answers:* how long a shape takes (guess: 30 s to a minute); whether it and the storyteller fit together under 10 GB (about 5 + 5 GB, plus whisper and Godot: probably not, so they take turns); and whether the shapes are good enough close up, only far off, or not at all. If not at all, M9 stops here, and the devlog says why.

**2. The kit matched by meaning** (rung 1). Each catalogue entry gets a one-line description, embedded by Ollama's embedding model (as places are for going back); a word the narration names is matched to the nearest entry by meaning, over a threshold, replacing the hand-kept word lists (coverage's words, substitutions' synonyms). Saved shapes join the catalogue with their own descriptions, so they're found the same way. On the bench first: it mustn't lose any of its 94%.

**3. Checking a shape.** `scripts/mesh/mesh_check.gd`: reads the OBJ the model wrote (it often stops early or repeats itself), and turns it down if it doesn't parse, has too few or too many faces, is flat, or is in pieces. A good one is stood on the ground, centred, and scaled to the size of the thing it replaces (the stand-in's footprint), and given its material: the storyteller picks one of the painted materials (wood, stone, thatch, cloth, iron) for it, since the mesh has no colours. Tests on canned replies, good and broken.

**4. Making them in the game.** A shape is made for each thing that would get a stand-in (nothing in the kit near enough in meaning), queued, one at a time:
- **Taking turns with the storyteller.** Shapes are made only when the storyteller's idle: nothing being asked, nothing waiting its turn. Ollama is told to unload the storyteller (`keep_alive: 0`) and load LLaMA-Mesh, and back again after. A narration while a shape's being made comes first: the shape is stopped and tried again later.
- **Saying so.** While a shape's being made, the status line says the story's developing ("Shaping a windmill... 20 s"), and the list shows it. If the try-out finds whisper must make room too, push to talk says "not now, the story's developing: type it" until it's back; typing always works and waits its turn.
- **The F1 trail** shows each model loading and unloading, each shape asked for, how long it took, what the checks said, and where it went.
- **Canon.** Each shape is saved in the world (`user://shapes/<thing>.obj`, its material and its description), so the same thing, said in any words that mean it, gets the same shape from then on, in every place.
- **Swapping it in.** Where the place is still hidden ahead, the shape replaces its stand-in before the reveal; where it's been seen, it's there next time (a stand-in never changes in front of you).

**5. A fake shape-maker** (canned OBJs) so all of it is tested without a GPU, as the fake storyteller does; the live model gets an opt-in test, and the try-out tool doubles as its bench.

**Questions** (recommendations; answered by the try-out unless said):
- **A narration while a shape's being made: stop the shape, or let it finish first?** Recommendation: stop it; the story comes first, and a shape can wait.
- **Shapes that are only good far off:** use them only beyond a distance (on the skyline, across the river), with the stand-in nearer? Recommendation: decide from the try-out's sheet.
- **Many things wanted at once** (a market's worth): make them all, or only the ones named? Recommendation: only what the narration named, and not more than three a place.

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
- **The model's places vary a lot between runs.** The same narration can come back with the bridge as a prop, the jetty and boat as features, or a "shore" made of a yard. The layout copes (river things go to the river however they're listed), but some runs are sparse. Recommendation: leave it unless it shows in play.
- **Places are small and open.** Everything stands near the road on open grass; there are no fences, walls or paths between buildings yet. Recommendation: add paths and fences next, since the reveal shows what the corner needs (from the hill, the place reads as a few houses on a lawn).

From M5's journeys:
- **Leaving a place with no bridge crosses the water.** Where the road stops at a river (a ferry), setting off again carries the traveller straight over the water, as if on the ferry, with no boat. Recommendation: leave it for now; making it a real crossing means the place's river and the way joining up.
- **The road doesn't draw itself out.** The plan said the road would draw out as the place builds; only the things on it rise. Recommendation: leave it: the reveal works without it.
- **From the model's answer to arriving takes about 22 s** (was 31 s: the road built ahead, the hiding piece, the reveal and stopping). Recommendation: leave it unless it feels slow in play; shorter still would mean building closer, in view.

From M7's ways of travelling:
- **Arriving by water or rail, you step off at the place's edge and go on in at a carriage's pace,** gliding up from the jetty or the platform. Recommendation: leave it until walking (Stage 2's player controller); walking would want a slower pace and a step down from the boat.
- **No locks on the river.** The plan had meanders, banks and locks; there's no lock, since the spec has no feature for one, and adding one means a prompt change and a bench run. Recommendation: leave it.
- **The way of travelling for an arrival is a guess** when the narration doesn't say: "the train pulled in" is by rail and "the boat came in" by water, but "we came to a hamlet" carries on the way it's going. Recommendation: leave it; the model's arrival has no mode in the spec, and words do well enough.
- **Turns are gentle.** A turn off the road curves round a radius of about 80 m, not a corner, because the ground is laid as a strip 70 m either side of the way and a tighter curve folds it; the road you left running on ahead is what makes it read as a turn. Recommendation: leave it until play says it doesn't read; a sharp corner needs the ground laid out round the junction in its own way (a patch, not a strip).
- **No snow, wind or a rainbow yet.** The weathers are clear, cloudy, rain, storm and fog. Snow needs more than falling flakes: white on the ground, roofs and trees, which every material would have to learn (as they learnt wetness); the painted ground and road shaders are where it would start. Recommendation: add snow with the seasons (Stage 2's time passing), and a windy day and a rainbow after rain when sound comes, since wind is mostly heard.
- **From up high, the far country is flat and hazy.** On a ridge the ground falls away to the land, and beyond the ground built along the way the distance is one flat plane, which in the haze can look like a lake. Recommendation: leave it until play; if it jars, give the distance some low hills of its own.
- **Things passed stand halfway along, on either side,** whatever the narration says ("an inn on the left", "the fork by an old oak"). Recommendation: next, if play wants it: a side for each thing passed, like the way's, and things at a fork standing by the junction.
- **A viaduct's valley is hidden from far off,** under the level ground that fills the distance (it's at the height of the land), and opens up within about 110 m. Recommendation: leave it; fog and distance mostly hide it.

From M6's canon:
- **Only the places and the narrated road are canon.** Going back, you pass the same things in reverse order (the shrine, the bridge), but the road between them, its bends and the scenery, is made afresh, and so is the piece that hides the place. Recommendation: leave it unless anyone notices; saving every piece of road is possible (the road is seeded data) but makes the world file much bigger.
- **Going back needs a word for it.** "Back", "again", "returned", "once more" and the like, and naming something the place has ("the inn", "the chapel"). "We came to the inn where we'd slept" with no such word builds a new inn. Recommendation: leave it until play shows misses; then ask the model whether the narration returns somewhere, in the spec.
- **A new session starts on the road from the last place,** not at it. Recommendation: leave it; it's a ride of a few seconds back, and starting there means building it with no reveal.
- **One world.** Starting a new one ("Play WAISAD (a new world)") replaces the old. Recommendation: leave it until a second world is wanted.

## Risks

| Risk | Mitigation |
|---|---|
| LLM too slow to hide behind a corner | Median 2.0 s, worst 6.2 s with a retry (M5's bench). The journey goes on until the place is built (M5): a slow reply only makes the ride longer. Keyword fallback spec. |
| 8B model ignores rules or makes weak twists | Schema constraint, examples, code repairs and checks, one retry; the bench measures every change. Try larger models if hardware allows. |
| Kit looks cheap or mismatched | One kit family, one shader pass, judge under the shader before layout work. |
| Assembling houses from parts is hard | Recipes start hand-written and few (inn, cottage, stable); one place type at a time. |
| Layout looks random or cramped | Simple constraint scoring first, tune against the four place types; keep places small. |

## After the PoC: three stages

Roughly in this order. Stage 1's last part, always on, waits until push to talk has been used for a while, so Stage 2 starts alongside it. Within a stage the order is rough.

### Stage 1: Voice narration
Push to talk came in M8. What's left:
- **Always on** (greyed out in the options for now): narration taken whenever you speak, ended by a pause. Knowing when someone's finished is the hard part: the usual way is to wait for about a second of silence (whisper.cpp has voice activity detection for this), but narration has natural pauses mid-thought, so it would sometimes cut you off or wait too long; and once the game has sounds and music, the microphone hears them too unless you wear headphones. Build it once push to talk has been tried, with the silence's length as a setting.

### Stage 2: Improving the uninhabited world
Still no people: make the world itself richer to narrate and to be in.
- **Player controller and interiors:** get out and walk round a place; go inside buildings.
- **What you name gets made, without listing everything** ("said and done"). Not a word list per thing, but a ladder, each rung tried in turn:
  1. **The kit's piece, matched by meaning:** [M9](#next-m9-the-kit-matched-by-meaning-and-shapes-the-model-makes), brought forward.
  2. **A variation of it.** States that work on anything: ruined (pieces knocked out, the top lowered), overgrown (the ground's carpet up the walls, greened), burnt (blackened, roofless), abandoned (dark windows, no smoke), and size, age and colour. Buildings become generators with settings (footprint, storeys, roof, materials, condition) rather than fixed models. The model says "chapel, ruined, overgrown"; 100 assets with 10 states are 1,000 things.
  3. **A recipe of parts.** A tent is two poles, a ridge pole and cloth over them; a windmill a round tower, a cone roof and four sails. Hand-written at first; later the model proposes them and code checks them, as with specs. The M4 builder places a recipe's parts as it places a place's buildings, so a recipe is a very small place.
  4. **Generated by LLaMA-Mesh:** [M9](#next-m9-the-kit-matched-by-meaning-and-shapes-the-model-makes), brought forward.
  5. **The nearest piece**, logged as wanted (the substitution log).
- **More kit:** the packs for the kit gaps (boats, horses and the like; see Issues), when the substitution log shows they matter.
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
