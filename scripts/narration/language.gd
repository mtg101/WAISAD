extends RefCounted
# gdlint: disable=max-line-length
## The language (settled on paper on 12 Dec; this is draft 49, 23 Dec: draft 47 and how rolling the land is): one small set of primitives the
## storyteller writes any narration in, and one builder builds. The traveller's way (stretches
## that turn and climb), the ground beside it, the things there (where each is, how it moves),
## particles, and the light; where the traveller ends, whether that's somewhere new, what they
## ride, and what's only mentioned. Nothing is chosen
## from a list of kinds: what a thing or a surface is stays in the model's own words (golden rule 3).
## The only choices are primitives: how something's laid out or moves, never what it is.
##
## The model never sees a schema's descriptions (Ollama uses the schema only to shape the reply), so
## the prompt carries a guide to every field written from them (`guide`): that doubled the score on
## paper. This is tools/language_drafts/d47.py word for word, as measured there
## (tools/language_try.py); change one, change both, and measure.
##
##   var asked := Language.messages(narration, state)   # then backend.ask_json(asked, Language.schema(state.get("around", [])))

const TITLE := "language"
## The traveller's two states at the end of a narration (the answer's "ends").
const STILL_TRAVELLING := "still travelling"
const STOPPED := "stopped or staying"
## Which way the sun's going (draft 46's light sun_going).
const CLIMBING := "climbing"
const GOING_DOWN := "going down"
## When a thing gives light (draft 47's gives_light): lit now, or lit as it gets dark.
const LIT_NOW := "now"
const LIT_FROM_DUSK := "from dusk"
## How the traveller travels before the first narration, as the words after "travelling".
const FIRST_RIDE := "in a horse-drawn carriage"
## What's round the traveller (draft 26): told, the storyteller keeps it, its words and its side; not
## told, a river on the left was redrawn on the right, a church named again was made again (20 Dec).
## On 6 narrations about what's there, 10 of 12 checks against draft 24's 3; on 51 ordinary ones
## told a farmhouse was there, 41 passed (42 untold) and 6 drew it again (draft 25's wording: 23).
## Each thing then says which of those it is (draft 27: `already_there`), so the one drawn is changed,
## not drawn again ahead (SceneAlready): 11 of 12, 42 of 51, and the 5 farmhouses all marked as there.
const AROUND := " Already round them, and already drawn: %s. Leave these out of the answer unless the narration is about one of them; then it is the same one: call it by the same words, and keep it on the same side."
## The places been to (draft 29): each with its way back, the way taken the other way round, to go back
## by unless the narration says another; and places pointed at on the map, with what was there.
const BEEN := " Places they've been before (if they go back to one, call it the same, and go back the way they came unless the narration says another way): %s."
const POINTED := " The player points at places they've been, and what was there: %s."
## The most things told round the traveller: the nearest first.
const AROUND_THINGS := 8
## A ground's where (the schema's own choices), as said round the traveller.
const SIDE_SAID := {"left": "on the left", "right": "on the right", "everywhere": "on both sides", "ahead": "ahead"}  # list-check: not content (the language's own where choices, in words)

const INSTRUCTIONS := "You turn a player's narration into a world a game will build. The player narrates a journey, and whatever they narrate happens. Write what the narration makes happen, in the answer's building blocks: the traveller's way (stretches that turn and climb), the ground beside it, the things there (where each is, how it moves), particles, and the light. Take the narration literally, however strange: whatever it says is so, exactly as it says. Nothing is chosen from a list of kinds: say in plain words what each thing or surface is, and give its numbers. Be brief: leave out anything the narration and the scene don't need. Sizes in metres, colours as #rrggbb.\n\nThe answer's fields:\n"
const NARRATION_MARK := "Narration: \""


static func _num() -> Dictionary:
	return {"type": "number"}


static func _words() -> Dictionary:
	return {"type": "string"}


static func _described(of: Dictionary, description: String) -> Dictionary:
	var out := of.duplicate()
	out["description"] = description
	return out


static func _surface() -> Dictionary:
	return {
		"type": "object",
		"description": "What a ground, a way or a thing's skin is: in plain words, its main colour, and whether it's water.",
		"properties": {"what": _words(), "colour": _described(_words(), "#rrggbb"),
			"water": {"type": "boolean", "description": "true if it's water (a sea, lake, river, pond): flat, and boats float on it"}},
		"required": ["what", "colour", "water"],  # list-check: not content (the answer's field names)
	}


static func _at() -> Dictionary:
	return {
		"type": "object",
		"description": ("Where it is. stretch: the number of the traveller's stretch it's beside (0 first), or -1 around where the traveller "
			+ "is when the narration ends, whether they've stopped there or are still going. along_m: how many metres along that stretch. bearing_deg: which hand it's on, for the traveller looking along the way ahead: on their right hand is positive (90 beside them on the right), on their left hand negative (-90 beside them on the left), 0 straight ahead, 180 behind. "
			+ "distance_m from the traveller's way. height_m: how far its bottom is above the ground or water under it: 0 for anything "
			+ "standing or floating on the surface, above 0 for anything in the air. A part (hangs_on set) has its whole's stretch, along_m, "
			+ "bearing and distance, and height_m is how far up the whole it is."),
		"properties": {"stretch": {"type": "integer"}, "along_m": _num(), "bearing_deg": _num(), "distance_m": _num(), "height_m": _num()},
		"required": ["stretch", "along_m", "bearing_deg", "distance_m", "height_m"],
	}


static func _path() -> Dictionary:
	return {
		"type": "object",
		"description": ("How it moves. still; flying or going round in circles (the whole thing travels round and round one spot); passing across"
			+ " and away (it travels across the scene, heading_deg from the way ahead); following the traveller (it goes along with the"
			+ " traveller, behind or beside, keeping up with them, for for_m metres, then its own way); spinning in place (it stays put"
			+ " and it, or a part of it, rotates: what_spins names that part, which isn't a thing of its own); swinging or flapping in "
			+ "place (it stays put and sways or flutters back and forth: a lantern on a bracket, a gate in the wind, a bell rope)."),
		"properties": {
			"kind": {"type": "string", "enum": ["still", "flying or going round in circles", "passing across and away", "following the traveller", "spinning in place", "swinging or flapping in place"]},  # list-check: not content (the language's primitives: how anything moves)
			"speed_m_s": _num(), "heading_deg": _num(), "for_m": _num(), "what_spins": _words(),
			"starts_after_s": _described(_num(), "how many seconds after the scene is there before it starts to move: a coach that sets off from the inn, a farmer who walks off to the fields after a while; 0 when it's moving from the start, or still"),
			"when_near": {
				"type": "object",
				"description": "what it does when the traveller comes near it or looks at it: living things often do something (ducks scatter, a crow flies away, a cat looks up, a dog comes over); things that aren't alive do nothing",
				"properties": {"does": {"type": "string", "enum": ["nothing", "scatters", "flies away", "looks up", "comes over"]},  # list-check: not content (the language's primitives: what anything does as the traveller comes)
					"near_m": _described(_num(), "how near the traveller comes before it does; 0 for nothing")},
				"required": ["does", "near_m"],  # list-check: not content (the answer's field names)
			},
		},
		"required": ["kind", "speed_m_s", "starts_after_s", "when_near"],  # list-check: not content (the answer's field names)
	}


## A thing; told what's round the traveller (draft 27), it says which of those it is, word for word.
static func _thing(around: Array) -> Dictionary:
	var props := {"id": _words()}
	if not around.is_empty():
		props["already_there"] = {"type": "string", "enum": [""] + around,
			"description": ("if it's one of those already round them, which one, word for word as listed; '' if it's new. "
				+ "One already there stays where it is: give it as it is now, with what the narration changes")}
	return {
		"type": "object",
		"description": ("Anything there now: a building, a creature, a boat, a wall, a tree, a flock. Made from its words. One entry for "
			+ "each kind of thing: many of a kind is one entry with a count and an arrangement, and somewhere big is its parts "
			+ "(its buildings, its wall, its square), not one thing."),
		"properties": props.merged({
			"what": _described(_words(), "What it is, in a few plain words (it's designed from these)."),
			"count": {"type": "integer"},
			"size_m": {"type": "array", "items": _num(), "description": "width (side to side), depth (front to back, the way facing_deg points, so a long thing's length), height of one"},
			"arrangement": {"type": "string", "enum": ["just one", "ring round", "in a line", "cluster", "scattered"],  # list-check: not content (the language's primitives: how anything is laid out)
				"description": "how it's laid out: a wall or fence enclosing something, or stones in a circle, is one thing laid out as a ring round, not separate pieces"},
			"extent_m": _described(_num(), "how far the arrangement spreads: a ring's radius, a line's length, a cluster's or a scattering's width; 0 for just one"),
			"facing_deg": _described(_num(), "which way its front or its length points, from the way ahead: 0 along the way, 90 across it"),
			"facing_spread_deg": _described(_num(), "how much each one's facing differs from facing_deg, either way: 180 when each faces any way at all, as living things standing or moving about on their own do (animals, birds, people milling); 0 when all face the same way, as things set out in order do (stalls in a row, houses along a street, a parked line of carts); 90 for a loose group facing roughly one way; 0 for just one"),
			"hangs_on": _described(_words(), "the id of the thing it's part of or hangs from, or ''"),
			"at": _at(),
			"path": _path(),
			"colour": _described(_words(), "#rrggbb"),
			"own_ground": _own_ground(),
			"gives_light": {"type": "string", "enum": ["no", LIT_NOW, LIT_FROM_DUSK],  # list-check: not content (the language's primitives: when anything gives light)
				"description": "whether it gives off light: 'now' if it's burning or shining now; 'from dusk' if it's not lit yet but people light it as it gets dark; 'no' for anything else. A building gives none itself: a light outside it is a thing of its own hanging on it (hangs_on), such as a torch in an iron wall sconce or a lamp under an archway; one standing in the open is a thing of its own too, such as a lamp on a post or a bonfire on a green"},
			"light_colour": _described(_words(), "#rrggbb, the colour of the light it gives; '' if it gives none"),
		}),
		"required": props.keys() + ["what", "count", "size_m", "arrangement", "extent_m", "facing_deg", "facing_spread_deg", "hangs_on", "at", "path", "colour", "own_ground", "gives_light", "light_colour"],  # list-check: not content (the answer's field names)
	}


## The ground right round a thing as its own patch (draft 39): a garden, a yard, a lawn; drawn round it
## where it stands (ScenePatch), with a path to the way if one leads there.
static func _own_ground() -> Dictionary:
	return {
		"type": "object",
		"description": "the ground right round it as its own patch (a vegetable garden round a cottage, a cobbled yard by an inn, a lawn round a chapel); what '' for none, as for most things out in the country",
		"properties": {"what": _words(), "colour": _described(_words(), "#rrggbb"),
			"reach_m": _described(_num(), "how far it reaches out past the thing's sides"),
			"path_to_way": _described({"type": "boolean"}, "true if a path leads from the thing to the traveller's way")},
		"required": ["what", "colour", "reach_m", "path_to_way"],  # list-check: not content (the answer's field names)
	}


static func _ground() -> Dictionary:
	return {
		"type": "object",
		"description": "A stretch of ground: where, what it is, and what grows or lies scattered on it.",
		"properties": {
			"where": {"type": "string", "enum": ["everywhere", "left", "right", "ahead", "around the place"]},  # list-check: not content (the language's primitives: where ground lies)
			"stretch": _described({"type": "integer"}, "the traveller's stretch it's beside, or -1 for the place"),
			"surface": _surface(),
			"lie": _described(_words(), "the land's shape here, in a few words: level, undulating, climbing to a brow, dropping into a hollow"),
			"rise_m": _described(_num(), "how far the land rises from the way to the far side of this ground (- falls away), 0 flat"),
			"scatter": {"type": "array", "items": {"type": "object", "properties": {"what": _words(), "per_100_m2": _num(),
				"height_m": _described(_num(), "how tall one of them is, in metres, at its real size")}, "required": ["what", "per_100_m2", "height_m"]}},  # list-check: not content (the answer's field names)
		},
		"required": ["where", "stretch", "surface", "lie", "rise_m", "scatter"],  # list-check: not content (the answer's field names)
	}


static func _stretch() -> Dictionary:
	return {
		"type": "object",
		"description": "A stretch of the traveller's way.",
		"properties": {
			"length_m": _described(_num(), "how far it goes; if the narration doesn't say, as far as it takes to pass what it describes"),
			"turn_deg": _described(_num(), "the whole change of direction over the stretch, - left, + right: a right-angle bend is 90, a bend that doubles back on itself 180"),
			"climb_m": _described(_num(), "how far it rises (- falls)"),
			"way": _surface(),
			"way_width_m": _num(),
			"hides_what_follows": {"type": "boolean", "description": "does it end out of sight of what's next (a crest, a bend, a tunnel, fog)?"},
		},
		"required": ["length_m", "turn_deg", "climb_m", "way", "way_width_m", "hides_what_follows"],
	}


## Another way meeting the traveller's (draft 40): a road, track, railway, river or stream joining it,
## leaving it, or crossing it (both sides); drawn off the way as the expected's side ways are.
static func _side_way() -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"stretch": _described({"type": "integer"}, "the traveller's stretch it meets (0 first)"),
			"along_m": _described(_num(), "how many metres along that stretch"),
			"side": {"type": "string", "enum": ["left", "right", "both"], "description": "the side it goes off on; both for one that crosses the way"},  # list-check: not content (the sides of the way)
			"angle_deg": _described(_num(), "the angle it leaves at, from the way ahead: 90 straight off to the side, small for one that bears away"),
			"length_m": _num(),
			"width_m": _num(),
			"what": _described(_words(), "what it is, in a few words (a holloway, a mill leat, a sunken lane)"),
			"colour": _described(_words(), "#rrggbb"),
			"water": {"type": "boolean", "description": "true for a river, stream or canal"},
		},
		"required": ["stretch", "along_m", "side", "angle_deg", "length_m", "width_m", "what", "colour", "water"],  # list-check: not content (the answer's field names)
	}


static func _particles() -> Dictionary:
	return {
		"type": "object",
		"description": ("Only what's seen moving through the air: rain, snow, smoke, sparks, dust, falling leaves. Not the air, wind "
			+ "or light; birds and bats are things. Rain, snow or hail falling is the weather's: here, everywhere, never a thing."),
		"properties": {
			"what": _words(), "colour": _words(), "per_m3": _num(),
			"fall_m_s": _described(_num(), "- rises"),
			"where": _described(_words(), "'everywhere', or the id of the thing it comes from"),
		},
		"required": ["what", "colour", "per_m3", "fall_m_s", "where"],
	}


static func _light() -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"sun_height_deg": _num(), "sky_colour": _words(),
			"sun_going": {"type": "string", "enum": [CLIMBING, GOING_DOWN], "description": "climbing from dawn to noon; going down from noon to dusk, and at night"},
			"cloud": _described(_num(), "0 to 1"), "haze": _described(_num(), "0 to 1: mist, fog, dust in the air"),
		},
		"required": ["sun_height_deg", "sky_colour", "sun_going", "cloud", "haze"],  # list-check: not content (the answer's field names)
	}


## Something seen far off past the scene (draft 46): drawn as a silhouette against the sky.
static func _far_off() -> Dictionary:
	return {
		"type": "object",
		"description": "Something seen far off, past the scene, on the skyline: drawn as a silhouette against the sky.",
		"properties": {
			"what": _described(_words(), "what it is, in a few words (a long chalk ridge, a lone tower on a far rise, a gasworks' plume)"),
			"colour": _described(_words(), "#rrggbb, as it looks from here, paled by the distance"),
			"bearing_deg": _described(_num(), "which hand it's on, as for a thing: 0 straight ahead, positive right, negative left, 180 behind"),
			"distance_m": _num(),
			"height_m": _described(_num(), "how tall it stands above the land"),
			"width_m": _described(_num(), "how wide it spreads along the skyline"),
		},
		"required": ["what", "colour", "bearing_deg", "distance_m", "height_m", "width_m"],  # list-check: not content (the answer's field names)
	}


## The answer's schema, sent as Ollama's `format`. Its keys are in the order the model should
## think in: its own reading first, then where the traveller ends.
## Told what's round the traveller (around_of), each thing says whether it's one of those (draft 27);
## with nothing round them it's draft 24's schema.
static func schema(around := []) -> Dictionary:
	var props := {}
	props["reading"] = _described(_words(), "First, in two or three short sentences of your own: how the traveller moves, what's there and where.")
	props["ends"] = {"type": "string", "enum": [STILL_TRAVELLING, STOPPED],
		"description": ("Where the traveller is when the narration ends. The journey goes on unless the narration says the traveller "
			+ "stops, arrives or stays: still travelling, passing things by, whatever else happens around them. stopped or "
			+ "staying: they've reached or entered somewhere and are there now, stopped, or were already somewhere and "
			+ "haven't left. Weather, the light, and seeing something ahead or far off don't stop them.")}
	props["somewhere_new"] = {"type": "boolean", "description": ("Has the traveller reached somewhere new, a place of its own with things to build round them? "
		+ "No if they're still travelling, or have only halted by the way, or were already there.")}
	props["place"] = _described(_words(), ("if the traveller ends at a place, its own name: the name the narration gives it, else a name you make up "
		+ "that suits it (a name, like Almondberry or Kettlewick, not what it is: that shows in its things); else ''"))
	props["riding"] = _described(_words(), "how the traveller travels at the end, as the words that follow 'travelling' (in a cart, on a mule, aboard a ship): the same as before unless the narration changes it. Their own ride goes here, not in things")
	props["riding_size_m"] = {"type": "array", "items": _num(), "description": "how big what carries them is (on foot, the traveller themselves): width (side to side), depth (front to back), height"}
	props["stretches"] = {"type": "array", "items": _stretch(), "description": "the traveller's way during the narration, in order (none if they don't move)"}
	props["heading_deg"] = _described(_num(), "which way the traveller faces at the end, as a compass bearing: 0 north, 90 east, 180 south, 270 west; as before unless the narration turns them or says which way")
	props["side_ways"] = {"type": "array", "items": _side_way(),
		"description": ("every other way the narration says meets the traveller's way along these stretches, by land or water: a road, track "
			+ "or railway, or a river, stream or channel, joining it, leaving it or crossing it; none if it says of none")}
	props["ground"] = {"type": "array", "items": _ground()}
	props["things"] = {"type": "array", "items": _thing(around), "description": "only what's there now, not the traveller's own ride"}
	props["particles"] = {"type": "array", "items": _particles()}
	props["far_off"] = {"type": "array", "items": _far_off(),
		"description": "what's seen far off past the scene, as the narration says or the land would show (a vale's far side, the edge of the sea, a town's roofs ahead); none on a closed-in road or in fog"}
	props["light"] = _light()
	props["weather"] = _described(_words(), "the weather now, in a few words (clear and still, a fine drizzle, snow falling thickly): the same as before unless the narration changes it")
	props["swells_m"] = _described(_num(), "how high the land's swells rise and fall round here, in metres: 0 level, a few gently rolling, 15 or more hilly; the same as before unless the narration changes it")
	props["heard"] = {"type": "object", "description": "what the traveller hears now",
		"properties": {"around": _described(_words(), "the sounds round them, in a few words (wind in the reeds, a distant bell, the wheels on the stones)"),
			"music": _described(_words(), "any music playing or sung, in a few words (a fiddler's jig, a drover's song), else ''")},
		"required": ["around", "music"]}  # list-check: not content (the answer's field names)
	props["only_mentioned"] = {"type": "array", "items": _words(),
		"description": "things named that aren't there now (remembered, left behind, passed up, hoped for): these go here, not in things"}
	return {"title": TITLE, "type": "object", "properties": props, "required": props.keys()}


## Lines describing every field of the answer, from the schema's own descriptions (as d11's
## `guide`, so the prompt is the one measured).
static func guide(node: Dictionary, depth := 0) -> Array:
	var lines := []
	var properties: Dictionary = node.get("properties", {})
	for key in properties:
		var sub: Dictionary = properties[key]
		var item: Dictionary = sub.get("items", sub) if sub.get("type", "") == "array" else sub
		var bits := []
		var said := str(sub.get("description", item.get("description", "")))
		if said != "":
			bits.append(said)
		if item.has("enum"):
			var plain: bool = item["enum"].all(func(e): return str(e) != "" and not str(e).contains(", "))  # choices that are the answer's own words run together
			bits.append("one of: " + (", ".join(PackedStringArray(item["enum"])) if plain else "; ".join(PackedStringArray(item["enum"].map(func(e): return "\"%s\"" % e)))))
		if sub.get("type", "") == "array":
			bits.append("a list")
		var text := "; ".join(PackedStringArray(bits))
		lines.append("%s- %s%s" % ["  ".repeat(depth), key, (": " + text) if text != "" else ""])
		if item.has("properties"):
			lines.append_array(guide(item, depth + 1))
	return lines


## The prompt, as one user message (as the paper try asked it).
## state: {"time_of_day", "weather", "where" (optional), "riding" (optional: the last answer's),
## "been" (optional: the places been to, [{"called", "back": the ways back}] or their words, so going
## back to one names it as before and goes back the way it came: scene_world.gd),
## "around" (optional: what's round the traveller, as around_of gives it)}.
## "pointed" (optional: places pointed at on the map, [{"called", "things"}], scene_map.gd),
## "heading" (optional, draft 46: which way they're heading, in words: "north-east").
## As draft 32 asked them (draft 29's sentences); without either, the measured prompt's unchanged.
static func prompt(narration: String, state: Dictionary) -> String:
	var around: Array = state.get("around", []) if state.get("around", []) is Array else []
	return (INSTRUCTIONS + "\n".join(PackedStringArray(guide(schema(around)))) + "\n\n" + situation(state) + "\n\n"
		+ NARRATION_MARK + narration.strip_edges() + "\"\n")


## Where the traveller is, as the prompt tells it before the narration (also shown in the world panel:
## scene_world_panel.gd), from the same state.
static func situation(state: Dictionary) -> String:
	var where := str(state.get("where", "")).strip_edges().trim_suffix(".")
	var riding := str(state.get("riding", "")).strip_edges().trim_suffix(".")
	var been: Array = state.get("been", []) if state.get("been", []) is Array else []
	var around: Array = state.get("around", []) if state.get("around", []) is Array else []
	var heading := str(state.get("heading", "")).strip_edges()
	return "Where the traveller is before the narration: %s, travelling %s%s. It is %s, and the weather is %s.%s%s%s" % [
		where if where != "" else "on the road", riding if riding != "" else FIRST_RIDE, " heading %s" % heading if heading != "" else "", state.get("time_of_day", "day"), state.get("weather", "clear"),
		land(state.get("swells")),
		been_said(been, state.get("pointed", []) if state.get("pointed", []) is Array else []),
		AROUND % "; ".join(PackedStringArray(around)) if not around.is_empty() else ""]


## How rolling the land was told (draft 49): '' if not known yet; level under 1 m.
static func land(swells: Variant) -> String:
	if not (swells is float or swells is int):
		return ""
	return " The land round here is level." if float(swells) < 1.0 else " The land round here rises and falls in swells about %s m high." % _g(float(swells))


## A number as Python's %g writes it (4.0 as 4, 2.5 as 2.5), as the draft on paper does.
static func _g(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else str(x)


## What's round the traveller, from an answer (the scene just drawn), in its own words: its way
## ("the way, a lane"), its grounds by side ("a river on the left", "fields on both sides"), and its
## things by the hand they're on ("a stone church on the right"), the nearest first. [] if none.
## The time the storyteller's told, from a light: how high the sun is, which way it's going (draft 46's
## sun_going, if said), and the sky.
static func time_told(light: Dictionary) -> String:
	var way := str(light.get("sun_going", ""))
	return "a time when the sun is %d° above the horizon%s and the sky is %s" % [int(float(light.get("sun_height_deg", 30))),
		" and %s" % way if way in [CLIMBING, GOING_DOWN] else "", str(light.get("sky_colour", ""))]


static func around_of(answer: Dictionary) -> Array:
	var told := []
	var stretches: Array = answer.get("stretches", []) if answer.get("stretches", []) is Array else []
	if not stretches.is_empty() and stretches[-1] is Dictionary and stretches[-1].get("way", {}) is Dictionary:
		var way := str(stretches[-1].get("way", {}).get("what", "")).strip_edges()  # a stretch with no way (22 Dec: carried on at a place, then fed the pigeons)
		if way != "":
			told.append("the way, %s" % way)
	for g in answer.get("ground", []) if answer.get("ground", []) is Array else []:
		var what := str(g.get("surface", {}).get("what", "")).strip_edges() if g is Dictionary and g.get("surface", {}) is Dictionary else ""
		if what != "":
			var where := str(g.get("where", ""))
			told.append("%s %s" % [what, SIDE_SAID.get(where, "round the place")])
	var things: Array = (answer.get("things", []) if answer.get("things", []) is Array else []).filter(func(t): return t is Dictionary and str(t.get("what", "")).strip_edges() != "" and str(t.get("hangs_on", "")) == "")
	things.sort_custom(func(a, b): return float(a.get("at", {}).get("distance_m", 0.0)) < float(b.get("at", {}).get("distance_m", 0.0)))
	for t in things.slice(0, AROUND_THINGS):
		told.append(told_as(t))
	return told


## A thing as the storyteller's told of it round the traveller: its words and the hand it's on.
static func told_as(thing: Dictionary) -> String:
	var at: Dictionary = thing.get("at", {}) if thing.get("at", {}) is Dictionary else {}
	var bearing := wrapf(float(at.get("bearing_deg", 0.0)), -180.0, 180.0)
	return "%s %s" % [str(thing.get("what", "")).strip_edges(), "on the right" if bearing >= 15.0 and bearing <= 165.0 else ("on the left" if bearing <= -15.0 and bearing >= -165.0 else "ahead")]


## The places been to, each with its way back (draft 29), and those pointed at with what was there.
static func been_said(been: Array, pointed: Array) -> String:
	if been.is_empty():
		return ""
	var said := []
	for p in been:
		var back: Array = p.get("back", []) if p is Dictionary and p.get("back", []) is Array else []
		var called := str(p.get("called", "")) if p is Dictionary else str(p)
		said.append(called + (" (the way back to it: %s)" % ", then ".join(PackedStringArray(back)) if not back.is_empty() else ""))
	var out := BEEN % "; ".join(PackedStringArray(said))
	var shown := []
	for p in pointed:
		if p is Dictionary:
			shown.append("%s: %s" % [str(p.get("called", "")), ", ".join(PackedStringArray(p.get("things", [])))])
	return out + (POINTED % "; ".join(PackedStringArray(shown)) if not shown.is_empty() else "")


static func messages(narration: String, state: Dictionary) -> Array:
	return [{"role": "user", "content": prompt(narration, state)}]  # list-check: not content (the chat's keys)


## The narration in a language prompt (for the fake AI).
static func narration_in(chat: Array) -> String:
	var content := str(chat[-1].get("content", "")) if not chat.is_empty() else ""
	var at := content.rfind(NARRATION_MARK)
	return content.substr(at + NARRATION_MARK.length()).strip_edges().trim_suffix("\"") if at >= 0 else ""


## Whether an answer leaves the traveller stopped somewhere (an arrival), rather than on the way.
static func stops(answer: Dictionary) -> bool:
	return str(answer.get("ends", "")) == STOPPED
