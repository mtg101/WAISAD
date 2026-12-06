extends RefCounted
# gdlint: disable=max-line-length
## What's seen on a journey (M11): the storyteller's spec says how the way goes (over a hill, then
## a bridge), and passes only kit pieces, so "we go over a hill and then we see birds" lost the
## birds. After a journey's narration the storyteller is asked again, briefly, for the things seen,
## in order, each with how many, where (beside the road, in the air, on the water, far off), its
## size, and which part of the journey it's in. A kit thing joins that part's "passing"; anything
## else is designed (StandInDesigns.design_one) and goes in the part's "made", which scenery.gd
## builds from its design: crows wheel overhead, deer graze by the way.
##
##   await Sightings.add(backend, catalogue, narration, spec["travel"]["segments"], design, at_the_place)

const Coverage = preload("res://scripts/spec/coverage.gd")
const StandIns = preload("res://scripts/spec/stand_ins.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const WHERE := ["beside_the_road", "in_the_air", "on_the_water", "far_off"]
## The most of one thing built (a flock's a dozen).
const MOST_OF_ONE := 12
## The most things designed for one narration (each takes the storyteller a few seconds).
const MOST_DESIGNED := 3
## Words that put something in the air (the start of a word: "wheeled", "soaring"): without one, a
## thing the storyteller says is in the air stands beside the road (it put grazing deer up there).
const AIR_WORDS := ["overhead", "above", "aloft", "sky", "flew", "fly", "flies", "flying", "flight", "wheel", "soar", "circl", "hover", "glid",
	"flock", "bird", "wing", "swoop", "air"]
## Plants the scenery has (its woods, meadows and hedges): not designed when seen.
const PLANTS := ["oak", "pine", "fir", "spruce", "bush", "shrub", "hedge", "flower", "fern", "grass", "reed"]
## The land, not things on it, however the storyteller lists them.
const LAND := ["stream", "brook", "creek", "river", "pond", "lake", "sea", "hill", "ridge", "valley", "wood", "woods", "tree", "field",
	"meadow", "moor", "road", "lane", "track", "path", "sky", "cloud", "mist", "fog", "rain", "sun", "moon", "star", "bridge"]

const RULES := """You list what a traveller sees or passes on a journey, from the narration. Only things: animals, birds, buildings, ruins, statues, carts, boats, stones, anything made or alive. Not the road, the ground, the weather, the sky or the land itself (woods, trees, fields, hills, moor, river, stream, valley, bridge).
- name: the narration's own words for it, singular, at most three words; never a kind of it or another name for it.
- count: how many (one unless it says more; a flock is about 12, a herd about 8, some about 4).
- where: beside_the_road, in_the_air (flying or perched high), on_the_water, or far_off.
- size_m: one of them at its biggest, in metres.
- part: the number of the part of the journey it's seen in (the parts are listed).
In the order they're seen. Only what the narration names: nothing it doesn't. If it names no such thing, give an empty list."""


static func schema(parts: int) -> Dictionary:
	var thing := {"type": "object", "properties": {"name": {"type": "string"}, "count": {"type": "integer"}, "where": {"type": "string", "enum": WHERE},
		"size_m": {"type": "number"}, "part": {"type": "integer", "minimum": 1, "maximum": maxi(parts, 1)}}, "required": ["name", "count", "where", "size_m", "part"]}
	return {"type": "object", "title": "sightings", "properties": {"things": {"type": "array", "items": thing}}, "required": ["things"]}


## The journey's parts as the storyteller's told them ("1: hill_crest (hills)").
static func parts_told(segments: Array) -> String:
	var out := []
	for i in segments.size():
		out.append("%d: %s (%s)" % [i + 1, segments[i].get("feature", "straight"), ", ".join(PackedStringArray(segments[i].get("scenery", [])))])
	return "; ".join(PackedStringArray(out))


## The things seen: [{"words", "count", "where", "size_m", "part" (0-based)}], each worth a thing and named once.
static func find(backend: Node, narration: String, segments: Array) -> Array:
	var chat := [{"role": "system", "content": RULES}, {"role": "user", "content": "Narration: %s\nParts of the journey: %s" % [narration, parts_told(segments)]}]
	var said := Coverage.words(narration)
	var got = null
	var ms := 0
	var invented := []
	# Anything named in words the narration doesn't use is asked about once more, then dropped.
	for attempt in 2:
		var reply: Dictionary = await backend.ask_json(chat, schema(segments.size()))
		ms += int(reply.get("ms", 0))
		got = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
		if not got is Dictionary:
			continue
		invented = got.get("things", []).filter(func(t): return t is Dictionary and not _in(str(t.get("name", "")), said)).map(func(t): return str(t.get("name", "")))
		if invented.is_empty() or attempt == 1:
			break
		chat = chat + [{"role": "assistant", "content": str(reply["text"])},
			{"role": "user", "content": "The narration doesn't say %s: use only its own words for what it names, and leave out what it doesn't. Give the whole list again." % ", ".join(PackedStringArray(invented))}]
	var out := []
	# The traveller's own ride ("our horses") and words only in a name ("the Black Swan Inn") aren't seen.
	var named := Coverage.own(narration) + Coverage.name_only(narration)
	var lower := " " + narration.to_lower()
	var airborne := AIR_WORDS.any(func(w): return lower.contains(" " + w))
	for each in (got.get("things", []) if got is Dictionary else []):
		if not each is Dictionary or not _in(str(each.get("name", "")), said):
			continue
		var words := Workshop.worth(str(each.get("name", "")))
		if words == "" or named.has(words) or named.has(Coverage.words(words)[-1]) or Coverage.words(words).any(func(w): return LAND.has(w)) or Coverage.setting(words) or _plant_or_part(words, narration):
			continue
		named.append(words)
		var where := str(each.get("where", "")) if str(each.get("where", "")) in WHERE else "beside_the_road"
		if where == "in_the_air" and not airborne:
			where = "beside_the_road"
		out.append({"words": words, "count": clampi(int(each.get("count", 1)), 1, MOST_OF_ONE), "where": where,
			"size_m": clampf(float(each.get("size_m", 2.0)), 0.2, 60.0), "part": clampi(int(each.get("part", 1)) - 1, 0, maxi(segments.size() - 1, 0))})
	RunLog.write("sightings", {"narration": narration, "things": out, "ms": ms, "ok": got is Dictionary, "invented": invented})
	return out


## Whether a name's last word is one the narration uses ("ruined chapel" in "past a ruined chapel").
static func _in(name: String, said: Array) -> bool:
	var words := Coverage.words(name)
	return not words.is_empty() and said.has(words[-1])


## The kit piece a thing's words name ("ruined chapel": building_chapel), or "" (ground and plants aren't passed).
static func kit_piece(words: String, catalogue: Dictionary) -> String:
	var index := Coverage.word_index(catalogue)
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = str(asset.get("kind", ""))
	var named: Array = Coverage.words(words)
	for i in range(named.size() - 1, -1, -1):
		for asset in index.get(named[i], []):
			if kinds.get(asset, "") in ["building", "structure", "prop"] and not str(asset).begins_with("bridge_"):
				return str(asset)
	return ""


## Finds what's seen and puts it in the segments: kit pieces in "passing", the rest designed
## (design: a Callable(words, size_m) -> float, the size to build it at, 0 if there's no design for
## it) in "made".
## A kit plant (an oak, pines: the scenery's woods have them) or a thing named only as part of
## another ("a figure ... its eyes glowing": autoplay designed the eye as a creature).
static func _plant_or_part(words: String, narration: String) -> bool:
	var said := Coverage.words(words)
	return (not said.is_empty() and PLANTS.has(said[-1])) or StandIns.part_of_something(narration, words)


## Things the place arrived at has (skip: their words) stay there, not on the way. Returns the things seen.
static func add(backend: Node, catalogue: Dictionary, narration: String, segments: Array, design: Callable, skip: Array = []) -> Array:
	if segments.is_empty():
		return []
	var seen := await find(backend, narration, segments)
	var designed := 0
	for each in seen:
		if skip.has(each["words"]) or skip.has(Coverage.words(each["words"])[-1]):
			each["as"] = "at the place"
			continue
		var segment: Dictionary = segments[each["part"]]
		var piece := kit_piece(each["words"], catalogue)
		if piece != "":
			if not segment.get("passing", []).has(piece):
				segment["passing"] = segment.get("passing", []) + [piece]
			each["as"] = "kit"
			each["piece"] = piece
			continue
		if designed >= MOST_DESIGNED:
			continue
		designed += 1
		var size: float = await design.call(each["words"], each["size_m"])
		if size > 0.0:
			each["size_m"] = size
			segment["made"] = segment.get("made", []) + [{"words": each["words"], "count": each["count"], "where": each["where"], "size_m": each["size_m"]}]
			each["as"] = "designed"
	return seen
