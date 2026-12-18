extends RefCounted
# gdlint: disable=max-line-length
## The language (settled on paper on 12 Dec; this is draft 24, 18 Dec): one small set of primitives the
## storyteller writes any narration in, and one builder builds. The traveller's way (stretches
## that turn and climb), the ground beside it, the things there (where each is, how it moves),
## particles, and the light; where the traveller ends, whether that's somewhere new, what they
## ride, and what's only mentioned. Nothing is chosen
## from a list of kinds: what a thing or a surface is stays in the model's own words (golden rule 3).
## The only choices are primitives: how something's laid out or moves, never what it is.
##
## The model never sees a schema's descriptions (Ollama uses the schema only to shape the reply), so
## the prompt carries a guide to every field written from them (`guide`): that doubled the score on
## paper. This is tools/language_drafts/d24.py word for word, as measured there
## (tools/language_try.py); change one, change both, and measure.
##
##   var asked := Language.messages(narration, state)   # then backend.ask_json(asked, Language.schema())

const TITLE := "language"
## The traveller's two states at the end of a narration (the answer's "ends").
const STILL_TRAVELLING := "still travelling"
const STOPPED := "stopped or staying"
## How the traveller travels before the first narration, as the words after "travelling".
const FIRST_RIDE := "in a horse-drawn carriage"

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
		"description": ("How it moves. still; flying or going round in circles (the whole thing travels round and round one spot); "
			+ "passing across and away (it travels across the scene, heading_deg from the way ahead); following the traveller (it "
			+ "goes along with the traveller, behind or beside, keeping up with them, for for_m metres, then its own way); spinning in place (it stays put "
			+ "and it, or a part of it, rotates: what_spins names that part, which isn't a thing of its own)."),
		"properties": {
			"kind": {"type": "string", "enum": ["still", "flying or going round in circles", "passing across and away", "following the traveller", "spinning in place"]},  # list-check: not content (the language's primitives: how anything moves)
			"speed_m_s": _num(), "heading_deg": _num(), "for_m": _num(), "what_spins": _words(),
		},
		"required": ["kind", "speed_m_s"],
	}


static func _thing() -> Dictionary:
	return {
		"type": "object",
		"description": ("Anything there now: a building, a creature, a boat, a wall, a tree, a flock. Made from its words. One entry for "
			+ "each kind of thing: many of a kind is one entry with a count and an arrangement, and somewhere big is its parts "
			+ "(its buildings, its wall, its square), not one thing."),
		"properties": {
			"id": _words(),
			"what": _described(_words(), "What it is, in a few plain words (it's designed from these)."),
			"count": {"type": "integer"},
			"size_m": {"type": "array", "items": _num(), "description": "width (side to side), depth (front to back, the way facing_deg points, so a long thing's length), height of one"},
			"arrangement": {"type": "string", "enum": ["just one", "ring round", "in a line", "cluster", "scattered"],  # list-check: not content (the language's primitives: how anything is laid out)
				"description": "how it's laid out: a wall or fence enclosing something, or stones in a circle, is one thing laid out as a ring round, not separate pieces"},
			"extent_m": _described(_num(), "how far the arrangement spreads: a ring's radius, a line's length, a cluster's or a scattering's width; 0 for just one"),
			"facing_deg": _described(_num(), "which way its front or its length points, from the way ahead: 0 along the way, 90 across it"),
			"hangs_on": _described(_words(), "the id of the thing it's part of or hangs from, or ''"),
			"at": _at(),
			"path": _path(),
			"colour": _described(_words(), "#rrggbb"),
		},
		"required": ["id", "what", "count", "size_m", "arrangement", "extent_m", "facing_deg", "hangs_on", "at", "path", "colour"],
	}


static func _ground() -> Dictionary:
	return {
		"type": "object",
		"description": "A stretch of ground: where, what it is, and what grows or lies scattered on it.",
		"properties": {
			"where": {"type": "string", "enum": ["everywhere", "left", "right", "ahead", "around the place"]},  # list-check: not content (the language's primitives: where ground lies)
			"stretch": _described({"type": "integer"}, "the traveller's stretch it's beside, or -1 for the place"),
			"surface": _surface(),
			"scatter": {"type": "array", "items": {"type": "object", "properties": {"what": _words(), "per_100_m2": _num()}, "required": ["what", "per_100_m2"]}},
		},
		"required": ["where", "stretch", "surface", "scatter"],  # list-check: not content (the answer's field names)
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


static func _particles() -> Dictionary:
	return {
		"type": "object",
		"description": ("Only what's seen moving through the air: rain, snow, smoke, sparks, dust, falling leaves. Not the air, wind "
			+ "or light; birds and bats are things."),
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
			"cloud": _described(_num(), "0 to 1"), "haze": _described(_num(), "0 to 1: mist, fog, dust in the air"),
		},
		"required": ["sun_height_deg", "sky_colour", "cloud", "haze"],
	}


## The answer's schema, sent as Ollama's `format`. Its keys are in the order the model should
## think in: its own reading first, then where the traveller ends.
static func schema() -> Dictionary:
	var props := {}
	props["reading"] = _described(_words(), "First, in two or three short sentences of your own: how the traveller moves, what's there and where.")
	props["ends"] = {"type": "string", "enum": [STILL_TRAVELLING, STOPPED],
		"description": ("Where the traveller is when the narration ends. The journey goes on unless the narration says the traveller "
			+ "stops, arrives or stays: still travelling, passing things by, whatever else happens around them. stopped or "
			+ "staying: they've reached or entered somewhere and are there now, stopped, or were already somewhere and "
			+ "haven't left. Weather, the light, and seeing something ahead or far off don't stop them.")}
	props["somewhere_new"] = {"type": "boolean", "description": ("Has the traveller reached somewhere new, a place of its own with things to build round them? "
		+ "No if they're still travelling, or have only halted by the way, or were already there.")}
	props["place"] = _described(_words(), "the place, in plain words, if the traveller ends at one, else ''")
	props["riding"] = _described(_words(), "how the traveller travels at the end, as the words that follow 'travelling' (in a cart, on a mule, aboard a ship): the same as before unless the narration changes it. Their own ride goes here, not in things")
	props["stretches"] = {"type": "array", "items": _stretch(), "description": "the traveller's way during the narration, in order (none if they don't move)"}
	props["ground"] = {"type": "array", "items": _ground()}
	props["things"] = {"type": "array", "items": _thing(), "description": "only what's there now, not the traveller's own ride"}
	props["particles"] = {"type": "array", "items": _particles()}
	props["light"] = _light()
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
			bits.append("one of: " + ", ".join(PackedStringArray(item["enum"])))
		if sub.get("type", "") == "array":
			bits.append("a list")
		var text := "; ".join(PackedStringArray(bits))
		lines.append("%s- %s%s" % ["  ".repeat(depth), key, (": " + text) if text != "" else ""])
		if item.has("properties"):
			lines.append_array(guide(item, depth + 1))
	return lines


## The prompt, as one user message (as the paper try asked it).
## state: {"time_of_day", "weather", "where" (optional), "riding" (optional: the last answer's),
## "been" (optional: the places been to, so going back to one names it as before: scene_world.gd)}.
## Without "been" it's draft 24's prompt word for word (none of the measured narrations has any).
static func prompt(narration: String, state: Dictionary) -> String:
	var where := str(state.get("where", "")).strip_edges().trim_suffix(".")
	var riding := str(state.get("riding", "")).strip_edges().trim_suffix(".")
	var been: Array = state.get("been", []) if state.get("been", []) is Array else []
	return (INSTRUCTIONS + "\n".join(PackedStringArray(guide(schema())))
		+ "\n\nWhere the traveller is before the narration: %s, travelling %s. It is %s, and the weather is %s.%s\n\n" % [
			where if where != "" else "on the road", riding if riding != "" else FIRST_RIDE, state.get("time_of_day", "day"), state.get("weather", "clear"),
			(" Places they've been before (if they go back to one, call it the same): %s." % "; ".join(PackedStringArray(been))) if not been.is_empty() else ""]
		+ NARRATION_MARK + narration.strip_edges() + "\"\n")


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
