extends RefCounted
# gdlint: disable=max-line-length
## The rules a spec must keep that the schema can't say: an arrival has a place, one implied
## detail and a twist; a journey has its route; relations point at real things. In M0 these are
## reported (the console shows them); M1 repairs what it can.

const SpecSchema = preload("res://scripts/spec/spec_schema.gd")
const WordBook = preload("res://scripts/spec/word_book.gd")


## Saying the narration stops somewhere: stop at, pull into, draw up at, come to, arrive at, reach.
const STOPS_AT := "\\b(?:(?:stop(?:s|ped|ping)?|paus(?:e|es|ed|ing)|halt(?:s|ed|ing)?|pull(?:s|ed|ing)?(?: up)?|dr[ae]ws? up|c[oa]mes?|arriv(?:e|es|ed|ing)) (?:at|in|into|to)|(?:stop(?:s|ped|ping)?|paus(?:e|es|ed|ing)|halt(?:s|ed|ing)?|pull(?:s|ed|ing)? up|dr[ae]ws? up) (?:beside|by|under)|reach(?:es|ed)?)\\b"


## Parts of the way, and of a place on it, that a stop can be at without arriving anywhere ("at the
## far end of the bridge", "on the crest of the hill"), and what stands by it ("halted beside a
## massive ancient yew" was arriving, then going back to a clearing: autoplay).
const WAY_PARTS := ["end", "edge", "top", "foot", "bottom", "middle", "midpoint", "side", "half", "bridge", "road", "lane", "track", "path",
	"crossroads", "crossroad", "fork", "junction", "turning", "bend", "corner", "ford", "hill", "ridge", "crest", "summit", "verge", "way", "plank", "slat", "rail", "railing", "parapet",
	"tree", "oak", "yew", "elm", "willow", "pine", "beech", "birch", "boulder", "rock", "stone", "milestone", "signpost"]
## Words for places: a stop at one is an arrival.
const PLACE_WORDS := ["inn", "tavern", "village", "hamlet", "town", "city", "mill", "farm", "port", "harbour", "harbor", "station", "castle", "church",
	"chapel", "monastery", "abbey", "house", "cottage", "camp", "market", "square", "green", "quay", "wharf", "dock", "gate", "gates", "yard", "smithy", "forge",
	"priory", "fortress", "fort", "lighthouse"]


## Words for a whole place, not a part of one: at a hamlet, going to "the monastery" leaves it, but
## going to "the chapel" doesn't (NarrationService.elsewhere).
const WHOLE_PLACES := ["inn", "tavern", "village", "hamlet", "town", "city", "port", "harbour", "harbor", "station", "castle",
	"monastery", "abbey", "priory", "fortress", "fort", "lighthouse"]


## Words of the place types, which name a place too.
const TYPE_WORDS := ["clearing", "glade", "crossing", "ferry", "landing"]


## Where a narration stops: {"said": the stop's words, "at": what it's at, "on_the_way": whether
## that's part of the way rather than a place}; {} if it doesn't stop. "comes to a stop ... at the
## far end of the bridge" is on the way.
static func stop_in(narration: String) -> Dictionary:
	var lower := narration.to_lower()
	var found := RegEx.create_from_string(STOPS_AT).search(lower)
	if found == null:
		return {}
	var rest := lower.substr(found.get_end())
	var sentence_end := rest.find(".")
	rest = rest.left(sentence_end) if sentence_end >= 0 else rest
	var halt := RegEx.create_from_string("^\\s*(?:a |an )?(?:stop|halt|rest|standstill)\\b").search(rest)
	if halt != null:
		# "comes to a stop, its wheels screeching, at the far end of the bridge": what it's at comes after.
		var at := RegEx.create_from_string("\\b(?:at|on|in|by|beside|near|before)\\s+([a-z' ]+)").search(rest.substr(halt.get_end()))
		rest = at.get_string(1) if at != null else ""
	elif rest.find(",") >= 0:
		rest = rest.left(rest.find(","))
	var words := Array(RegEx.create_from_string("[a-z]+").search_all(rest)).map(func(m): return str(m.get_string())).slice(0, 6)
	var way := words.any(func(w): return WAY_PARTS.has(w) or WAY_PARTS.has(w.trim_suffix("s")) or WordBook.is_a(w.trim_suffix("s"), "way"))
	var place := names_place(" ".join(PackedStringArray(words)))
	# Halting, or stopping by, beside or under something that isn't a place, is a stop on the way
	# ("we come to a stop by a herd of cows" isn't arriving anywhere).
	var beside := halt != null or RegEx.create_from_string(" (?:beside|by|under)$").search(found.get_string()) != null
	return {"said": found.get_string(), "at": " ".join(PackedStringArray(words)), "on_the_way": (way or beside) and not place}


## Whether words name a place (PLACE_WORDS, a place type's: "clearing", "crossing", or the word
## book's: "priory").
static func names_place(words: String) -> bool:
	return Array(words.to_lower().split(" ", false)).any(func(w): return PLACE_WORDS.has(w) or PLACE_WORDS.has(w.trim_suffix("s")) or TYPE_WORDS.has(w) or WordBook.is_a(w.trim_suffix("s"), "place"))


## A journey whose narration says it stops at a place: the model sometimes calls stopping at a
## place that isn't one of the place types (a farm) travel, with "ends" still on the road (M8). And
## an arrival whose narration only stops on the way ("at the far end of the bridge" arrived at a
## river crossing: autoplay). [] if fine.
static func narration_problems(narration: String, spec: Dictionary) -> Array:
	var stop := stop_in(narration)
	if stop.is_empty():
		return []
	var kind := str(spec.get("kind", ""))
	if kind == "travel" and not stop["on_the_way"]:
		return ["the narration stops at a place ('%s'): unless it goes on past it, kind is \"arrive\", with the place (the nearest place type if it is none of them)" % stop["said"]]
	if kind == "arrive" and stop["on_the_way"]:
		return ["the narration only stops on the way ('%s %s'), not at a place: kind is \"travel\", a short stretch, not \"arrive\"" % [stop["said"], stop["at"]]]
	return []


## Every broken rule, in plain words; [] if none. Assumes the spec already fits the schema.
static func problems(spec: Dictionary) -> Array:
	var out := []
	match str(spec.get("kind", "")):
		"arrive":
			out.append_array(_arrival_problems(spec))
		"travel":
			if not spec.has("travel"):
				out.append("a journey needs 'travel' (its mode and segments)")
			elif (spec["travel"].get("segments", []) as Array).is_empty():
				out.append("a journey needs at least one segment")
		"visit":
			if not (spec.get("to", null) is Dictionary) or str(spec["to"].get("id", "")).strip_edges() == "":
				out.append("a visit needs 'to': where in the place the traveller goes")
	return out


static func _arrival_problems(spec: Dictionary) -> Array:
	var out := []
	if not spec.has("place"):
		return ["an arrival needs a 'place'"]
	if str(spec.get("twist", "")).strip_edges() == "":
		out.append("an arrival needs a twist: one thing the world chose, that the player didn't say")
	var place: Dictionary = spec["place"]
	var features: Array = place.get("features", [])
	if features.is_empty():
		out.append("a place needs at least one feature")
	var implied := features.filter(func(f): return bool(f.get("implied", false))).size()
	if implied == 0:
		out.append("no implied feature: add one thing the narration implies but didn't say")
	var ids := {}
	for feature in features:
		var id := str(feature.get("id", ""))
		if ids.has(id):
			out.append("two features are called '%s'" % id)
		ids[id] = true
	for feature in features:
		for relation in feature.get("relations", []):
			var target := str(relation.get("target", ""))
			if target == str(feature.get("id", "")):
				out.append("'%s' is related to itself" % target)
			elif not ids.has(target) and not SpecSchema.LANDMARKS.has(target):
				out.append("'%s' relates to '%s', which isn't a feature or one of %s" % [feature.get("id", ""), target, SpecSchema.LANDMARKS])
	for prop in place.get("props", []):
		var near := str(prop.get("near", ""))
		if not ids.has(near) and not SpecSchema.LANDMARKS.has(near):
			out.append("a %s is near '%s', which isn't a feature or one of %s" % [prop.get("asset", "prop"), near, SpecSchema.LANDMARKS])
	return out
