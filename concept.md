# Concept: When All Is Said and Done (WAISAD)

> You tell the story of a journey, and the world builds itself around the next corner.

## The pitch

The player is both the traveller and the storyteller. They describe where they are and where they go next ("the road winds down to a river", "as night falls the carriage pulls into an inn, just as the rain starts"), and the world appears to match. Once something has been made, it is canon: it stays on the map, and you can go back to it.

The player's words decide **what** is there. The world decides **what's going on** there, so it can surprise the player instead of simply doing what it's told.

## Core loop

1. **Arrive** at a place and look around.
2. **Set off** by describing how you leave: road, river, train, boat.
3. **Travel** while describing what you pass and what the weather does.
4. **Arrive** at a new place by describing it. It gets built out of sight, then revealed.
5. Repeat. Over time the world becomes a map of places linked by journeys.

Everything the player says fits into three things: **arrive, travel, let time pass.**

## Building blocks

### Places
Where you stop: a village, an inn, a station, an island, a harbour. They persist once made.
- First version: the camera turns slowly on the spot to show the street or square, like a scene opening in a film. There's no walking yet.
- Later: going inside buildings, and people living there.
- All movement is narrated: the player never walks around on their own. They can still look around with the right stick.

### Journeys
The links between places. The way of travelling is chosen by what the player says, and the scenery keeps streaming until they narrate an arrival.

| Way of travelling | Vocabulary | Natural place to hide loading |
|---|---|---|
| Road / carriage | bends, hills, woods, crossroads | corners, hill crests |
| River | meanders, banks, locks, waterfalls | bends, overhanging trees |
| Train | cuttings, viaducts, stations | tunnels |
| Boat | open water, fog banks, islands | fog, the horizon (show a distant silhouette first) |

During a journey, the player can add things without stopping: "we pass a shrine", "a broken cart blocks the road", "a storm comes in".

### Other kinds of place (later)
- **Wilderness:** open land with no path, like a moor, forest or open sea. You roam it rather than stopping.
- **Inside / below:** cellars, caves, towers. Places nested inside places.
- **Events:** a festival, a fire, a wedding. They change a place while you're there.
- **Time passing:** "we stay the winter", "years later I return".
- **Thresholds:** an odd door, a mist, a dream, for places that shouldn't exist.

### Weather and time of day
These give the most mood for the least effort: mostly shaders, particles and light, with no new models. They're easy to narrate, they hide the distance (fog, rain), they change journeys (storms, snowed-in passes), and later they change what people do.

## From narration to world

The LLM never places anything at coordinates. It describes **what** is there and **how things relate**, and ordinary code works out where.

1. **Narration in.** The player types (voice comes later).
2. **The LLM writes a structured spec.** It covers time, weather, the type of place, features, buildings and how they relate ("near the square", "on the river"), plus **implied details** the player didn't say (a carriage arriving at an inn means a yard and stables).
3. **The spec is validated.** Structured output (a JSON schema or grammar) limits the LLM to asset IDs that actually exist.
4. **Layout code** handles terrain, the road or river path, plots, placing buildings by scoring their constraints, and scattering props and foliage by rules.
5. **Building** assembles kit pieces: walls, roofs, doors facing the road, lanterns, chimney smoke.
6. **The reveal.** It's built out of sight, then the corner, tunnel, fog or horizon shows it.

Example narration:

> "As night approached the carriage pulled into an inn, just as the rain started to fall. The innkeeper was a jolly old man, and his wife cooked the meals. A few other travellers were in the inn, and kept to themselves."

The resulting spec includes: dusk turning to night, rain starting, the carriage journey ending, an inn with a stable yard, lit lanterns and warm windows, an innkeeper (jolly, old), a cook (his wife), and three travellers who keep to themselves. The world decides **why** they keep to themselves.

### Making it land
- **Reflect the player's words back:** every detail they wrote should be visibly there.
- **Add one implied detail** they didn't write, so it feels like the world understood them.
- **Add one twist** the world chose itself: the inn is shut, the innkeeper's missing, a traveller keeps watching you.
- **Show it being built** (roads drawing out, buildings rising, smoke starting) rather than fading in a finished scene.

## When an asset doesn't exist

The kit sets the limit. If the player asks for a hovercraft or a tent:
- **Give the LLM the catalogue** so it picks the nearest real asset (a ferry with lots of spray, a market stall with a canvas roof).
- **Explain it in the story:** "the hovercraft was laid up for repairs, so an old ferryman rowed you across."
- **Build simple things from parts:** tents, fences, stalls, rafts and signposts from basic shapes and materials.
- **Let the setting guide what people ask for:** a clearly rustic, painterly world makes hovercraft requests unlikely.
- **Log every substitution** ("asked for tent, used stall"). That log is the list of assets to add next.
- Later: generate missing assets in the background so they appear on your next visit.

## Art direction

- **Painterly, Ghibli-ish:** soft light, gentle colours, painted skies, foliage that moves in the wind, haze in the distance, low contrast, no thick black outlines.
- **One shader and post-process pass over everything**, so assets from different sources look like they belong together.
- **Make the 3D itself soft** rather than mixing it with sharper 2D art. Ni no Kuni showed that hand-drawn cutscenes beside crisp 3D make the 3D look worse. Generated 2D art is only for things that are naturally flat: skies, distant backdrops, UI.
- **Start with one asset kit family** to avoid scale and style mismatches.

## Technology

- **Engine:** Godot 4.7, GDScript.
- **LLM:** local, through Ollama (qwen3.5:9b; llama3.1:8b to start). Later option: embed it with NobodyWho (llama.cpp inside Godot) as a second backend.
- **Assets:** CC0 / free kit packs first; Blender for fixes and scripted generation.
- **Voice (later):** Whisper (whisper.cpp) for speech to text, Piper for NPC voices, all running locally.
- **Habits carried over from KTBT:** tests with a fake AI and seeded randomness, an offline canned mode, logging everything so the logs can confirm what was built where, docs kept up to date.

## First proof of concept: world only, no people

Goal: find out whether going round the corner into a river you just described gives you a little thrill.

- No player controller: **places** use the slow turn on the spot, and **journeys** run on rails.
- One way of travelling to start (road by carriage), then river, train and boat.
- Three or four kinds of place from one kit: inn, river crossing, hamlet, forest clearing.
- Typed narration → LLM → spec → layout → kit → reveal.
- Weather (clear, cloudy, rain, storm, fog) and time of day (day, dusk, night).
- Hiding generation behind corners, fog and hill crests.
- Logged substitutions for missing assets.
- A fake AI mode, so it can be tested without a GPU.

If the reveal feels flat, find out why before building anything else.

## Later: people

- **People in places** as LLM agents with their own goals, secrets and memory of you.
- **Fellow passengers** to talk to on trains and boats.
- **A director:** agents alone get dull. Like KTBT's PD and RimWorld's storytellers, something has to stir things up: clashing goals, new arrivals, events, and grudges or promises that come back later.
- **Talking to people:** by voice, with separate modes for narrating and speaking to someone (two buttons, or inferred from how it's phrased).

## Later: payoffs

- A hand-drawn-style **map** of the routes you've made.
- A **storybook** of the journey, written from what happened.
- **Returning home** to find things have changed while you were away.
- Going back along old routes to places you narrated weeks ago, where people remember you.

## Open questions

- What's the setting? Rustic pastoral, early railway, light fantasy?
- How much should the world push back before it stops feeling like *your* story?
- What's the goal, if any? A creative toy, a storytelling game, or a journey with somewhere to get to?
- How quickly does generation need to happen to feel instant, and what's the fallback when it's slow?
- How are narrating and speaking to someone told apart once there are people?

## Parked ideas

- Describing a whole village in one go and editing it in words (good for an initial wow, poor for precise edits; a hybrid of describing and dragging would be needed).
- Sentient spaceships in a wormhole-linked galaxy, where systems are generated on first jump and then become canon.
- A realistic, Skyrim-style look (Unreal + PCG). Too heavy alongside a local LLM and on lower-end machines.
