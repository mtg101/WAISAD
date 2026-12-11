extends RefCounted
# gdlint: disable=max-line-length
## A spec from the narration's words alone, for when the model fails twice (or isn't there): the
## world never stalls. Plainer than the model's, but it keeps every rule: the kind, the time and
## weather the words name, every catalogue thing they mention, one implied feature and a twist.

const Coverage = preload("res://scripts/spec/coverage.gd")
const SeededRng = preload("res://scripts/util/seeded_rng.gd")

## Words that pick a place type, checked in this order.
const PLACE_WORDS := {
	"inn": ["inn", "tavern", "pub", "alehouse", "hostelry"],
	"river_crossing": ["river", "ford", "ferry", "crossing", "riverbank", "bank", "stream"],
	"hamlet": ["hamlet", "village", "town", "green", "square", "market"],
	"forest_clearing": ["clearing", "forest", "glade", "wood", "pine"],
}
## What each place type is built around when the words name nothing, and what it implies.
const PLACE_DEFAULT := {"inn": "building_inn", "river_crossing": "bridge_stone", "hamlet": "building_cottage", "forest_clearing": "tree_pine"}
const PLACE_IMPLIES := {
	"inn": ["building_stable", "ground_yard", "lantern"],
	"river_crossing": ["jetty", "rowing_boat", "building_hut"],
	"hamlet": ["well", "ground_square", "building_cottage"],
	"forest_clearing": ["campfire", "building_hut", "tree_oak"],
}
const ARRIVE_WORDS := ["arrive", "arrived", "reach", "reached", "into", "came", "come", "stop", "stopped",
	"enter", "entered", "halt", "halted", "rest", "stay", "stayed", "lodge", "pulled", "pull"]
const TRAVEL_WORDS := ["set", "off", "road", "travel", "travelled", "ride", "rode", "sail", "sailed", "row",
	"rowed", "wind", "winding", "past", "pass", "passed", "through", "along", "onward", "journey", "leave", "left"]
const MODE_WORDS := {"river": ["boat", "barge", "row", "rowed", "downstream", "upstream"], "rail": ["train", "rail", "railway", "station", "locomotive"], "sea": ["ship", "sea", "sail", "sailed", "ocean"]}
## Words for seeing: a way of travelling named just after one is only seen (mode_named).
const SEEING := ["see", "saw", "seeing", "sight", "glimpse", "glimpsed", "spot", "spotted", "view", "watch", "watching", "smell", "hear", "overlook", "overlooking"]
const TIME_WORDS := {"night": ["night", "midnight", "dark", "darkness"], "dusk": ["dusk", "evening", "sunset", "twilight"], "day": ["morning", "noon", "midday", "day", "dawn", "afternoon", "sunrise"]}
const WEATHER_WORDS := {"storm": ["storm", "stormy", "thunder", "lightning", "gale", "tempest"], "rain": ["rain", "drizzle", "shower", "downpour"], "fog": ["fog", "mist", "haze", "misty", "foggy"],
	"cloudy": ["cloudy", "overcast", "grey", "gray", "gloomy"], "clear": ["clear", "sunny", "sunshine", "cleared", "bright", "cloudless", "blue"]}
const SCENERY_WORDS := {"woods": ["wood", "forest", "tree", "pine", "oak"], "meadow": ["meadow", "grass"], "fields": ["field", "farm", "farmland"], "river_bank": ["river", "bank", "stream"], "hills": ["hill", "slope", "valley"], "moor": ["moor", "heath"], "village_edge": ["village", "hamlet", "cottage"], "open_water": ["sea", "lake", "water"]}
## Words for the way forking, turning or bending (ways_named).
const WAY_WORDS := {
	"fork": ["fork", "forks", "forked", "forking"],
	"turn": ["turn", "turns", "turned", "turning"],
	"bend": ["bend", "bends", "bent", "bear", "bears", "bore", "swing", "swings", "swung", "veer", "veers", "veered", "curve", "curves", "curved"],
}
## Words for the way going uphill or downhill, into a valley or through a tunnel (stemmed).
const SLOPE_WORDS := {
	"uphill": ["uphill", "climb", "climbed", "climbing", "ascend", "ascended", "upward"],
	"downhill": ["downhill", "descend", "descended", "descending", "downward"],
	"valley": ["valley", "dale", "gorge"],
	"tunnel": ["tunnel"],
}
## Words for choosing a way, in a clause that says which but not what ("and we took the right").
const GO_WORDS := ["take", "took", "taking", "went", "go", "going", "keep", "kept", "chose", "choose", "headed", "head"]
const TWISTS := [
	"Someone has left a lantern burning in a window, though no one seems to be about.",
	"A dog follows you in from the road, then sits and waits as if it knows you.",
	"A child watches from behind a door and ducks out of sight when you look.",
	"There are fresh footprints leading away, but nobody admits to having passed this way.",
	"Somebody has carved your initials into a post, and the cut is still fresh.",
]


static func build(narration: String, state: Dictionary, catalogue: Dictionary) -> Dictionary:
	var said := Coverage.words(narration)
	var spec := {
		"meant": narration,
		"ends": "",
		"kind": _kind(said),
		"time_of_day": {"from": str(state.get("time_of_day", "day")), "to": _pick(said, TIME_WORDS, str(state.get("time_of_day", "day")))},
		"weather": {"from": str(state.get("weather", "clear")), "to": _pick(said, WEATHER_WORDS, str(state.get("weather", "clear")))},
	}
	var mentions := Coverage.mentioned(narration, catalogue)
	var echo: Array = mentions.map(func(m): return m["word"])
	if echo.is_empty():
		echo = [narration.strip_edges().left(60) if narration.strip_edges() != "" else "the journey goes on"]
	spec["narration_echo"] = echo
	spec["ends"] = "at the " + str(echo[-1]) if spec["kind"] == "arrive" else "on the way, past " + str(echo[-1])
	if spec["kind"] == "arrive":
		spec["place"] = _place(said, mentions, catalogue)
		spec["twist"] = TWISTS[SeededRng.make(0, narration).randi_range(0, TWISTS.size() - 1)]
	else:
		spec["travel"] = _travel(narration, said, mentions, state, catalogue)
	spec["substitutions"] = []
	return spec


static func _kind(said: Array) -> String:
	var place_named := PLACE_WORDS.values().any(func(list): return (list as Array).any(func(w): return said.has(w)))
	var arriving := ARRIVE_WORDS.any(func(w): return said.has(w))
	var travelling := TRAVEL_WORDS.any(func(w): return said.has(w))
	if place_named and (arriving or not travelling):
		return "arrive"
	return "travel" if travelling else "arrive"


## The way of travelling the narration names ("the train pulled in": rail), or "" if none.
## The last one named wins: it's the one you end up on ("after the boat, we got on a train": rail).
## One just seen ("we see the sea") isn't a way of travelling.
static func mode_named(narration: String) -> String:
	var out := ""
	var said := Coverage.words(narration)
	for i in said.size():
		# Only seen, not gone by: "we crest the downs and see the sea glittering ahead" (the fourth
		# night's long stretches, on the bench: the model said road, and this made it sea).
		if said.slice(maxi(0, i - 3), i).any(func(w): return SEEING.has(w)):
			continue
		for mode in MODE_WORDS:
			if (MODE_WORDS[mode] as Array).has(said[i]):
				out = mode
	return out


## Where the narration says the way forks, turns or bends, in order, and which way if it says:
## [{"feature": "fork", "turn" or "bend", "side": "left", "right" or "either"}]. Clause by clause
## (split at punctuation): "the road forked left", "we turned right at the crossroads", "the left
## fork"; and a side in the next clause ("The road forked, and we took the right"). "On the left"
## is where something passed stands, not a way to go.
static func ways_named(narration: String) -> Array:
	var out := []
	var open := -1
	for clause in RegEx.create_from_string("[.,;:!?]").sub(narration.to_lower(), "|", true).split("|"):
		var words := Array(clause.replace("-", " ").split(" ", false))
		var at := -1
		var feature := ""
		for i in words.size():
			for kind in WAY_WORDS:
				if feature == "" and (WAY_WORDS[kind] as Array).has(words[i]):
					feature = kind
					at = i
		var side := _side_near(words, at if at >= 0 else 0)
		if feature != "":
			out.append({"feature": feature, "side": side if side != "" else "either"})
			open = out.size() - 1 if side == "" else -1
		elif side != "" and open >= 0 and words.any(func(w): return GO_WORDS.has(w)):
			out[open]["side"] = side
			open = -1
	return out


## The left or right nearest word `at` in a clause, but not one where something stands ("on the
## left"); "" if none.
static func _side_near(words: Array, at: int) -> String:
	var best := ""
	var gap := 999
	for i in words.size():
		if (words[i] == "left" or words[i] == "right") and absi(i - at) < gap:
			if i >= 2 and words[i - 2] == "on" and ["the", "our", "your", "my", "their"].has(words[i - 1]):
				continue
			best = words[i]
			gap = absi(i - at)
	return best


static func _pick(said: Array, table: Dictionary, otherwise: String) -> String:
	for value in table:
		if (table[value] as Array).any(func(w): return said.has(w)):
			return value
	return otherwise


static func _place(said: Array, mentions: Array, catalogue: Dictionary) -> Dictionary:
	var place_type := _pick(said, PLACE_WORDS, "hamlet")
	var features := []
	var used := {}
	for mention in mentions:
		var asset := str(mention["assets"][0])
		if used.has(asset):
			continue
		used[asset] = true
		features.append({"id": mention["word"], "asset": asset, "implied": false, "relations": []})
	if features.is_empty():
		var asset: String = PLACE_DEFAULT[place_type]
		used[asset] = true
		features.append({"id": asset.trim_prefix("building_").trim_prefix("ground_").trim_prefix("tree_"), "asset": asset, "implied": false, "relations": []})
	for asset in PLACE_IMPLIES[place_type]:
		if not used.has(asset) and not catalogue.is_empty():
			features.append({"id": asset.trim_prefix("building_").trim_prefix("ground_").trim_prefix("tree_"), "asset": asset, "implied": true, "relations": []})
			break
	features[0]["relations"] = [{"rel": "faces", "target": "river" if place_type == "river_crossing" else "road"}]
	for i in range(1, features.size()):
		features[i]["relations"] = [{"rel": "near", "target": features[0]["id"]}]
	return {"type": place_type, "features": features, "props": [], "people_hints": []}


static func _travel(narration: String, said: Array, mentions: Array, state: Dictionary, catalogue: Dictionary) -> Dictionary:
	var mode := _pick(said, MODE_WORDS, str(state.get("travel_mode", "")))
	if mode == "":
		mode = "road"
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = asset.get("kind", "")
	var passing := []
	for mention in mentions:
		var asset := str(mention["assets"][0])
		if Coverage.PASSABLE_KINDS.has(kinds.get(asset, "")) and not passing.has(asset):
			passing.append(asset)
	var scenery := []
	for name in SCENERY_WORDS:
		if (SCENERY_WORDS[name] as Array).any(func(w): return said.has(w)):
			scenery.append(name)
	var segments := [{"feature": "bend", "side": "either", "scenery": scenery if not scenery.is_empty() else ["fields"], "passing": passing}]
	for way in ways_named(narration):
		if way["feature"] != "turn" or way["side"] != "either":
			segments.append({"feature": way["feature"], "side": way["side"], "scenery": [], "passing": []})
	for kind in SLOPE_WORDS:
		if (SLOPE_WORDS[kind] as Array).any(func(w): return said.has(w)):
			segments.append({"feature": kind, "side": "either", "scenery": ["hills"], "passing": []})
	if said.has("hill"):
		segments.append({"feature": "hill_crest", "side": "either", "scenery": ["hills"], "passing": []})
	if said.has("fog") or said.has("mist"):
		segments.append({"feature": "fog_bank", "side": "either", "scenery": [], "passing": []})
	return {"mode": mode, "segments": segments}
